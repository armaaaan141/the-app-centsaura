import Foundation
import Combine
import Supabase

// MARK: - Shield Event
// One bypass-flow event produced by the shield/monitor extensions (written to
// the shared App Group container) or by the main app itself (punishment
// completed, reps done). Reconciled on foreground, then synced to Supabase.

// PRIVACY: this type intentionally has NO field for the blocked app's name or
// domain. Which apps a user opens is Screen Time / FamilyControls data and must
// never leave the device. We record only that a bypass happened, a coarse
// source category, and challenge/rep outcome.
nonisolated struct ShieldEvent: Identifiable, Codable, Equatable {
    let id: UUID
    let date: Date
    let kind: String          // "bypass_tap" | "usage_threshold" | "punishment_completed" | "punishment_expired"
    let source: String?       // coarse only: "app" | "category" | "web"
    var repsCompleted: Int?   // for punishment_completed events
    var challengeType: String?

    init(
        id: UUID = UUID(),
        date: Date = Date(),
        kind: String,
        source: String? = nil,
        repsCompleted: Int? = nil,
        challengeType: String? = nil
    ) {
        self.id = id
        self.date = date
        self.kind = kind
        self.source = source
        self.repsCompleted = repsCompleted
        self.challengeType = challengeType
    }

    // Extensions write plist dictionaries (no Codable sharing across targets).
    init?(dictionary: [String: Any]) {
        guard
            let idString = dictionary["id"] as? String,
            let id = UUID(uuidString: idString),
            let date = dictionary["date"] as? Date,
            let kind = dictionary["kind"] as? String
        else { return nil }
        self.id = id
        self.date = date
        self.kind = kind
        self.source = dictionary["source"] as? String
        self.repsCompleted = nil
        self.challengeType = nil
    }
}

// MARK: - Shield Event Sync
// Drains "pending_shield_events" from the App Group container into a local
// history, then pushes unsynced events to the Supabase "bypass_events" table.
// Events stay in the unsynced queue until the insert succeeds, so offline
// usage is reconciled on the next foreground with connectivity.

final class ShieldEventSync: ObservableObject {

    static let shared = ShieldEventSync()

    @Published private(set) var history: [ShieldEvent] = []

    private let defaults = UserDefaults(suiteName: "group.serenity.centsaura") ?? .standard
    private let kPending  = "pending_shield_events"
    private let kHistory  = "shield_event_history"
    private let kUnsynced = "unsynced_shield_events"
    private var syncInFlight = false

    private init() {
        history = loadCodable([ShieldEvent].self, forKey: kHistory) ?? []
    }

    // MARK: - Reconcile (call on every foreground)

    /// Drains extension-written events from the shared container into local
    /// history + the Supabase queue. Safe to call repeatedly.
    func reconcileAndSync() {
        let raw = defaults.array(forKey: kPending) as? [[String: Any]] ?? []
        if !raw.isEmpty {
            defaults.removeObject(forKey: kPending)
            let drained = raw.compactMap(ShieldEvent.init(dictionary:))
            // Dedupe against history in case a previous drain was interrupted
            // between read and clear.
            let known = Set(history.map(\.id))
            let fresh = drained.filter { !known.contains($0.id) }
            if !fresh.isEmpty {
                appendToHistory(fresh)
                appendToUnsynced(fresh)
            }
        }
        pushUnsyncedToSupabase()
        drainAndSyncCostEvents()
    }

    // MARK: - Cost Receipt events (V4 flywheel)

    private let costStore = CostReceiptStore()
    private let kCostUnsynced = "unsynced_cost_events"

    /// Moves Cost Receipt events out of the shared append-only queue into the
    /// unsynced queue, then upserts to Supabase `cost_events`. The shared queue
    /// is cleared only after it is copied into the durable unsynced queue, so a
    /// crash mid-drain cannot lose a row.
    func drainAndSyncCostEvents() {
        let pending = costStore.pendingEvents()
        if !pending.isEmpty {
            // Archive into the durable on-device history HERE (main app only) —
            // the shield/action extensions must never decode that large log.
            costStore.archivePendingToHistory(pending)
            var queue = loadCodable([CostEvent].self, forKey: kCostUnsynced) ?? []
            let known = Set(queue.map(\.id))
            queue.append(contentsOf: pending.filter { !known.contains($0.id) })
            if queue.count > 1000 { queue.removeFirst(queue.count - 1000) }
            saveCodable(queue, forKey: kCostUnsynced)
            // Remove ONLY the events we copied — re-read so any event appended by
            // the action extension between our read and now survives (don't blanket
            // clear, or we'd lose a row the "never lose a row" contract forbids).
            let drainedIDs = Set(pending.map(\.id))
            let remaining = costStore.pendingEvents().filter { !drainedIDs.contains($0.id) }
            costStore.replacePendingEvents(remaining)
        }
        pushCostUnsynced()
    }

