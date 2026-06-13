import Foundation

// MARK: - Cost Receipt (shared across targets)
//
// This file is compiled into the main app AND both shield extensions (via a
// Shared/ synchronized group referenced by each target). It is Foundation-only
// on purpose so it links everywhere — token types are passed in already
// serialized, never imported here.
//
// PRIVACY: the only per-app identifier is an opaque `tokenKey` (a base64 of the
// serialized Screen Time token). App names/domains are never stored. Receipt
// copy states the *cost* (the user's own budget / wage), never which app.
//
// OWNERSHIP (see senior-architect notes):
//   • The ShieldConfiguration extension is the ONLY writer of the counter
//     (`recordShield`). The action extension and main app only READ counts.
//   • The event log is append-only; whichever process acts writes a row, and
//     the main app drains the queue to Supabase on foreground.

enum CostReceiptKeys {
    static let suite          = "group.serenity.centsaura"
    static let hourlyWage     = "cr_hourly_wage"      // Double, 0 == unset
    static let appMeta        = "cr_app_meta"         // [tokenKey: AppMeta]
    static let counts         = "cr_counts"           // [tokenKey: [yyyy-MM-dd: Int]]
    static let lastShown      = "cr_last_shown"       // [tokenKey: epochSeconds]
    static let pendingEvents  = "cr_pending_events"   // [CostEvent]
    static let activeToken    = "cr_active_token"     // Data (serialized ApplicationToken)
    static let reflectionPending = "cr_reflection_pending" // Bool
    static let unlockUntil    = "cr_unlock_until"     // Date
    static let unlockToken    = "cr_unlock_token"     // Data (serialized ApplicationToken)
}

// MARK: - Models

struct AppMeta: Codable, Equatable {
    var nickname: String
    var weeklyBudget: Double?     // dollars; nil == unset
    var spentThisWeek: Double?    // dollars; nil == not logged (NEVER inferred)
}

enum CostOutcome: String, Codable {
    case proceeded
    case stayedBlocked
    case didPushups
}

struct CostEvent: Codable {
    let id: String                // client_event_id — idempotency key
    let occurredAt: Date
    let tokenKey: String
    let shieldShownCount: Int
    let reflectionText: String?
    let outcome: String           // CostOutcome.rawValue
    let unlockDurationGranted: Int // seconds
}

// MARK: - Store

/// Thin wrapper over the shared App Group UserDefaults. Construct one per call
/// site; it holds no mutable state of its own.
struct CostReceiptStore {

    let defaults: UserDefaults

    init() {
        defaults = UserDefaults(suiteName: CostReceiptKeys.suite) ?? .standard
    }

    // ── Token key ────────────────────────────────────────────────
    // Deterministic base64 of the serialized token. Both processes use this
    // exact function so keys match across the process boundary.
    static func tokenKey<T: Encodable>(_ token: T) -> String {
        guard let data = try? PropertyListEncoder().encode(token) else { return "unknown" }
        return data.base64EncodedString()
    }

    static func tokenKey(fromData data: Data) -> String {
        data.base64EncodedString()
    }

    // ── Global wage ──────────────────────────────────────────────
    var hourlyWage: Double {
        get { defaults.double(forKey: CostReceiptKeys.hourlyWage) }
        nonmutating set { defaults.set(newValue, forKey: CostReceiptKeys.hourlyWage) }
    }

    // ── Per-app meta ─────────────────────────────────────────────
    func appMeta(forKey key: String) -> AppMeta? {
        allMeta()[key]
    }

    func setAppMeta(_ meta: AppMeta, forKey key: String) {
        var all = allMeta()
        all[key] = meta
        if let data = try? JSONEncoder().encode(all) {
            defaults.set(data, forKey: CostReceiptKeys.appMeta)
        }
    }

    private func allMeta() -> [String: AppMeta] {
        guard let data = defaults.data(forKey: CostReceiptKeys.appMeta),
              let map = try? JSONDecoder().decode([String: AppMeta].self, from: data)
        else { return [:] }
        return map
    }

