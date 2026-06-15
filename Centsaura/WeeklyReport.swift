import Foundation
import Combine

// MARK: - Weekly Report
//
// Entirely on-device. Generates one snapshot per completed week (Monday →
// Monday, local time) from the durable Cost Receipt event history in the shared
// App Group container — NO network calls, NO Supabase. Surfaced as a shareable
// card in the main app feed; the last 12 weeks are kept so the user can look back.
//
// PRIVACY: the source events are keyed by opaque Screen Time tokens and the app
// nicknames the user typed themselves — the report never references an OS app
// identity, so nothing here violates the no-exfiltration invariant (and it never
// leaves the device anyway).

struct WeeklyReportSnapshot: Codable, Identifiable, Equatable {
    var id: Date { weekStart }       // Monday 00:00 local of the report week
    let weekStart: Date              // inclusive
    let weekEnd: Date                // exclusive (the following Monday)
    let generatedAt: Date

    /// Bypass attempts that did NOT result in an unlock — purchases avoided.
    let purchasesBlocked: Int
    /// Total resolved bypass attempts across all blocked apps this week.
    let entryAttempts: Int
    /// Most frequently selected impulse reason (and how often).
    let topReason: String?
    let topReasonCount: Int
    /// Hour of day (0–23) with the most attempts.
    let peakHour: Int?
    /// Sum of the per-app budget for every blocked attempt — money kept.
    let budgetSaved: Double

    var unlocked: Int { max(0, entryAttempts - purchasesBlocked) }
    var hasActivity: Bool { entryAttempts > 0 }

    /// e.g. "Jun 9 – Jun 15"
    var rangeLabel: String {
        let f = DateFormatter()
        f.dateFormat = "MMM d"
        let lastDay = Calendar.current.date(byAdding: .day, value: -1, to: weekEnd) ?? weekEnd
        return "\(f.string(from: weekStart)) – \(f.string(from: lastDay))"
    }

    /// e.g. "9 PM–10 PM", or nil when there were no attempts.
    var peakHourLabel: String? {
        guard let h = peakHour else { return nil }
        return "\(Self.formatHour(h))–\(Self.formatHour((h + 1) % 24))"
    }

    static func formatHour(_ h: Int) -> String {
        let suffix = h < 12 ? "AM" : "PM"
        var hour = h % 12
        if hour == 0 { hour = 12 }
        return "\(hour) \(suffix)"
    }
}

// MARK: - Manager

/// Owns snapshot generation, persistence (App Group, last 12 weeks) and the
/// "unseen report" badge. Plain ObservableObject — the main target's default
/// actor isolation is MainActor, matching ChallengeManager / BlockingManager.
final class WeeklyReportManager: ObservableObject {

    static let shared = WeeklyReportManager()

    @Published private(set) var snapshots: [WeeklyReportSnapshot] = []   // newest first
    @Published var hasUnseenReport: Bool = false

    private let defaults = UserDefaults(suiteName: CostReceiptKeys.suite) ?? .standard
    private let store = CostReceiptStore()
    private let kSnapshots = "weekly_report_snapshots"
    private let kSeenWeek  = "weekly_report_last_seen_week"
    private let maxWeeks = 12

    private init() {
        snapshots = loadSnapshots().sorted { $0.weekStart > $1.weekStart }
        refreshUnseen()
    }

    var latest: WeeklyReportSnapshot? { snapshots.first }

    // MARK: Generation

