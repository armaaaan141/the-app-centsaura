import UserNotifications
import Foundation

// MARK: - Notification Scheduler
// Manages all local push notifications for streak reminders, milestones, and clean-day congrats.
// Remote broadcast messages (from server JSON) are fetched separately in ChallengeManager.

final class NotificationScheduler {
    static let shared = NotificationScheduler()
    private let center = UNUserNotificationCenter.current()

    // MARK: - Daily Repeating Morning Reminder (9 AM)
    // Called from startChallenge() and completeDayClean() to update the copy.
    func scheduleDailyReminder(currentDay: Int) {
        center.removePendingNotificationRequests(withIdentifiers: ["centsaura.daily.reminder"])
        let body: String
        switch currentDay {
        case 1...3:  body = "Day \(currentDay) — the habit starts here. Don't open blocked apps."
        case 4...6:  body = "Day \(currentDay) — okay okay. You might actually do this."
        case 7...13: body = "Day \(currentDay) — a week strong. Your wallet said thank you."
        case 14...20: body = "Day \(currentDay) — halfway there. The algorithm misses you."
        case 21...29: body = "Day \(currentDay) — almost legendary. Don't blow it now."
        default:     body = "Day \(currentDay) — your wallet called. It said thank you."
        }
        let content = UNMutableNotificationContent()
        content.title = "Centsaura"
        content.body = body
        content.sound = .default
        var components = DateComponents()
        components.hour = 9; components.minute = 0
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
        center.add(UNNotificationRequest(identifier: "centsaura.daily.reminder", content: content, trigger: trigger))
    }

    // MARK: - Milestone One-Shots (days 7, 14, 21, 30)
    // Scheduled all at once when challenge starts.
    func scheduleMilestones(startDate: Date) {
        let milestones: [(Int, String)] = [
            (7,  "One week clean. Amazon is concerned."),
            (14, "Halfway there. The algorithm misses you."),
            (21, "21 days. The habit is forming."),
            (30, "30 days. Open the app — you've earned it.")
        ]
        let calendar = Calendar.current
        for (day, body) in milestones {
            let id = "centsaura.milestone.\(day)"
            center.removePendingNotificationRequests(withIdentifiers: [id])
            guard let fireDate = calendar.date(byAdding: .day, value: day - 1, to: startDate) else { continue }
            var comps = calendar.dateComponents([.year, .month, .day], from: fireDate)
            comps.hour = 9; comps.minute = 0
            let content = UNMutableNotificationContent()
            content.title = "Centsaura — Day \(day)"
            content.body = body
            content.sound = .default
            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
            center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
        }
    }

    // MARK: - Clean-Day Congrat (9 PM same night)
    // Called from completeDayClean() after streak is incremented.
    func scheduleCleanDayCongrat(streak: Int) {
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyy-MM-dd"
        let id = "centsaura.cleanday.\(fmt.string(from: Date()))"
        let content = UNMutableNotificationContent()
        content.title = "Clean day ✓"
        content.body = "Streak at \(streak) day\(streak == 1 ? "" : "s"). Keep it going."
        content.sound = .default
        var comps = DateComponents()
        comps.hour = 21; comps.minute = 0
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
        center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }

    // MARK: - Cancel All (challenge reset or ended)
    func cancelAll() {
        center.removeAllPendingNotificationRequests()
    }
}
