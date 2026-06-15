import Foundation
import SwiftUI
import Combine
import Security
import UserNotifications

class ChallengeManager: ObservableObject {

    static let shared = ChallengeManager()

    private let defaults = UserDefaults(suiteName: "group.serenity.centsaura") ?? .standard

    // ── Published state ───────────────────────────────────────
    @Published var challengeActive: Bool = false
    @Published var challengeStartDate: Date? = nil
    @Published var currentStreak: Int = 0
    @Published var longestStreak: Int = 0
    @Published var totalDaysCompleted: Int = 0
    @Published var lastCheckedDate: Date? = nil
    @Published var bypassCount: Int = 0
    @Published var savedAmount: Double = 0
    @Published var journalEntries: [JournalEntry] = []
    @Published var userGoal: String = ""
    @Published var userName: String = ""

    @Published var baseRepCount: Int = 10 {
        didSet { saveToDefaults() }
    }

    // ── In-App Notifications ──────────────────────────────────
    @Published var appNotifications: [AppNotification] = []

    var unreadNotificationCount: Int {
        appNotifications.filter { !$0.isRead }.count
    }

    func addNotification(_ notification: AppNotification) {
        appNotifications.insert(notification, at: 0)
        saveToDefaults()
    }

    func markAllNotificationsRead() {
        appNotifications = appNotifications.map { var n = $0; n.isRead = true; return n }
        saveToDefaults()
    }

    private func seedDevMessages() {
        guard !appNotifications.contains(where: { $0.category == .devMessage }) else { return }
        let messages: [AppNotification] = [
            AppNotification(
                title: "Big things are coming 🚀",
                body: "We're building leaderboards, friend challenges, and savings goals. Stay tuned for the next update. — Team Centsaura",
                date: Date().addingTimeInterval(-3600),
                category: .devMessage
            ),
            AppNotification(
                title: "Welcome to Centsaura 👋",
                body: "You made a real commitment today. We're proud of you for starting. Good luck. — Team Centsaura",
                date: Date().addingTimeInterval(-7200),
                category: .devMessage
            ),
        ]
        appNotifications.append(contentsOf: messages)
        saveToDefaults()
    }

    // ── Weekly Punishment Tracking ────────────────────────────
    @Published var weeklyUnlockCount: Int = 0
    @Published var weekStartDate: Date = Date()
    @Published var hardBlockedUntil: Date? = nil
    @Published var completionScreenSeen: Bool = false

    // ── Accessibility & personalisation ──────────────────────
    @Published var accessibilityMode: Bool = false      // breathing-only bypass challenges

    // ── Grace day (1 per challenge, preserves streak on use) ─
    @Published var graceDaysRemaining: Int = 1

    // ── Emergency pause (one 24-hour pause per challenge) ────
    @Published var emergencyPauseUsed: Bool = false
    @Published var emergencyPauseEnd: Date? = nil

    // ── Bypass trigger journal ────────────────────────────────
    @Published var bypassJournalEntries: [BypassJournalEntry] = []

    // ── Coping choices selected during bypass flow ────────────
    @Published var bypassCopingChoices: [BypassCopingChoice] = []

    // ── Reward audit entries (emotion + need per bypass) ──────
    @Published var bypassAuditEntries: [BypassAuditEntry] = []
    @Published var lastBypassEmotion: EmotionTag? = nil

    // ── Vault items (48-hour locked) ──────────────────────────
    @Published var vaultItems: [VaultItem] = []

    // ── Day 31 transition flag ────────────────────────────────
    @Published var day31Shown: Bool = false

    // ── Last bypass date (used to prevent clean-day award on bypass day) ──
    @Published var lastBypassDate: Date? = nil

    // ── Anti-cheat bypass tracking ────────────────────────────────────────
    @Published var weeklyBypassAttempts: Int = 0
    @Published var bypassTimestamps: [Date] = []

    // ── Current random challenge ──────────────────────────────
    @Published var currentChallengeType: ChallengeType = .pushups

    // ── Keys ──────────────────────────────────────────────────
    private let kChallengeActive  = "challenge_active"
    private let kStartDate        = "challenge_start_date"
    private let kCurrentStreak    = "current_streak"
    private let kLongestStreak    = "longest_streak"
    private let kTotalDays        = "total_days_completed"
    private let kLastChecked      = "last_checked_date"
    private let kBypassCount      = "bypass_count"
    private let kSavedAmount      = "saved_amount"
    private let kJournalEntries   = "journal_entries"
    private let kBaseReps         = "base_rep_count"
    private let kWeeklyUnlocks    = "weekly_unlock_count"
    private let kWeekStart        = "week_start_date"
    private let kHardBlockedUntil      = "hard_blocked_until"
    private let kUserGoal              = "user_goal"
    private let kUserName              = "user_name"
    private let kCompletionScreenSeen  = "completion_screen_seen"
    private let kAppNotifications      = "app_notifications"
    private let kAccessibilityMode     = "accessibility_mode"
    private let kGraceDaysRemaining    = "grace_days_remaining"
    private let kEmergencyPauseUsed    = "emergency_pause_used"
    private let kEmergencyPauseEnd     = "emergency_pause_end"
    private let kBypassJournalEntries  = "bypass_journal_entries"
    private let kVaultItems            = "vault_items"
    private let kDay31Shown            = "day31_shown"
    private let kLastBypassDate        = "last_bypass_date"
    private let kWeeklyBypassAttempts  = "weekly_bypass_attempts"
    private let kBypassLog             = "bypass_log"
    private let kBypassCopingChoices   = "bypass_coping_choices"
    private let kBypassAuditEntries    = "bypass_audit_entries"