    /// Fill in a snapshot for every completed week (up to the last 12) that
    /// doesn't have one yet. Idempotent — safe to call on every foreground.
    func generateIfNeeded(now: Date = Date()) {
        // Nothing to report until the user has actually interacted with a shield.
        guard !store.allEvents().isEmpty else { return }
        guard let latestCompletedStart = Self.startOfLatestCompletedWeek(asOf: now) else { return }

        var existing = Set(snapshots.map { Self.dayKey($0.weekStart) })
        var produced = false
        var cursor = latestCompletedStart

        for _ in 0..<maxWeeks {
            let key = Self.dayKey(cursor)
            if !existing.contains(key) {
                let snap = generateSnapshot(weekStart: cursor)
                // Persist weeks that had activity, plus always the most recent
                // completed week (so the latest card shows even on a quiet week).
                if snap.hasActivity || cursor == latestCompletedStart {
                    snapshots.append(snap)
                    existing.insert(key)
                    produced = true
                }
            }
            guard let prev = Calendar.current.date(byAdding: .day, value: -7, to: cursor) else { break }
            cursor = prev
        }

        if produced {
            snapshots.sort { $0.weekStart > $1.weekStart }
            if snapshots.count > maxWeeks { snapshots = Array(snapshots.prefix(maxWeeks)) }
            saveSnapshots()
            refreshUnseen()
        }
    }

    private func generateSnapshot(weekStart: Date) -> WeeklyReportSnapshot {
        let cal = Calendar.current
        let weekEnd = cal.date(byAdding: .day, value: 7, to: weekStart) ?? weekStart
        let events = store.events(from: weekStart, to: weekEnd)
        let blocked = events.filter { $0.outcome != CostOutcome.proceeded.rawValue }

        // Top impulse reason.
        var reasonCounts: [String: Int] = [:]
        for e in events {
            if let r = e.reason, !r.isEmpty { reasonCounts[r, default: 0] += 1 }
        }
        let top = reasonCounts.max { $0.value < $1.value }

        // Peak attempt hour.
        var hourCounts: [Int: Int] = [:]
        for e in events {
            hourCounts[cal.component(.hour, from: e.occurredAt), default: 0] += 1
        }
        let peak = hourCounts.max { $0.value < $1.value }?.key

        // Budget saved — each blocked attempt is valued at that app's budget.
        let saved = blocked.reduce(0.0) { $0 + (store.monthlyBudget(forKey: $1.tokenKey) ?? 0) }

        return WeeklyReportSnapshot(
            weekStart: weekStart,
            weekEnd: weekEnd,
            generatedAt: Date(),
            purchasesBlocked: blocked.count,
            entryAttempts: events.count,
            topReason: top?.key,
            topReasonCount: top?.value ?? 0,
            peakHour: peak,
            budgetSaved: saved
        )
    }

    // MARK: Seen / unseen badge

    func markLatestSeen() {
        guard let latest = latest else { return }
        defaults.set(latest.weekStart, forKey: kSeenWeek)
        refreshUnseen()
    }

    private func refreshUnseen() {
        guard let latest = latest else { hasUnseenReport = false; return }
        if let seen = defaults.object(forKey: kSeenWeek) as? Date {
            hasUnseenReport = latest.weekStart > seen
        } else {
            hasUnseenReport = latest.hasActivity
        }
    }

    // MARK: Week math (Monday-anchored)

    /// Monday 00:00 local for the week containing `date`.
    static func mondayOfWeek(containing date: Date) -> Date? {
        var cal = Calendar(identifier: .gregorian)
        cal.firstWeekday = 2 // Monday
        cal.timeZone = .current
        let comps = cal.dateComponents([.yearForWeekOfYear, .weekOfYear], from: date)
        return cal.date(from: comps)
    }

    /// Monday that begins the most recently COMPLETED week (the current week is
    /// still in progress, so the report covers the one before it).
    static func startOfLatestCompletedWeek(asOf now: Date) -> Date? {
        guard let thisMonday = mondayOfWeek(containing: now) else { return nil }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = .current
        return cal.date(byAdding: .day, value: -7, to: thisMonday)
    }

    private static func dayKey(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: date)
    }

    // MARK: Persistence (App Group, on-device only)

    private func loadSnapshots() -> [WeeklyReportSnapshot] {
        guard let data = defaults.data(forKey: kSnapshots),
              let snaps = try? JSONDecoder().decode([WeeklyReportSnapshot].self, from: data)
        else { return [] }
        return snaps
    }

    private func saveSnapshots() {
        if let data = try? JSONEncoder().encode(snapshots) {
            defaults.set(data, forKey: kSnapshots)
        }
    }
}
