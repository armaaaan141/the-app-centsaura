import ManagedSettings
import UserNotifications
import Foundation

// MARK: - ShieldActionExtension
// Lives in the CentsauraShieldAction target.
// Handles taps on the shield screen buttons.
//
// IMPORTANT: ShieldActionDelegate's handle(action:for:completionHandler:)
// methods take TOKEN types (ApplicationToken / WebDomainToken /
// ActivityCategoryToken) and MUST be declared with `override`.
// Non-override methods with `Application` / `WebDomain` parameters compile
// but are never called by the system — the shield button silently does
// nothing. That was the root cause of the bypass flow not firing.

class ShieldActionExtension: ShieldActionDelegate {

    private let defaults = UserDefaults(suiteName: "group.serenity.centsaura") ?? .standard

    // MARK: - App

    override func handle(
        action: ShieldAction,
        for application: ApplicationToken,
        completionHandler: @escaping (ShieldActionResponse) -> Void
    ) {
        handleShieldAction(action: action, source: "app", completionHandler: completionHandler)
    }

    // MARK: - App category

    override func handle(
        action: ShieldAction,
        for category: ActivityCategoryToken,
        completionHandler: @escaping (ShieldActionResponse) -> Void
    ) {
        handleShieldAction(action: action, source: "category", completionHandler: completionHandler)
    }

    // MARK: - Web domain

    override func handle(
        action: ShieldAction,
        for webDomain: WebDomainToken,
        completionHandler: @escaping (ShieldActionResponse) -> Void
    ) {
        handleShieldAction(action: action, source: "web", completionHandler: completionHandler)
    }

    // MARK: - Shared logic

    private func handleShieldAction(
        action: ShieldAction,
        source: String,
        completionHandler: @escaping (ShieldActionResponse) -> Void
    ) {
        if action == .primaryButtonPressed {
            // Mark punishment as pending so the main app shows the challenge sheet
            // when it comes to the foreground. Only set the deadline once per cycle.
            defaults.set(true, forKey: "punishment_pending")
            if defaults.object(forKey: "punishment_deadline") == nil {
                defaults.set(Date().addingTimeInterval(3 * 60 * 60), forKey: "punishment_deadline")
            }

            // Log the bypass event so the main app can reconcile + sync it.
            // Extensions run in a separate process — the shared App Group
            // container is the only channel back to the main app.
            appendShieldEvent(kind: "bypass_tap", source: source)

            // The extension process is killed right after the completion
            // handler runs — force the writes to disk before that happens.
            defaults.synchronize()

            // Fire a notification so the user sees a banner even if they don't
            // open Centsaura right away. The category is registered by the main app.
            schedulePunishmentNotification()
        }
        // .close keeps the app blocked and returns to home screen.
        completionHandler(.close)
    }

    // MARK: - Event Log (shared container)

    private func appendShieldEvent(kind: String, source: String) {
        // PRIVACY: `source` is a coarse category ("app"/"category"/"web") only.
        // We never record the identity of the blocked app/domain — that is
        // Screen Time data and must stay on-device. See ShieldConfigurationExtension.
        let event: [String: Any] = [
            "id": UUID().uuidString,
            "date": Date(),
            "kind": kind,
            "source": source
        ]
        var events = defaults.array(forKey: "pending_shield_events") as? [[String: Any]] ?? []
        events.append(event)
        // Cap so a never-opened main app can't grow this unboundedly.
        if events.count > 200 { events.removeFirst(events.count - 200) }
        defaults.set(events, forKey: "pending_shield_events")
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
