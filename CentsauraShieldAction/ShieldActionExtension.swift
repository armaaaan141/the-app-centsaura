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
        // ShieldAction extensions have a more permissive runtime context than
        // ShieldConfiguration extensions, so this is the right place to:
        //   1. Mark the punishment as pending in shared UserDefaults
        //   2. Set a 3-hour deadline
        //   3. Increment the weekly attempts counter
        //   4. Fire a local notification reminding the user to complete the challenge
        //
        // Doing any of this inside ShieldConfigurationExtension would risk that
        // extension being killed by the system, which causes iOS to fall back
        // to the default Apple shield UI.

        let defaults = UserDefaults(suiteName: "group.serenity.centsaura") ?? .standard

        if action == .primaryButtonPressed {
            // Record the bypass attempt
            if defaults.bool(forKey: "punishment_pending") == false {
                defaults.set(true, forKey: "punishment_pending")
                defaults.set(Date().addingTimeInterval(3 * 60 * 60), forKey: "punishment_deadline")
            }
            // Increment weekly counter (reset elsewhere by the main app on Mondays)
            let weekly = defaults.integer(forKey: "weekly_unlock_count")
            defaults.set(weekly + 1, forKey: "weekly_unlock_count")
            defaults.synchronize()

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