    // ── Counter (WRITER: ShieldConfiguration extension only) ──────
    private static let dayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.calendar = Calendar.current
        f.dateFormat = "yyyy-MM-dd"      // local calendar day → resets at local midnight
        return f
    }()

    /// Increment today's count for this token, with 5-second de-duplication
    /// (the system may ask the provider for a config several times per real
    /// open). Returns the post-increment (todayCount, weekCount). If the call
    /// is a duplicate within 5s, returns the current counts WITHOUT incrementing.
    func recordShield(tokenKey key: String, now: Date = Date()) -> (today: Int, week: Int) {
        var lastMap = allLastShown()
        let last = lastMap[key] ?? 0
        let nowEpoch = now.timeIntervalSince1970
        let isDuplicate = (nowEpoch - last) < 5.0

        var counts = allCounts()
        var perDay = counts[key] ?? [:]

        if !isDuplicate {
            let today = Self.dayFormatter.string(from: now)
            perDay[today, default: 0] += 1
            perDay = prune(perDay, now: now)
            counts[key] = perDay
            persist(counts: counts)

            lastMap[key] = nowEpoch
            persist(lastShown: lastMap)
            // The shield config extension is short-lived — force the counter to
            // disk before the process is torn down, or the increment is lost.
            defaults.synchronize()
        }

        return tally(perDay, now: now)
    }

    /// Read-only counts for the gate / receipt (never increments).
    func counts(forKey key: String, now: Date = Date()) -> (today: Int, week: Int) {
        tally(allCounts()[key] ?? [:], now: now)
    }

    private func tally(_ perDay: [String: Int], now: Date) -> (today: Int, week: Int) {
        let pruned = prune(perDay, now: now)
        let todayKey = Self.dayFormatter.string(from: now)
        let today = pruned[todayKey] ?? 0
        let week = pruned.values.reduce(0, +)
        return (today, week)
    }

    /// Keep only the last 7 local days (today + 6 prior).
    private func prune(_ perDay: [String: Int], now: Date) -> [String: Int] {
        let cal = Calendar.current
        let valid: Set<String> = Set((0..<7).compactMap { offset in
            cal.date(byAdding: .day, value: -offset, to: now).map { Self.dayFormatter.string(from: $0) }
        })
        return perDay.filter { valid.contains($0.key) }
    }

    private func allCounts() -> [String: [String: Int]] {
        guard let data = defaults.data(forKey: CostReceiptKeys.counts),
              let map = try? JSONDecoder().decode([String: [String: Int]].self, from: data)
        else { return [:] }
        return map
    }
    private func persist(counts: [String: [String: Int]]) {
        if let data = try? JSONEncoder().encode(counts) {
            defaults.set(data, forKey: CostReceiptKeys.counts)
        }
    }
    private func allLastShown() -> [String: Double] {
        guard let data = defaults.data(forKey: CostReceiptKeys.lastShown),
              let map = try? JSONDecoder().decode([String: Double].self, from: data)
        else { return [:] }
        return map
    }
    private func persist(lastShown: [String: Double]) {
        if let data = try? JSONEncoder().encode(lastShown) {
            defaults.set(data, forKey: CostReceiptKeys.lastShown)
        }
    }

    // ── Event log (append-only) ──────────────────────────────────
    /// Append a cost event. Never skip this — it is the V4 training flywheel.
    func appendEvent(_ event: CostEvent) {
        var queue = pendingEvents()
        queue.append(event)
        if queue.count > 500 { queue.removeFirst(queue.count - 500) }
        if let data = try? JSONEncoder().encode(queue) {
            defaults.set(data, forKey: CostReceiptKeys.pendingEvents)
        }
    }

    func pendingEvents() -> [CostEvent] {
        guard let data = defaults.data(forKey: CostReceiptKeys.pendingEvents),
              let events = try? JSONDecoder().decode([CostEvent].self, from: data)
        else { return [] }
        return events
    }

    func replacePendingEvents(_ events: [CostEvent]) {
        if let data = try? JSONEncoder().encode(events) {
            defaults.set(data, forKey: CostReceiptKeys.pendingEvents)
        }
    }

    // MARK: - Receipt text

    /// Builds the full Cost Receipt for a token. Used verbatim by the shield
    /// subtitle and the in-app reflection gate so they always agree.
    func receiptText(forKey key: String, todayCount: Int, weekCount: Int) -> String {
        let meta = appMeta(forKey: key)
        let nickname = (meta?.nickname).flatMap { $0.isEmpty ? nil : $0 } ?? "this app"
        let budget = meta?.weeklyBudget
        let spent = meta?.spentThisWeek
        let wage = hourlyWage
        let attempt = max(todayCount, 1)

        // Guard: never compute laborHours unless wage is real.
        let wageSet = wage > 0

        // TIER 1 — wage set AND over a logged budget.
        if wageSet, let budget, let spent, spent > budget {
            let over = spent - budget
            return "You're \(money(over)) over your \(nickname) cap — \(Self.formatHours(over / wage)) of extra work. Attempt #\(attempt) today."
        }

        // TIER 2 — wage set AND budget set (default anchor; uses budget so never $0).
        if wageSet, let budget, budget > 0 {
            return "You set a \(money(budget))/week cap on \(nickname). That's \(Self.formatHours(budget / wage)) of your work. Attempt #\(attempt) today."
        }

        // TIER 3 — no usable wage, but budget set (keep money, drop hours).
        if let budget, budget > 0 {
            return "You capped \(nickname) at \(money(budget))/week. Attempt #\(attempt) today. Still worth it?"
        }

        // TIER 4 — nothing set (count only; never show money or hours).
        return "Attempt #\(attempt) today. You've opened \(nickname) \(max(weekCount, attempt)) times this week. Still worth it?"
    }

    // MARK: - Formatting helpers

    /// Human hours, never a raw decimal. Includes its own qualifier
    /// ("about 6 hours" / "about 23 minutes" / "a few minutes") so callers do
    /// NOT prepend "about".
    static func formatHours(_ hours: Double) -> String {
        guard hours.isFinite, hours > 0 else { return "a few minutes" }
        if hours >= 1 {
            let n = Int(hours.rounded())
            return "about \(n) hour\(n == 1 ? "" : "s")"
        }
        let minutes = Int((hours * 60).rounded())
        if minutes >= 60 { return "about 1 hour" }   // 0.99h rounds to 60 min
        if minutes < 5 { return "a few minutes" }
        return "about \(minutes) minutes"
    }

    /// Dollars without trailing ".0"; two decimals only when needed.
    func money(_ amount: Double) -> String {
        if amount.rounded() == amount {
            return "$\(Int(amount))"
        }
        return String(format: "$%.2f", amount)
    }
}