    init() {
        loadPrimitivesFromDefaults()
        checkWeeklyReset()
        checkDayRollover()
        pickRandomChallenge()
        publishShieldHandoffState()
        seedDevMessages()
        // Defer JSON array decodes to after first render — keeps launch synchronous path fast
        DispatchQueue.main.async { [weak self] in
            self?.decodeStoredArrays()
        }
    }

    // ── Punishment Deadline ───────────────────────────────────

    private let kPunishmentDeadline = "punishment_deadline"

    /// The 3-hour deadline set when the user taps the shield button.
    var punishmentDeadline: Date? {
        defaults.object(forKey: kPunishmentDeadline) as? Date
    }

    var punishmentTimeRemaining: TimeInterval {
        guard let d = punishmentDeadline else { return 0 }
        return max(d.timeIntervalSinceNow, 0)
    }

    var punishmentDeadlineExpired: Bool {
        guard let d = punishmentDeadline else { return false }
        return Date() > d
    }

    func clearPunishmentDeadline() {
        defaults.removeObject(forKey: kPunishmentDeadline)
        defaults.synchronize()
    }

    func clearPunishmentNotifications() {
        appNotifications.removeAll { $0.category == .punishment }
        saveToDefaults()
    }

    /// Called when the 3-hour deadline passes without completing the punishment.
    func handleExpiredPunishment() {
        currentStreak = 0
        bypassCount += 1
        weeklyUnlockCount += 1
        if weeklyUnlockCount >= 10 { triggerHardBlock() }
        ShieldEventSync.shared.recordLocalEvent(ShieldEvent(
            kind: "punishment_expired",
            challengeType: currentChallengeType.rawValue
        ))
        clearPunishmentDeadline()
        clearPunishmentNotifications()
        clearPendingChallenge()
        defaults.set(false, forKey: "punishment_pending")
        defaults.synchronize()
        addNotification(AppNotification(
            title: "Challenge failed",
            body: "You didn't complete your challenge within 3 hours. Your streak has been reset.",
            date: Date(),
            category: .punishment
        ))
        saveToDefaults()
    }

    // ── Screen Time Passcode ──────────────────────────────────

    /// Returns the passcode for display during onboarding. Generates + saves to Keychain on first call.
    var setupPasscode: String {
        if let existing = PasscodeKeychain.load() { return existing }
        let new = ChallengeManager.generatePasscode()
        PasscodeKeychain.save(new)
        return new
    }

    /// Returns the passcode only after the 30-day challenge is complete.
    var revealedPasscode: String? {
        guard challengeComplete else { return nil }
        return PasscodeKeychain.load()
    }

    private static func generatePasscode() -> String {
        // 32 chars — long enough that copy is required, memorization is impossible
        // Excludes visually ambiguous chars (0/O, 1/l/I)
        let chars = Array("abcdefghjkmnpqrstuvwxyzABCDEFGHJKMNPQRSTUVWXYZ23456789")
        return String((0..<32).map { _ in chars.randomElement()! })
    }

    // ── Computed: Challenge ───────────────────────────────────
    var currentDay: Int {
        guard let start = challengeStartDate else { return 0 }
        let days = Calendar.current.dateComponents([.day], from: start, to: Date()).day ?? 0
        return min(days + 1, challengeDuration)
    }
    let challengeDuration = 30
    var daysRemaining: Int { max(challengeDuration - currentDay, 0) }
    var progress: Double { Double(currentDay) / Double(challengeDuration) }
    var challengeComplete: Bool { currentDay >= challengeDuration && challengeActive }

    // ── Computed: Aura ────────────────────────────────────────
    var auraXP: Int {
        (currentStreak * 10) + (totalDaysCompleted * 5) + Int(savedAmount * 2)
    }

    var auraLevel: Int {
        switch auraXP {
        case 0..<100:     return 1
        case 100..<250:   return 2
        case 250..<500:   return 3
        case 500..<800:   return 4
        case 800..<1200:  return 5
        case 1200..<1700: return 6
        case 1700..<2300: return 7
        case 2300..<3000: return 8
        case 3000..<4000: return 9
        default:          return min(10 + (auraXP - 4000) / 1000, 100)
        }
    }

    var auraTitle: String {
        switch auraLevel {
        case 1:  return "Penny Padawan"
        case 2:  return "Budget Apprentice"
        case 3:  return "Frugal Initiate"
        case 4:  return "Thrift Warrior"
        case 5:  return "Savings Sentinel"
        case 6:  return "Wallet Guardian"
        case 7:  return "Fiscal Sage"
        case 8:  return "Aura Ascendant"
        case 9:  return "Wealth Mystic"
        default: return "Enlightened"
        }
    }

    var xpToNextLevel: Int {
        let thresholds = [100, 250, 500, 800, 1200, 1700, 2300, 3000, 4000]
        for t in thresholds { if auraXP < t { return t - auraXP } }
        return max(0, ((auraLevel - 9) * 1000 + 5000) - auraXP)
    }

    // ── Computed: Journal Insights ────────────────────────────

    // Maps a journal mood tag to its numeric score 1 to 5.
    func moodScore(_ mood: EmotionTag) -> Int {
        mood.score
    }

    // Average temptation level for the current calendar week
    var avgTemptationThisWeek: Double {
        let entries = journalEntries.filter {
            Calendar.current.isDate($0.date, equalTo: Date(), toGranularity: .weekOfYear)
        }
        guard !entries.isEmpty else { return 0 }
        return Double(entries.map(\.temptationLevel).reduce(0, +)) / Double(entries.count)
    }

    // Average mood score for the last 7 journal entries
    var recentMoodAverage: Double {
        let recent = Array(journalEntries.prefix(7))
        guard !recent.isEmpty else { return 3 }
        return Double(recent.map { moodScore($0.mood) }.reduce(0, +)) / Double(recent.count)
    }

    // Bypass journal entries created this calendar week
    var bypassesThisWeek: Int {
        bypassJournalEntries.filter {
            Calendar.current.isDate($0.date, equalTo: Date(), toGranularity: .weekOfYear)
        }.count
    }

