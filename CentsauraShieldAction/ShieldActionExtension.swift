import ManagedSettings
import UserNotifications
import Foundation

class ShieldActionExtension: ShieldActionDelegate {

    // MARK: - App token
    override func handle(
        action: ShieldAction,
        for application: ApplicationToken,
        completionHandler: @escaping (ShieldActionResponse) -> Void
    ) {
        handleShieldAction(action: action, completionHandler: completionHandler)
    }

    // MARK: - Web domain token
    override func handle(
        action: ShieldAction,
        for webDomain: WebDomainToken,
        completionHandler: @escaping (ShieldActionResponse) -> Void
    ) {
        handleShieldAction(action: action, completionHandler: completionHandler)
    }

    // MARK: - App category token
    override func handle(
        action: ShieldAction,
        for applicationCategory: ActivityCategoryToken,
        completionHandler: @escaping (ShieldActionResponse) -> Void
    ) {
        handleShieldAction(action: action, completionHandler: completionHandler)
    }

    // MARK: - Shared logic
    private func handleShieldAction(
        action: ShieldAction,
        completionHandler: @escaping (ShieldActionResponse) -> Void
    ) {
        // On primary button tap, fire the notification from here — ShieldAction extensions
        // can post local notifications; ShieldConfiguration extensions cannot.
        // punishment_pending was already written to shared UserDefaults by
        // ShieldConfigurationExtension when the shield first appeared.
        if action == .primaryButtonPressed {
            schedulePunishmentNotification()
        }
        // .close keeps the app blocked and returns to home screen.
        // .defer would temporarily ALLOW access — never use that.
        completionHandler(.close)
    }

    private func schedulePunishmentNotification() {
        let center = UNUserNotificationCenter.current()

        let openAction = UNNotificationAction(
            identifier: "OPEN_CHALLENGE",
            title: "Open Challenge",
            options: [.foreground]
        )
        let category = UNNotificationCategory(
            identifier: "CENTSAURA_PUNISHMENT",
            actions: [openAction],
            intentIdentifiers: [],
            options: []
        )
        center.setNotificationCategories([category])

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
