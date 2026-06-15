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
    static let pendingEvents  = "cr_pending_events"   // [CostEvent] — sync queue, drained to Supabase
    static let eventHistory   = "cr_event_history"    // [CostEvent] — durable on-device log, NEVER cleared by sync (MAIN APP ONLY — never read/written by an extension)
    static let monthUnlocks   = "cr_month_unlocks"    // [tokenKey: [yyyy-MM: Int]] — tiny per-app unlock tally the shield reads cheaply
    static let activeToken    = "cr_active_token"     // Data (serialized ApplicationToken)
    static let reflectionPending = "cr_reflection_pending" // Bool
    static let unlockUntil    = "cr_unlock_until"     // Date
    static let unlockToken    = "cr_unlock_token"     // Data (serialized ApplicationToken)
}

/// Impulse reasons offered by the in-app reflection gate dropdown. Stored on
/// the CostEvent (on-device only) and surfaced as "top impulse reason" in the
/// weekly report. Order is the display order.
enum ImpulseReason: String, Codable, CaseIterable {
    case bored        = "Bored"
    case stressed     = "Stressed / anxious"
    case saleFOMO     = "Sale / FOMO"
    case sawAnAd      = "Saw an ad"
    case treatingSelf = "Treating myself"
    case habit        = "Just habit"
    case other        = "Other"
}

// MARK: - Models

struct AppMeta: Codable, Equatable {
    var nickname: String
    // Stored under the legacy `weeklyBudget` JSON key (kept so already-saved
    // onboarding data still decodes) but treated as a MONTHLY cap everywhere it
    // is displayed. Dollars; nil == unset.
    var weeklyBudget: Double?
    var spentThisWeek: Double?    // legacy/unused; never inferred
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
    var reason: String?           // ImpulseReason.rawValue — local only, powers the weekly report (never synced)

    // Explicit init so `reason` is optional at every existing call site and
    // absent in old stored events decodes to nil (synthesized Decodable maps a
    // missing key for an Optional to nil).
    init(
        id: String,
        occurredAt: Date,
        tokenKey: String,
        shieldShownCount: Int,
        reflectionText: String?,
        outcome: String,
        unlockDurationGranted: Int,
        reason: String? = nil
    ) {
        self.id = id
        self.occurredAt = occurredAt
        self.tokenKey = tokenKey
        self.shieldShownCount = shieldShownCount
        self.reflectionText = reflectionText
        self.outcome = outcome
        self.unlockDurationGranted = unlockDurationGranted
        self.reason = reason
    }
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
    /// Append a cost event to the small, capped `pendingEvents` sync queue.
    ///
    /// MEMORY: this is called from the shield ACTION extension too, so it must
    /// stay cheap — it only ever touches the ≤500-element pending queue. The
    /// heavy durable `eventHistory` is written ONLY by the main app (see
    /// `archivePendingToHistory`), never from an extension.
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

    // ── Durable on-device history (MAIN APP ONLY) ────────────────
    // Decoding the whole history (up to ~2000 events) is far too heavy for a
    // memory-limited shield extension, so it is confined to the main app, which
    // archives drained pending events into it during foreground reconciliation.

    /// Archive a batch of events into the durable history (dedup by id). Also
    /// bumps the compact monthly-unlock tally so the shield never has to scan
    /// the full history to compute remaining budget. MAIN APP ONLY.
    func archivePendingToHistory(_ events: [CostEvent]) {
        guard !events.isEmpty else { return }
        var hist = allEvents()
        let known = Set(hist.map(\.id))
        let fresh = events.filter { !known.contains($0.id) }
        guard !fresh.isEmpty else { return }
        hist.append(contentsOf: fresh)
        // Keep ~26 weeks so the rolling 12-week report window always has source
        // data, with a hard cap as a safety valve.
        let cutoff = Date().addingTimeInterval(-26 * 7 * 24 * 3600)
        hist = hist.filter { $0.occurredAt >= cutoff }
        if hist.count > 2000 { hist.removeFirst(hist.count - 2000) }
        if let data = try? JSONEncoder().encode(hist) {
            defaults.set(data, forKey: CostReceiptKeys.eventHistory)
        }
        for e in fresh where e.outcome == CostOutcome.proceeded.rawValue {
            bumpMonthlyUnlock(tokenKey: e.tokenKey, at: e.occurredAt)
        }
    }

    /// Every resolved bypass attempt ever recorded (within the retention window),
    /// across all blocked apps. On-device only. MAIN APP ONLY (heavy decode).
    func allEvents() -> [CostEvent] {
        guard let data = defaults.data(forKey: CostReceiptKeys.eventHistory),
              let events = try? JSONDecoder().decode([CostEvent].self, from: data)
        else { return [] }
        return events
    }