    // Times user chose a coping action instead of taking the challenge
    var copingWinsCount: Int { bypassCopingChoices.count }

    // Average temptation per weekday (index 0=Sun … 6=Sat) for last 30 entries
    var temptationByWeekday: [Double] {
        var totals = Array(repeating: 0, count: 7)
        var counts = Array(repeating: 0, count: 7)
        for entry in journalEntries.prefix(30) {
            let weekday = Calendar.current.component(.weekday, from: entry.date) - 1
            totals[weekday] += entry.temptationLevel
            counts[weekday] += 1
        }
        return (0..<7).map { counts[$0] > 0 ? Double(totals[$0]) / Double(counts[$0]) : 0 }
    }

    // Weekday name of highest average temptation (requires ≥4 entries)
    var hardestWeekdayName: String? {
        guard journalEntries.count >= 4 else { return nil }
        let days = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
        let byDay = temptationByWeekday
        guard let maxVal = byDay.max(), maxVal > 0 else { return nil }
        let idx = byDay.firstIndex(of: maxVal) ?? 0
        return days[idx]
    }

    var snarkMessage: String {
        switch currentStreak {
        case 0:       return "day 1 hits different. or so they say."
        case 1:       return "one whole day. your bank is impressed."
        case 2:       return "two days clean. amazon is concerned."
        case 3:       return "three days? temu is writing you a breakup letter."
        case 4...6:   return "okay okay. you might actually do this."
        case 7...13:  return "a week strong. your wallet said thank you."
        case 14...20: return "halfway there. the algorithm misses you."
        case 21...29: return "almost legendary. don't blow it now."
        case 30:      return "30 days. you are genuinely built different."
        default:      return "your wallet called. it said thank you."
        }
    }

    // ── Computed: Punishment ──────────────────────────────────

    var isHardBlocked: Bool {
        guard let blockedUntil = hardBlockedUntil else { return false }
        return Date() < blockedUntil
    }

    var hardBlockTimeRemaining: TimeInterval {
        guard let blockedUntil = hardBlockedUntil else { return 0 }
        return max(blockedUntil.timeIntervalSince(Date()), 0)
    }

    var repsRequired: Int {
        switch weeklyUnlockCount {
        case 0...1:  return baseRepCount
        case 2...3:  return baseRepCount + 5
        case 4...5:  return baseRepCount + 10
        case 6...8:  return baseRepCount + 15
        default:     return baseRepCount + 20
        }
    }

    var nextAttemptTriggersHardBlock: Bool {
        return weeklyUnlockCount >= 9
    }

    var unlockWarningMessage: String {
        switch weeklyUnlockCount {
        case 0...1: return "you tried to open a blocked app. time to pay up."
        case 2...3: return "again? reps are going up every time."
        case 4...5: return "really doing this \(weeklyUnlockCount + 1) times."
        case 6...8: return "last warning before a full day block."
        default:    return "one more attempt and you're blocked for the day."
        }
    }

    // ── Computed: Emergency Pause ─────────────────────────────

    var emergencyPauseActive: Bool {
        guard let end = emergencyPauseEnd else { return false }
        return Date() < end
    }

    var emergencyPauseTimeRemaining: TimeInterval {
        guard let end = emergencyPauseEnd else { return 0 }
        return max(end.timeIntervalSinceNow, 0)
    }

    // ── Computed: Vault ───────────────────────────────────────

    var vaultConversionRate: Double {
        let decided = vaultItems.filter { $0.decision != nil }
        guard !decided.isEmpty else { return 0 }
        return Double(decided.filter { $0.decision == .bought }.count) / Double(decided.count)
    }

    var unlockedVaultItems: [VaultItem] { vaultItems.filter { $0.isUnlocked && $0.decision == nil } }
    var lockedVaultItems: [VaultItem]   { vaultItems.filter { !$0.isUnlocked } }

    // ── Actions: Emergency Pause ──────────────────────────────

    func activateEmergencyPause() {
        guard !emergencyPauseUsed else { return }
        emergencyPauseUsed = true
        emergencyPauseEnd  = Date().addingTimeInterval(24 * 3600)
        saveToDefaults()
    }

    func clearEmergencyPause() {
        emergencyPauseEnd = nil
        saveToDefaults()
    }

    // ── Actions: Bypass Journal ───────────────────────────────

    func addBypassJournalEntry(response: String, challengeType: ChallengeType) {
        bypassJournalEntries.insert(
            BypassJournalEntry(date: Date(), response: response, challengeType: challengeType),
            at: 0
        )
        saveToDefaults()
    }

    // ── Actions: Vault ────────────────────────────────────────

    func addVaultItem(name: String, estimatedCost: Double = 0) {
        vaultItems.insert(VaultItem(name: name, estimatedCost: estimatedCost, savedAt: Date()), at: 0)
        saveToDefaults()
    }

    func recordVaultDecision(id: UUID, decision: VaultItem.VaultDecision, emotion: EmotionTag? = nil) {
        guard let i = vaultItems.firstIndex(where: { $0.id == id }) else { return }
        vaultItems[i].decision   = decision
        vaultItems[i].emotionTag = emotion
        saveToDefaults()
    }

    // ── Random Challenge ──────────────────────────────────────

    func pickRandomChallenge() {
        if accessibilityMode {
            currentChallengeType = [.typing, .unscramble, .wallSit].randomElement() ?? .typing
        } else {
            currentChallengeType = ChallengeType.allCases.randomElement() ?? .pushups
        }
    }

    // ── Actions: Goal ─────────────────────────────────────────

    func saveGoal(_ goal: String) {
        userGoal = goal
        defaults.set(goal, forKey: kUserGoal)
    }

    func saveName(_ name: String) {
        userName = name
        defaults.set(name, forKey: kUserName)
    }

