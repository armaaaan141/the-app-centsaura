import ManagedSettings
import UserNotifications
import Foundation

// MARK: - ShieldActionExtension  (CentsauraShieldAction target)
//
// Handles taps on the shield. Per 2.5.1 it may only respond .defer/.close/.none,
// it cannot launch the app or present UI. So:
//   • Primary "Tell me why"  → arm the in-app reflection gate (write intent +
//     active token to the App Group, post a Darwin nudge, schedule a deep-link
//     notification), then .close.
//   • There is no secondary button (the user can already leave by exiting the
//     blocked app). .secondaryButtonPressed is handled defensively below in
//     case a future config ever re-adds one; it cannot fire today.
//
// IMPORTANT: this extension does NOT increment the shield counter — that is
// owned solely by ShieldConfigurationExtension. Here we only READ the count to
// stamp the event log.
//
// Token methods take TOKEN types and MUST be `override` (non-override
// Application/WebDomain variants compile but are never called).

class ShieldActionExtension: ShieldActionDelegate {

    private let defaults = UserDefaults(suiteName: "group.serenity.centsaura") ?? .standard
    private let store = CostReceiptStore()
    private let darwinReflectRequested = "serenity.centsaura.challengeRequested" as CFString

    // MARK: - App

    override func handle(
        action: ShieldAction,
        for application: ApplicationToken,
        completionHandler: @escaping (ShieldActionResponse) -> Void
    ) {
        let tokenData = try? PropertyListEncoder().encode(application)
        handle(action: action, tokenKey: CostReceiptStore.tokenKey(application),
               appTokenData: tokenData, source: "app", completionHandler: completionHandler)
    }

    // MARK: - App category

    override func handle(
        action: ShieldAction,
        for category: ActivityCategoryToken,
        completionHandler: @escaping (ShieldActionResponse) -> Void
    ) {
        handle(action: action, tokenKey: CostReceiptStore.tokenKey(category),
               appTokenData: nil, source: "category", completionHandler: completionHandler)
    }

    // MARK: - Web domain

    override func handle(
        action: ShieldAction,
        for webDomain: WebDomainToken,
        completionHandler: @escaping (ShieldActionResponse) -> Void
    ) {
        handle(action: action, tokenKey: CostReceiptStore.tokenKey(webDomain),
               appTokenData: nil, source: "web", completionHandler: completionHandler)
    }

    // MARK: - Shared

    private func handle(
        action: ShieldAction,
        tokenKey: String,
        appTokenData: Data?,
        source: String,
        completionHandler: @escaping (ShieldActionResponse) -> Void
    ) {
        switch action {
        case .primaryButtonPressed:
            // Arm the reflection gate. The main app opens it on next foreground
            // (reliable path) or immediately via the Darwin nudge / notification.
            defaults.set(true, forKey: CostReceiptKeys.reflectionPending)
            if let appTokenData { defaults.set(appTokenData, forKey: CostReceiptKeys.activeToken) }
            else { defaults.removeObject(forKey: CostReceiptKeys.activeToken) }
            defaults.set(source, forKey: CostReceiptKeys.activeSource)
            postDarwinReflectRequested()
            scheduleReflectNotification()

        case .secondaryButtonPressed:
            // Defensive only; no secondary button is configured today.
            let count = store.counts(forKey: tokenKey).today
            store.appendEvent(CostEvent(
                id: UUID().uuidString,
                occurredAt: Date(),
                tokenKey: tokenKey,
                shieldShownCount: count,
                reflectionText: nil,
                outcome: CostOutcome.stayedBlocked.rawValue,
                unlockDurationGranted: 0,
                source: source
            ))

        @unknown default:
            break
        }

        defaults.synchronize()
        completionHandler(.close)
    }

    // MARK: - Darwin nudge

    private func postDarwinReflectRequested() {
        CFNotificationCenterPostNotification(
            CFNotificationCenterGetDarwinNotifyCenter(),
            CFNotificationName(darwinReflectRequested),
            nil, nil, true
        )
    }

    // MARK: - Notification (deep links into the reflection gate)

    private func scheduleReflectNotification() {
        let content = UNMutableNotificationContent()
        content.title = "Before you buy"
        content.body = "Take ten seconds. Open Centsaura and tell yourself why you need this."
        content.sound = .default
        content.categoryIdentifier = "CENTSAURA_REFLECT"
        content.interruptionLevel = .timeSensitive
        content.userInfo = ["url": "centsaura://reflect"]
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
        UNUserNotificationCenter.current().add(
            UNNotificationRequest(identifier: "reflect-resume", content: content, trigger: trigger),
            withCompletionHandler: nil
        )
    }
}
