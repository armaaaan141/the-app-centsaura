import ManagedSettings
import UserNotifications
import Foundation

class ShieldActionExtension: ShieldActionDelegate {

    private let defaults = UserDefaults(suiteName: "group.serenity.centsaura") ?? .standard

    // MARK: - App
    func handle(
        action: ShieldAction,
        for application: Application,
        completionHandler: @escaping (ShieldActionResponse) -> Void
    ) {
        handleShieldAction(action: action, completionHandler: completionHandler)
    }

    // MARK: - Web domain
    func handle(
        action: ShieldAction,
        for webDomain: WebDomain,
        completionHandler: @escaping (ShieldActionResponse) -> Void
    ) {
        handleShieldAction(action: action, completionHandler: completionHandler)
    }

    // MARK: - App category
    func handle(
        action: ShieldAction,
        for applicationCategory: ActivityCategory,
        completionHandler: @escaping (ShieldActionResponse) -> Void
    ) {
        handleShieldAction(action: action, completionHandler: completionHandler)
    }

    // MARK: - Shared logic
    private func handleShieldAction(
        action: ShieldAction,
        completionHandler: @escaping (ShieldActionResponse) -> Void
    ) {
        if action == .primaryButtonPressed {
            // Mark punishment as pending so the main app shows the challenge sheet
            // when it comes to the foreground. Only set the deadline once per cycle.
            defaults.set(true, forKey: "punishment_pending")
            if defaults.object(forKey: "punishment_deadline") == nil {
                defaults.set(Date().addingTimeInterval(3 * 60 * 60), forKey: "punishment_deadline")
            }
            defaults.synchronize()

            // Fire a notification so the user sees a banner even if they don't
            // open Centsaura right away. The category is registered by the main app.
            schedulePunishmentNotification()
        }
        // .close keeps the app blocked and returns to home screen.
        completionHandler(.close)
    }

    private func schedulePunishmentNotification() {
        let center = UNUserNotificationCenter.current()

        let content = UNMutableNotificationContent()
        content.title = "Punishment Pending"
        content.body = "You tried to access a blocked app. Open Centsaura to complete your challenge. You have 3 hours."
        content.sound = .default
        content.categoryIdentifier = "CENTSAURA_PUNISHMENT"
        content.userInfo = ["url": "centsaura://punishment"]

        // 1-second delay so the banner appears after the shield dismisses
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
        let request = UNNotificationRequest(
            identifier: "punishment-pending",
            content: content,
            trigger: trigger
        )
        center.add(request, withCompletionHandler: nil)
    }
}