    // ── Actions: Punishment ───────────────────────────────────

    func recordPunishment(useGraceDay: Bool = false) {
        weeklyUnlockCount += 1
        bypassCount += 1
        if useGraceDay && graceDaysRemaining > 0 {
            graceDaysRemaining -= 1
            // Grace day: streak preserved — do NOT mark today as a bypass day
        } else {
            currentStreak = 0
            lastBypassDate = Date()   // Track so checkDayRollover won't award clean day
        }
        if weeklyUnlockCount >= 10 { triggerHardBlock() }
        ShieldEventSync.shared.recordLocalEvent(ShieldEvent(
            kind: "punishment_completed",
            repsCompleted: currentChallengeType.usesMotion ? repsRequired : nil,
            challengeType: currentChallengeType.rawValue
        ))
        pickRandomChallenge()
        clearPendingChallenge()
        defaults.set(false, forKey: "punishment_pending")
        defaults.synchronize()
        saveToDefaults()
    }

    /// Escalation path from the reflection gate: the user chose push-ups instead
    /// of writing. Arm the existing QuickPose challenge (UnlockView reads these).
    func triggerPunishment() {
        currentChallengeType = .pushups
        defaults.set(true, forKey: "punishment_pending")
        if defaults.object(forKey: "punishment_deadline") == nil {
            defaults.set(Date().addingTimeInterval(3 * 60 * 60), forKey: "punishment_deadline")
        }
        defaults.synchronize()
    }

    func triggerHardBlock() {
        let calendar = Calendar.current
        let endOfDay = calendar.date(
            bySettingHour: 23, minute: 59, second: 59, of: Date()
        ) ?? Date().addingTimeInterval(86400)
        hardBlockedUntil = endOfDay
        saveToDefaults()
    }