    private var costSyncInFlight = false
    private func pushCostUnsynced() {
        guard !costSyncInFlight else { return }
        guard AuthManager.shared.isAuthenticated,
              let userID = AuthManager.shared.currentUserID else { return }
        let queue = loadCodable([CostEvent].self, forKey: kCostUnsynced) ?? []
        guard !queue.isEmpty else { return }

        costSyncInFlight = true
        Task {
            defer { costSyncInFlight = false }
            do {
                let rows = queue.map { CostEventRow(event: $0, userID: userID) }
                try await supabase
                    .from("cost_events")
                    .upsert(rows, onConflict: "client_event_id")
                    .execute()
                var remaining = self.loadCodable([CostEvent].self, forKey: self.kCostUnsynced) ?? []
                let syncedIDs = Set(queue.map(\.id))
                remaining.removeAll { syncedIDs.contains($0.id) }
                self.saveCodable(remaining, forKey: self.kCostUnsynced)
            } catch {
                print("Cost event sync failed: \(error.localizedDescription)")
            }
        }
    }

    /// Records an event generated by the main app itself (e.g. punishment
    /// completed with rep count) and queues it for sync.
    func recordLocalEvent(_ event: ShieldEvent) {
        appendToHistory([event])
        appendToUnsynced([event])
        pushUnsyncedToSupabase()
    }

    // MARK: - Supabase push

    private func pushUnsyncedToSupabase() {
        guard !syncInFlight else { return }
        guard AuthManager.shared.isAuthenticated,
              let userID = AuthManager.shared.currentUserID else { return }
        let queue = loadCodable([ShieldEvent].self, forKey: kUnsynced) ?? []
        guard !queue.isEmpty else { return }

        syncInFlight = true
        Task {
            defer { syncInFlight = false }
            do {
                let rows = queue.map { BypassEventRow(event: $0, userID: userID) }
                // Upsert on the client-generated event id so retries after a
                // half-failed batch never duplicate rows.
                try await supabase
                    .from("bypass_events")
                    .upsert(rows, onConflict: "client_event_id")
                    .execute()
                self.removeFromUnsynced(ids: Set(queue.map(\.id)))
            } catch {
                // Keep the queue intact — retried on next foreground.
                print("Shield event sync failed: \(error.localizedDescription)")
            }
        }
    }

    // MARK: - Storage helpers

    private func appendToHistory(_ events: [ShieldEvent]) {
        history.append(contentsOf: events)
        history.sort { $0.date < $1.date }
        if history.count > 500 { history.removeFirst(history.count - 500) }
        saveCodable(history, forKey: kHistory)
    }

    private func appendToUnsynced(_ events: [ShieldEvent]) {
        var queue = loadCodable([ShieldEvent].self, forKey: kUnsynced) ?? []
        let known = Set(queue.map(\.id))
        queue.append(contentsOf: events.filter { !known.contains($0.id) })
        if queue.count > 500 { queue.removeFirst(queue.count - 500) }
        saveCodable(queue, forKey: kUnsynced)
    }

    private func removeFromUnsynced(ids: Set<UUID>) {
        var queue = loadCodable([ShieldEvent].self, forKey: kUnsynced) ?? []
        queue.removeAll { ids.contains($0.id) }
        saveCodable(queue, forKey: kUnsynced)
    }

    private func loadCodable<T: Decodable>(_ type: T.Type, forKey key: String) -> T? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }

    private func saveCodable<T: Encodable>(_ value: T, forKey key: String) {
        if let data = try? JSONEncoder().encode(value) {
            defaults.set(data, forKey: key)
        }
    }
}

// MARK: - Supabase row shape

private struct BypassEventRow: Encodable {
    let client_event_id: String
    let user_id: String
    let occurred_at: Date
    let kind: String
    let source: String?
    let reps_completed: Int?
    let challenge_type: String?

    init(event: ShieldEvent, userID: String) {
        client_event_id = event.id.uuidString
        user_id = userID
        occurred_at = event.date
        kind = event.kind
        source = event.source
        reps_completed = event.repsCompleted
        challenge_type = event.challengeType
    }
}

private struct CostEventRow: Encodable {
    let client_event_id: String
    let user_id: String
    let occurred_at: Date
    let token_key: String
    let shield_shown_count: Int
    let reflection_text: String?
    let outcome: String
    let unlock_duration_granted: Int

    init(event: CostEvent, userID: String) {
        client_event_id = event.id
        user_id = userID
        occurred_at = event.occurredAt
        token_key = event.tokenKey
        shield_shown_count = event.shieldShownCount
        reflection_text = event.reflectionText
        outcome = event.outcome
        unlock_duration_granted = event.unlockDurationGranted
    }
}