    func events(from start: Date, to end: Date) -> [CostEvent] {
        allEvents().filter { $0.occurredAt >= start && $0.occurredAt < end }
    }

    // ── Per-app budget (treated as a MONTHLY cap) ────────────────
    // NOTE: the stored value lives under AppMeta.weeklyBudget for back-compat
    // with already-saved onboarding data, but its semantics are monthly
    // everywhere it is displayed (shield receipt + weekly report).

    func monthlyBudget(forKey key: String) -> Double? {
        guard let b = appMeta(forKey: key)?.weeklyBudget, b > 0 else { return nil }
        return b
    }

    private static let monthKeyFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.calendar = Calendar.current
        f.dateFormat = "yyyy-MM"
        return f
    }()

    /// Granted unlocks (outcome == proceeded) for this token in the current
    /// calendar month, read from the COMPACT `cr_month_unlocks` tally — cheap
    /// enough for the shield extension (no full-history decode). We can't observe
    /// real purchase amounts, so each indulgence is valued at one full budget.
    func unlocksThisMonth(forKey key: String, now: Date = Date()) -> Int {
        let monthKey = Self.monthKeyFormatter.string(from: now)
        return allMonthUnlocks()[key]?[monthKey] ?? 0
    }

    /// Increment the compact monthly-unlock tally. Call once per granted unlock,
    /// from the main app. Keeps only the current + previous month.
    func bumpMonthlyUnlock(tokenKey key: String, at date: Date = Date()) {
        let monthKey = Self.monthKeyFormatter.string(from: date)
        var all = allMonthUnlocks()
        var perMonth = all[key] ?? [:]
        perMonth[monthKey, default: 0] += 1
        // Prune to current + previous month so the map stays tiny.
        let valid = Set([
            Self.monthKeyFormatter.string(from: date),
            Self.monthKeyFormatter.string(from: Calendar.current.date(byAdding: .month, value: -1, to: date) ?? date)
        ])
        perMonth = perMonth.filter { valid.contains($0.key) }
        all[key] = perMonth
        if let data = try? JSONEncoder().encode(all) {
            defaults.set(data, forKey: CostReceiptKeys.monthUnlocks)
        }
    }

    private func allMonthUnlocks() -> [String: [String: Int]] {
        guard let data = defaults.data(forKey: CostReceiptKeys.monthUnlocks),
              let map = try? JSONDecoder().decode([String: [String: Int]].self, from: data)
        else { return [:] }
        return map
    }

    /// (budget, remaining) for this calendar month, or nil if no budget is set
    /// for the app — callers fall back to the standard receipt in that case.
    /// Reads only tiny dictionaries, so it is safe inside the shield extension.
    func budgetRemainingThisMonth(forKey key: String, now: Date = Date()) -> (budget: Double, remaining: Double)? {
        guard let budget = monthlyBudget(forKey: key) else { return nil }
        let spent = Double(unlocksThisMonth(forKey: key, now: now)) * budget
        return (budget, max(0, budget - spent))
    }

    // MARK: - Receipt text

    /// Builds the full Cost Receipt for a token. Used verbatim by the shield
    /// subtitle and the in-app reflection gate so they always agree.
    ///
    /// Budget-aware (Task 2): when the user set a budget for this app, the
    /// receipt names the app, states the monthly budget, and shows how much is
    /// left this month (work-hours added when an hourly wage is known). With no
    /// budget for the app it falls back gracefully to the standard count receipt.
    func receiptText(forKey key: String, todayCount: Int, weekCount: Int, now: Date = Date()) -> String {
        let meta = appMeta(forKey: key)
        let nickname = (meta?.nickname).flatMap { $0.isEmpty ? nil : $0 } ?? "this app"
        let wage = hourlyWage
        let wageSet = wage > 0
        let attempt = max(todayCount, 1)

        // BUDGET-AWARE — app name + monthly budget + remaining this month.
        if let (budget, remaining) = budgetRemainingThisMonth(forKey: key, now: now) {
            if remaining >= budget {
                // Nothing indulged yet this month — the full allowance is intact.
                let hours = wageSet ? " — \(Self.formatHours(budget / wage)) of work" : ""
                return "\(nickname): \(money(budget)) left this month\(hours). Opening it is how that goes. Attempt #\(attempt) today."
            } else if remaining > 0 {
                return "\(nickname): \(money(remaining)) of \(money(budget)) left this month. Attempt #\(attempt) today. Still worth it?"
            } else {
                return "\(nickname): \(money(0)) left this month — your \(money(budget)) cap is gone. Attempt #\(attempt) today."
            }
        }

        // FALLBACK — no budget set for this app (count only; never invent money).
        if wageSet {
            return "Attempt #\(attempt) today on \(nickname). Every open chips away at the work behind your money. Still worth it?"
        }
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