    func checkWeeklyReset() {
        let calendar = Calendar.current
        let now = Date()
        let daysSinceWeekStart = calendar.dateComponents([.day], from: weekStartDate, to: now).day ?? 0
        if daysSinceWeekStart >= 7 {
            weeklyUnlockCount = 0
            weeklyBypassAttempts = 0
            bypassTimestamps = []
            weekStartDate = calendar.date(
                from: calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: now)
            ) ?? now
            saveToDefaults()
        }
        if let blocked = hardBlockedUntil, blocked < now {
            hardBlockedUntil = nil
            saveToDefaults()
        }
    }

    // ── Actions: Challenge ────────────────────────────────────

    func saveSettings() { saveToDefaults() }

    func startChallenge() {
        challengeActive = true
        challengeStartDate = Date()
        currentStreak = 0
        totalDaysCompleted = 0
        lastCheckedDate = Date()
        saveToDefaults()
    }

    func completeDayClean() {
        currentStreak += 1
        totalDaysCompleted += 1
        if currentStreak > longestStreak { longestStreak = currentStreak }
        lastCheckedDate = Date()
        saveToDefaults()
    }

    func recordBypass() {
        currentStreak = 0
        bypassCount += 1
        lastBypassDate = Date()
        saveToDefaults()
    }

    // ── Anti-cheat: track each time UnlockView is opened today ──

    var dailyBypassCount: Int {
        let today = Calendar.current.startOfDay(for: Date())
        return bypassTimestamps.filter { Calendar.current.startOfDay(for: $0) == today }.count
    }

    func recordBypassAttempt() {
        bypassTimestamps.append(Date())
        weeklyBypassAttempts += 1
        saveToDefaults()
    }

    func addSaving(_ amount: Double) {
        savedAmount += amount
        saveToDefaults()
    }

    func addJournalEntry(mood: EmotionTag, temptationLevel: Int, note: String) {
        let entry = JournalEntry(date: Date(), mood: mood, temptationLevel: temptationLevel, note: note)
        journalEntries.insert(entry, at: 0)
        saveToDefaults()
    }

    func resetChallenge() {
        challengeActive = false
        challengeStartDate = nil
        currentStreak = 0
        longestStreak = 0
        totalDaysCompleted = 0
        lastCheckedDate = nil
        bypassCount = 0
        savedAmount = 0
        journalEntries = []
        weeklyUnlockCount    = 0
        hardBlockedUntil     = nil
        completionScreenSeen = false
        appNotifications     = []
        graceDaysRemaining   = 1
        emergencyPauseUsed   = false
        emergencyPauseEnd    = nil
        bypassJournalEntries = []
        vaultItems           = []
        day31Shown           = false
        lastBypassDate       = nil
        weeklyBypassAttempts = 0
        bypassTimestamps     = []
        // Preserve accessibilityMode (a user preference, not challenge state)
        PasscodeKeychain.delete()
        saveToDefaults()
        seedDevMessages()
    }

    func checkDayRollover() {
        guard challengeActive else { return }
        guard let lastChecked = lastCheckedDate else {
            // First launch after startChallenge — just record date, don't award a day
            lastCheckedDate = Date()
            saveToDefaults()
            return
        }
        let movedToNewDay = !Calendar.current.isDate(lastChecked, inSameDayAs: Date())
        guard movedToNewDay else { return }

        // Don't award a clean day if a bypass happened on the day that just ended
        let bypassHappenedYesterday: Bool = {
            guard let bypassDate = lastBypassDate else { return false }
            return Calendar.current.isDate(bypassDate, inSameDayAs: lastChecked)
        }()

        if bypassHappenedYesterday {
            // Day ended with a bypass — don't award clean day, just advance the date
            lastCheckedDate = Date()
            saveToDefaults()
        } else {
            completeDayClean()
        }
    }

    // ── DEV TESTING HELPERS — DELETE BEFORE RELEASE ──────────

    func devAdvanceDay() {
        guard let start = challengeStartDate else { return }
        challengeStartDate = Calendar.current.date(byAdding: .day, value: -1, to: start)
        saveToDefaults()
    }

    func devGoBackDay() {
        guard let start = challengeStartDate else { return }
        // Don't go before day 1
        let newStart = Calendar.current.date(byAdding: .day, value: 1, to: start) ?? start
        let dayOne = Calendar.current.date(byAdding: .day, value: -1, to: Date()) ?? Date()
        challengeStartDate = newStart > dayOne ? dayOne : newStart
        saveToDefaults()
    }

    func devSkipToDay(_ day: Int) {
        challengeStartDate = Calendar.current.date(byAdding: .day, value: -(day - 1), to: Date())
        saveToDefaults()
    }

    func devSimulatePunishment() {
        defaults.set(true, forKey: "punishment_pending")
        let deadline = Date().addingTimeInterval(3 * 60 * 60)
        defaults.set(deadline, forKey: "punishment_deadline")
        defaults.synchronize()
    }

    func devTriggerDeadlineExpiry() {
        // Set deadline to 1 second in the past to immediately trigger expiry on next launch
        defaults.set(Date().addingTimeInterval(-1), forKey: "punishment_deadline")
        defaults.set(true, forKey: "punishment_pending")
        defaults.synchronize()
    }

    // ── Persistence ───────────────────────────────────────────

    func saveToDefaults() {
        defaults.set(challengeActive,    forKey: kChallengeActive)
        defaults.set(challengeStartDate, forKey: kStartDate)
        defaults.set(currentStreak,      forKey: kCurrentStreak)
        defaults.set(longestStreak,      forKey: kLongestStreak)
        defaults.set(totalDaysCompleted, forKey: kTotalDays)
        defaults.set(lastCheckedDate,    forKey: kLastChecked)
        defaults.set(bypassCount,        forKey: kBypassCount)
        defaults.set(savedAmount,        forKey: kSavedAmount)
        defaults.set(baseRepCount,       forKey: kBaseReps)
        defaults.set(weeklyUnlockCount,  forKey: kWeeklyUnlocks)
        defaults.set(weekStartDate,      forKey: kWeekStart)
        defaults.set(hardBlockedUntil,   forKey: kHardBlockedUntil)
        defaults.set(userGoal,               forKey: kUserGoal)
        defaults.set(userName,               forKey: kUserName)
        defaults.set(completionScreenSeen,   forKey: kCompletionScreenSeen)
        if let data = try? JSONEncoder().encode(journalEntries) {
            defaults.set(data, forKey: kJournalEntries)
        }
        if let data = try? JSONEncoder().encode(appNotifications) {
            defaults.set(data, forKey: kAppNotifications)
        }
        defaults.set(accessibilityMode,  forKey: kAccessibilityMode)
        defaults.set(graceDaysRemaining,  forKey: kGraceDaysRemaining)
        defaults.set(emergencyPauseUsed,  forKey: kEmergencyPauseUsed)
        defaults.set(emergencyPauseEnd,   forKey: kEmergencyPauseEnd)
        defaults.set(day31Shown,          forKey: kDay31Shown)
        if let data = try? JSONEncoder().encode(bypassJournalEntries) {
            defaults.set(data, forKey: kBypassJournalEntries)
        }
        if let data = try? JSONEncoder().encode(vaultItems) {
            defaults.set(data, forKey: kVaultItems)
        }
        defaults.set(lastBypassDate, forKey: kLastBypassDate)
        defaults.set(weeklyBypassAttempts, forKey: kWeeklyBypassAttempts)
        if let data = try? JSONEncoder().encode(bypassTimestamps) {
            defaults.set(data, forKey: kBypassLog)
        }
        if let data = try? JSONEncoder().encode(bypassCopingChoices) {
            defaults.set(data, forKey: kBypassCopingChoices)
        }
        if let data = try? JSONEncoder().encode(bypassAuditEntries) {
            defaults.set(data, forKey: kBypassAuditEntries)
        }
        publishShieldHandoffState()
    }

    /// Mirrors the values the shield extensions need into the shared App Group.
    /// The extensions run in their own process and can't call into ChallengeManager,
    /// so the shield reads `next_required_reps` to state the exact cost on screen
    /// and the action extension echoes it into the pending-challenge payload.
    func publishShieldHandoffState() {
        defaults.set(repsRequired, forKey: "next_required_reps")
    }

    /// Clears the pending-challenge handoff written by the shield action extension.
    /// Called when the challenge is completed or its 3-hour deadline lapses.
    private func clearPendingChallenge() {
        defaults.removeObject(forKey: "pending_challenge")
        defaults.removeObject(forKey: "pending_challenge_intent")
        defaults.removeObject(forKey: "pending_challenge_reps")
        defaults.removeObject(forKey: "pending_challenge_app_token")
        cancelShieldScheduledNotifications()
    }

    /// Cancels the still-pending local notifications the shield action extension
    /// scheduled for this cycle. Without this, completing the challenge early
    /// leaves the +3h "Challenge expired" banner (and the +30m "Still locked"
    /// reminder) armed — they would fire later with copy that contradicts the
    /// completed challenge.
    private func cancelShieldScheduledNotifications() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(
            withIdentifiers: ["challenge-resume", "challenge-reminder", "challenge-expired"]
        )
    }

    // Fast path — primitives only, no JSON decode. Called synchronously in init().
    private func loadPrimitivesFromDefaults() {
        challengeActive    = defaults.bool(forKey: kChallengeActive)
        challengeStartDate = defaults.object(forKey: kStartDate) as? Date
        currentStreak      = defaults.integer(forKey: kCurrentStreak)
        longestStreak      = defaults.integer(forKey: kLongestStreak)
        totalDaysCompleted = defaults.integer(forKey: kTotalDays)
        lastCheckedDate    = defaults.object(forKey: kLastChecked) as? Date
        bypassCount        = defaults.integer(forKey: kBypassCount)
        savedAmount        = defaults.double(forKey: kSavedAmount)
        weeklyUnlockCount  = defaults.integer(forKey: kWeeklyUnlocks)
        weekStartDate      = defaults.object(forKey: kWeekStart) as? Date ?? Date()
        hardBlockedUntil   = defaults.object(forKey: kHardBlockedUntil) as? Date
        baseRepCount       = defaults.integer(forKey: kBaseReps) == 0 ? 10 : defaults.integer(forKey: kBaseReps)
        userGoal              = defaults.string(forKey: kUserGoal) ?? ""
        userName              = defaults.string(forKey: kUserName) ?? ""
        completionScreenSeen  = defaults.bool(forKey: kCompletionScreenSeen)
        accessibilityMode     = defaults.bool(forKey: kAccessibilityMode)
        graceDaysRemaining    = defaults.object(forKey: kGraceDaysRemaining) != nil ? defaults.integer(forKey: kGraceDaysRemaining) : 1
        emergencyPauseUsed    = defaults.bool(forKey: kEmergencyPauseUsed)
        emergencyPauseEnd     = defaults.object(forKey: kEmergencyPauseEnd) as? Date
        day31Shown            = defaults.bool(forKey: kDay31Shown)
        lastBypassDate        = defaults.object(forKey: kLastBypassDate) as? Date
        weeklyBypassAttempts  = defaults.integer(forKey: kWeeklyBypassAttempts)
    }

    // Slow path — JSON array decodes. Deferred to after first render via DispatchQueue.main.async.
    private func decodeStoredArrays() {
        if let data = defaults.data(forKey: kJournalEntries),
           let entries = try? JSONDecoder().decode([JournalEntry].self, from: data) {
            journalEntries = entries
        }
        if let data = defaults.data(forKey: kAppNotifications),
           let notifications = try? JSONDecoder().decode([AppNotification].self, from: data) {
            appNotifications = notifications
        }
        if let data = defaults.data(forKey: kBypassJournalEntries),
           let entries = try? JSONDecoder().decode([BypassJournalEntry].self, from: data) {
            bypassJournalEntries = entries
        }
        if let data = defaults.data(forKey: kVaultItems),
           let items = try? JSONDecoder().decode([VaultItem].self, from: data) {
            vaultItems = items
        }
        if let data = defaults.data(forKey: kBypassLog),
           let timestamps = try? JSONDecoder().decode([Date].self, from: data) {
            bypassTimestamps = timestamps
        }
        if let data = defaults.data(forKey: kBypassCopingChoices),
           let choices = try? JSONDecoder().decode([BypassCopingChoice].self, from: data) {
            bypassCopingChoices = choices
        }
        if let data = defaults.data(forKey: kBypassAuditEntries),
           let entries = try? JSONDecoder().decode([BypassAuditEntry].self, from: data) {
            bypassAuditEntries = entries
        }
    }

    func recordBypassAudit(emotion: EmotionTag) {
        lastBypassEmotion = emotion
        bypassAuditEntries.insert(
            BypassAuditEntry(date: Date(), emotion: emotion, challengeType: currentChallengeType),
            at: 0
        )
        saveToDefaults()
    }

    // Personalized typing phrase based on the last audit emotion
    var personalizedTypingPhrase: String {
        guard let emotion = lastBypassEmotion else {
            return "I don't need this. I already have enough. This happens over and over again."
        }
        return "I feel \(emotion.label.lowercased()) right now. Buying something will not fix that. This happens over and over again."
    }

    // Most common emotion when bypassing (for insights)
    var mostCommonBypassEmotion: EmotionTag? {
        guard !bypassAuditEntries.isEmpty else { return nil }
        var counts: [EmotionTag: Int] = [:]
        for entry in bypassAuditEntries { counts[entry.emotion, default: 0] += 1 }
        return counts.max(by: { $0.value < $1.value })?.key
    }

    // Estimated weekly impulse spend (bypass count × avg saved amount per bypass)
    var estimatedWeeklyImpulseCost: Double {
        guard weeklyUnlockCount > 0, savedAmount > 0 else { return 0 }
        let avgPerBypass = savedAmount / Double(max(bypassCount, 1))
        return Double(weeklyUnlockCount) * avgPerBypass
    }

    func recordBypassCopingChoice(_ choice: CopingChoice) {
        bypassCopingChoices.insert(BypassCopingChoice(date: Date(), choice: choice), at: 0)
        saveToDefaults()
    }

    func loadFromDefaults() {
        loadPrimitivesFromDefaults()
        decodeStoredArrays()
    }

    /// Full local wipe for sign-out. Clears ALL behavioral/financial data from
    /// the shared App Group container plus the Keychain passcode, so a second
    /// account signing in on the same device never inherits the first user's
    /// streak, goal, savings figures, journal, or bypass history.
    func wipeAllLocalData() {
        // Drop every key in the shared suite in one shot.
        defaults.removePersistentDomain(forName: "group.serenity.centsaura")
        defaults.synchronize()
        PasscodeKeychain.delete()

        // Reset published in-memory state to first-launch defaults.
        challengeActive = false
        challengeStartDate = nil
        currentStreak = 0
        longestStreak = 0
        totalDaysCompleted = 0
        lastCheckedDate = nil
        bypassCount = 0
        savedAmount = 0
        journalEntries = []
        userGoal = ""
        userName = ""
        weeklyUnlockCount = 0
        hardBlockedUntil = nil
        completionScreenSeen = false
        appNotifications = []
        graceDaysRemaining = 1
        emergencyPauseUsed = false
        emergencyPauseEnd = nil
        bypassJournalEntries = []
        bypassCopingChoices = []
        bypassAuditEntries = []
        vaultItems = []
        day31Shown = false
        lastBypassDate = nil
        weeklyBypassAttempts = 0
        bypassTimestamps = []
        accessibilityMode = false
        weekStartDate = Date()
    }
}

