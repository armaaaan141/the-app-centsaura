import ManagedSettings
import UserNotifications
import Foundation

// MARK: - ShieldActionExtension
// Lives in the CentsauraShieldAction target. Handles taps on the shield's
// primary / secondary buttons.
//
// HARD CONSTRAINT (App Review 2.5.1): a ShieldActionDelegate may only respond
// with .defer / .close / .none. It CANNOT launch the app, present UI, or force
// a redirect. The flow therefore works by writing intent to the shared App
// Group + posting a Darwin notification + scheduling local notifications, and
// the MAIN app picks the challenge up when the user next opens it.
//
// IMPORTANT: handle(action:for:completionHandler:) takes TOKEN types
// (ApplicationToken / WebDomainToken / ActivityCategoryToken) and MUST be
// `override`. Non-override methods with Application/WebDomain params compile but
// are never called — that silently killed the bypass flow once.

class ShieldActionExtension: ShieldActionDelegate {

    private let defaults = UserDefaults(suiteName: "group.serenity.centsaura") ?? .standard

    // Darwin notification the main app observes so it can start the push-up
    // sequence immediately if it happens to be alive in the background. The
    // reliable path is still the foreground check on next launch; this is a
    // best-effort nudge.
    private let darwinChallengeRequested = "serenity.centsaura.challengeRequested" as CFString

    // MARK: - App

    override func handle(
        action: ShieldAction,
        for application: ApplicationToken,
        completionHandler: @escaping (ShieldActionResponse) -> Void
    ) {
        // Persist the opaque token (Data) LOCALLY so the main app can associate
        // the pending challenge with what triggered it. PRIVACY: an
        // ApplicationToken is an opaque handle, not a name; it stays in the App
        // Group on-device and is NEVER written to pending_shield_events or synced.
        let tokenData = try? PropertyListEncoder().encode(application)
        handleShieldAction(action: action, source: "app", appTokenData: tokenData, completionHandler: completionHandler)
    }

    // MARK: - App category

    override func handle(
        action: ShieldAction,
        for category: ActivityCategoryToken,
        completionHandler: @escaping (ShieldActionResponse) -> Void
    ) {
        handleShieldAction(action: action, source: "category", appTokenData: nil, completionHandler: completionHandler)
    }

    // MARK: - Web domain

    override func handle(
        action: ShieldAction,
        for webDomain: WebDomainToken,
        completionHandler: @escaping (ShieldActionResponse) -> Void
    ) {
        handleShieldAction(action: action, source: "web", appTokenData: nil, completionHandler: completionHandler)
    }

    // MARK: - Shared logic

    private func handleShieldAction(
        action: ShieldAction,
        source: String,
        appTokenData: Data?,
        completionHandler: @escaping (ShieldActionResponse) -> Void
    ) {
        // On a hard block (>= 9 attempts this week) there is no challenge to
        // start — the only button is the dismiss. Keep the app blocked.
        let hardBlocked = defaults.integer(forKey: "weekly_unlock_count") >= 9
        guard !hardBlocked else {
            completionHandler(.close)
            return
        }

        switch action {
        case .primaryButtonPressed:
            startPendingChallenge(source: source, appTokenData: appTokenData, intent: "start_now")
            postDarwinChallengeRequested()
            scheduleResumeNotification()

        case .secondaryButtonPressed:
            // "Not now": the challenge is still owed and the app stays blocked.
            // We just defer the nudge and remind them later.
            startPendingChallenge(source: source, appTokenData: appTokenData, intent: "deferred")
            scheduleDeferredReminder()

        @unknown default:
            break
        }

        // The extension process is killed right after the completion handler —
        // force the writes to disk first.
        defaults.synchronize()
        // .close keeps the app blocked and returns to the home screen. We never
        // .defer/.none, which would leave the app open (a 2.5.1 bypass).
        completionHandler(.close)
    }

    // MARK: - Pending challenge (shared container)

    private func startPendingChallenge(source: String, appTokenData: Data?, intent: String) {
        // Drive the existing main-app handoff: punishment_pending + a 3-hour
        // deadline are what checkPunishmentPending() already reads to present
        // the push-up sequence (UnlockView). Set the deadline only once per
        // cycle so repeated taps don't keep extending it.
        defaults.set(true, forKey: "punishment_pending")
        let deadlineExisted = defaults.object(forKey: "punishment_deadline") != nil
        if !deadlineExisted {
            defaults.set(Date().addingTimeInterval(3 * 60 * 60), forKey: "punishment_deadline")
        }

        // Pending-challenge payload the main app reads when it starts the sequence.
        defaults.set(true, forKey: "pending_challenge")
        defaults.set(intent, forKey: "pending_challenge_intent")
        defaults.set(defaults.integer(forKey: "next_required_reps"), forKey: "pending_challenge_reps")
        if let appTokenData { defaults.set(appTokenData, forKey: "pending_challenge_app_token") }

        appendShieldEvent(kind: "bypass_tap", source: source)

        // Schedule the expiry notification at the 3-hour mark (only when we just
        // created the deadline). The main app's launch-time timestamp check is
        // the source of truth; this banner just tells the user it lapsed.
        if !deadlineExisted {
            scheduleExpiryNotification(after: 3 * 60 * 60)
        }
    }

    // MARK: - Darwin nudge

    private func postDarwinChallengeRequested() {
        CFNotificationCenterPostNotification(
            CFNotificationCenterGetDarwinNotifyCenter(),
            CFNotificationName(darwinChallengeRequested),
            nil, nil, true
        )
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
        if events.count > 200 { events.removeFirst(events.count - 200) }
        defaults.set(events, forKey: "pending_shield_events")
    }

    // MARK: - Notifications
    // The CENTSAURA_PUNISHMENT category + the "url" deep link are registered and
    // routed by the main app (NotificationCoordinator).

    private func scheduleResumeNotification() {
        let content = UNMutableNotificationContent()
        content.title = "Earn your way in"
        content.body = "Your push-up challenge is ready. Open Centsaura to start — you've got 3 hours."
        content.sound = .default
        content.categoryIdentifier = "CENTSAURA_PUNISHMENT"
        content.userInfo = ["url": "centsaura://punishment"]
        add(content, after: 1, id: "challenge-resume")
    }

    private func scheduleDeferredReminder() {
        let content = UNMutableNotificationContent()
        content.title = "Still locked"
        content.body = "That app is waiting behind a quick push-up set. Knock it out whenever you're ready."
        content.sound = .default
        content.categoryIdentifier = "CENTSAURA_PUNISHMENT"
        content.userInfo = ["url": "centsaura://punishment"]
        // Remind ~30 min later rather than immediately.
        add(content, after: 30 * 60, id: "challenge-reminder")
    }

    private func scheduleExpiryNotification(after seconds: TimeInterval) {
        let content = UNMutableNotificationContent()
        content.title = "Challenge expired"
        content.body = "You didn't complete your push-ups in time. The app stays blocked."
        content.sound = .default
        content.categoryIdentifier = "CENTSAURA_PUNISHMENT"
        content.userInfo = ["url": "centsaura://punishment"]
        add(content, after: seconds, id: "challenge-expired")
    }

    private func add(_ content: UNMutableNotificationContent, after seconds: TimeInterval, id: String) {
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1, seconds), repeats: false)
        let request = UNNotificationRequest(identifier: id, content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(request, withCompletionHandler: nil)
    }
}