// MARK: - Challenge Type
enum ChallengeType: String, CaseIterable, Codable {
    case pushups    = "pushups"
    case situps     = "situps"
    case squats     = "squats"
    case wallSit    = "wallSit"
    case typing     = "typing"
    case unscramble = "unscramble"

    var displayName: String {
        switch self {
        case .pushups:    return "Push-Ups"
        case .situps:     return "Sit-Ups"
        case .squats:     return "Squats"
        case .wallSit:    return "Wall Sit"
        case .typing:     return "Typing Challenge"
        case .unscramble: return "Word Unscramble"
        }
    }

    var icon: String {
        switch self {
        case .pushups:    return "figure.strengthtraining.traditional"
        case .situps:     return "figure.core.training"
        case .squats:     return "figure.squat"
        case .wallSit:    return "figure.stand"
        case .typing:     return "keyboard"
        case .unscramble: return "textformat.abc"
        }
    }

    var isPhysical: Bool {
        switch self {
        case .pushups, .situps, .squats: return true
        case .wallSit, .typing, .unscramble: return false
        }
    }

    var usesMotion: Bool {
        switch self {
        case .pushups, .situps, .squats: return true
        default: return false
        }
    }

    var setupInstruction: String {
        switch self {
        case .pushups:
            return "Prop your phone sideways at floor level so the camera sees your whole body. The AI counts each full rep."
        case .situps:
            return "Prop your phone sideways so the camera sees your torso and knees. Sit all the way up to count a rep."
        case .squats:
            return "Prop your phone upright a few steps away so the camera sees your hips and knees. Stand fully tall to count each rep."
        default:
            return ""
        }
    }
}

// MARK: - ExerciseType alias for backwards compatibility
typealias ExerciseType = ChallengeType

// MARK: - Keychain storage for the Screen Time passcode
private enum PasscodeKeychain {
    private static let service = "com.centsaura.app"
    private static let account = "screenTimePasscode"

    static func save(_ value: String) {
        guard let data = value.data(using: .utf8) else { return }
        let query: [CFString: Any] = [
            kSecClass:       kSecClassGenericPassword,
            kSecAttrService: service,
            kSecAttrAccount: account
        ]
        let status = SecItemUpdate(query as CFDictionary, [kSecValueData: data] as CFDictionary)
        if status == errSecItemNotFound {
            var addQuery = query
            addQuery[kSecValueData] = data
            SecItemAdd(addQuery as CFDictionary, nil)
        }
    }

    static func load() -> String? {
        let query: [CFString: Any] = [
            kSecClass:        kSecClassGenericPassword,
            kSecAttrService:  service,
            kSecAttrAccount:  account,
            kSecReturnData:   true,
            kSecMatchLimit:   kSecMatchLimitOne
        ]
        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func delete() {
        let query: [CFString: Any] = [
            kSecClass:       kSecClassGenericPassword,
            kSecAttrService: service,
            kSecAttrAccount: account
        ]
        SecItemDelete(query as CFDictionary)
    }
}

// MARK: - App Notification Model
struct AppNotification: Identifiable, Codable {
    var id = UUID()
    let title: String
    let body: String
    let date: Date
    var isRead: Bool = false
    let category: Category

    enum Category: String, Codable {
        case punishment
        case devMessage
        case achievement
    }
}

// MARK: - Journal Entry Model
struct JournalEntry: Codable, Identifiable {
    var id = UUID()
    let date: Date
    let mood: EmotionTag        // was a free emoji String; unified onto EmotionTag
    let temptationLevel: Int
    let note: String

    init(id: UUID = UUID(), date: Date, mood: EmotionTag, temptationLevel: Int, note: String) {
        self.id = id
        self.date = date
        self.mood = mood
        self.temptationLevel = temptationLevel
        self.note = note
    }

    enum CodingKeys: String, CodingKey { case id, date, mood, temptationLevel, note }

    // Legacy-tolerant: old entries stored `mood` as a raw emoji string.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = (try? c.decode(UUID.self, forKey: .id)) ?? UUID()
        date = (try? c.decode(Date.self, forKey: .date)) ?? Date()
        let rawMood = (try? c.decode(String.self, forKey: .mood)) ?? ""
        mood = EmotionTag.legacy(rawMood) ?? .neutral
        temptationLevel = (try? c.decode(Int.self, forKey: .temptationLevel)) ?? 0
        note = (try? c.decode(String.self, forKey: .note)) ?? ""
    }
}

// MARK: - Bypass Journal Entry Model
struct BypassJournalEntry: Identifiable, Codable {
    var id = UUID()
    let date: Date
    let response: String
    let challengeType: ChallengeType
}

// MARK: - Coping Choice
enum CopingChoice: String, Codable, CaseIterable {
    case takeWalk
    case drinkWater
    case textFriend
    case breatheDeep

    var label: String {
        switch self {
        case .takeWalk:   return "Go for a walk"
        case .drinkWater: return "Drink some water"
        case .textFriend: return "Text a friend"
        case .breatheDeep: return "Do a breathing exercise"
        }
    }

    var icon: String {
        switch self {
        case .takeWalk:   return "figure.walk"
        case .drinkWater: return "drop.fill"
        case .textFriend: return "bubble.left.and.bubble.right.fill"
        case .breatheDeep: return "lungs.fill"
        }
    }

    var followUpMessage: String {
        switch self {
        case .takeWalk:   return "Get outside for 10 minutes. The urge usually passes."
        case .drinkWater: return "Drink a full glass. Give it 5 minutes."
        case .textFriend: return "Reach out. Saying it out loud often dissolves the urge."
        case .breatheDeep: return "4 counts in, hold 4, out 4. Repeat 4 times."
        }
    }
}

struct BypassCopingChoice: Identifiable, Codable {
    var id = UUID()
    let date: Date
    let choice: CopingChoice
}

// MARK: - Bypass Audit (Reward Identification)
//
// Captures the urge-state emotion at a bypass attempt, on the canonical
// EmotionTag. The old BypassNeed axis was retired in the V1 coherence pass
// (the one deliberately lossy step). Decoding tolerates legacy rows that still
// carry a BypassEmotion rawValue and an ignored `need` key.
struct BypassAuditEntry: Identifiable, Codable {
    var id = UUID()
    let date: Date
    let emotion: EmotionTag
    let challengeType: ChallengeType

    init(id: UUID = UUID(), date: Date, emotion: EmotionTag, challengeType: ChallengeType) {
        self.id = id
        self.date = date
        self.emotion = emotion
        self.challengeType = challengeType
    }

    enum CodingKeys: String, CodingKey { case id, date, emotion, challengeType }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = (try? c.decode(UUID.self, forKey: .id)) ?? UUID()
        date = (try? c.decode(Date.self, forKey: .date)) ?? Date()
        let rawEmotion = (try? c.decode(String.self, forKey: .emotion)) ?? ""
        emotion = EmotionTag.legacy(rawEmotion) ?? .neutral
        challengeType = (try? c.decode(ChallengeType.self, forKey: .challengeType)) ?? .pushups
    }
}

// MARK: - Vault Item Model
struct VaultItem: Identifiable, Codable {
    var id = UUID()
    let name: String
    let estimatedCost: Double
    let savedAt: Date
    var decision: VaultDecision? = nil
    var emotionTag: EmotionTag? = nil

    var unlockDate: Date { savedAt.addingTimeInterval(48 * 3600) }
    var isUnlocked: Bool { Date() >= unlockDate }
    var timeUntilUnlock: TimeInterval { max(unlockDate.timeIntervalSinceNow, 0) }

    enum VaultDecision: String, Codable {
        case bought
        case dismissed
    }
}

// MARK: - Emotion Tag
//
// The single canonical emotion taxonomy. It absorbs the old BypassEmotion
// (urge-state affect) and the old free-emoji journal moods, so every surface
// that captures a feeling (Vault decision, post-pushup reflection, urge audit,
// journal entry) draws from one list. Reason capture is separate and lives in
// ImpulseReason (Shared/CostReceipt.swift).
enum EmotionTag: String, Codable, CaseIterable {
    // Decision valence (original cases)
    case proud
    case neutral
    case regret
    // Affective state (folded in from BypassEmotion + journal moods)
    case bored
    case stressed
    case anxious
    case lonely
    case excited
    case sad

    var label: String {
        switch self {
        case .proud:    return "Proud"
        case .neutral:  return "Neutral"
        case .regret:   return "Regret"
        case .bored:    return "Bored"
        case .stressed: return "Stressed"
        case .anxious:  return "Anxious"
        case .lonely:   return "Lonely"
        case .excited:  return "Excited"
        case .sad:      return "Sad"
        }
    }

    var emoji: String {
        switch self {
        case .proud:    return "💪"
        case .neutral:  return "😐"
        case .regret:   return "😬"
        case .bored:    return "😑"
        case .stressed: return "😤"
        case .anxious:  return "😰"
        case .lonely:   return "😔"
        case .excited:  return "🤩"
        case .sad:      return "😢"
        }
    }

    /// 1 to 5 mood score, used by the journal insights (low affect to high).
    var score: Int {
        switch self {
        case .proud:                  return 5
        case .excited:                return 4
        case .neutral:                return 3
        case .bored, .stressed, .regret: return 2
        case .anxious, .lonely, .sad: return 1
        }
    }

    /// Maps a legacy stored value to the unified tag, so old entries decode
    /// without loss of the feature: a BypassEmotion rawValue (only "fine" needs
    /// remapping; the rest share names) or a legacy journal mood emoji. Returns
    /// nil only for values we cannot place.
    static func legacy(_ raw: String) -> EmotionTag? {
        if let direct = EmotionTag(rawValue: raw) { return direct }
        switch raw {
        case "fine":      return .neutral   // BypassEmotion.fine
        case "😌", "💪":  return .proud
        case "🥳", "🤩":  return .excited
        case "😐":        return .neutral
        case "😤":        return .stressed
        case "🤑":        return .stressed
        case "😰":        return .anxious
        case "😑":        return .bored
        case "😔":        return .lonely
        case "😢":        return .sad
        case "😬":        return .regret
        default:          return nil
        }
    }
}

// MARK: - Money Words for Unscramble
struct MoneyWords {
    static let words: [(scrambled: String, answer: String, hint: String)] = [
        ("DGBUET",    "BUDGET",    "a plan for your money"),
        ("SNGVAIS",   "SAVINGS",   "money you keep, not spend"),
        ("TSVENI",    "INVEST",    "put money to work"),
        ("XPESEEN",   "EXPENSE",   "money going out"),
        ("NMOCE",     "INCOME",    "money coming in"),
        ("TBED",      "DEBT",      "money you owe"),
        ("TSIERN",    "INTEREST",  "the cost of borrowing"),
        ("FURGAL",    "FRUGAL",    "careful with money"),
        ("YTIUQE",    "EQUITY",    "ownership value"),
        ("DDIIVDNED", "DIVIDEND",  "profit share"),
        ("TSSEA",     "ASSETS",    "things you own"),
        ("TLIIABYIL", "LIABILITY", "things you owe"),
        ("TBUDEG",    "BUDGET",    "spending plan"),
        ("GNPSDENI",  "SPENDING",  "using your money"),
        ("NIFCANE",   "FINANCE",   "money management"),
    ]

    static func random() -> (scrambled: String, answer: String, hint: String) {
        words.randomElement() ?? words[0]
    }
}
