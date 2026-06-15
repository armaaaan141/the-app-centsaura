import DeviceActivity
import ManagedSettings
import FamilyControls
import UserNotifications
import Foundation

class DeviceActivityMonitorExtension: DeviceActivityMonitor {

    private let store = ManagedSettingsStore()
    private let defaults = UserDefaults(suiteName: "group.serenity.centsaura")
    private let kPunishmentPending = "punishment_pending"
    private let kPunishmentDeadline = "punishment_deadline"

    nonisolated override func intervalDidStart(for activity: DeviceActivityName) {
        super.intervalDidStart(for: activity)
        applyStoredBlock()
    }

    nonisolated override func intervalDidEnd(for activity: DeviceActivityName) {
        super.intervalDidEnd(for: activity)
    }

    nonisolated override func eventDidReachThreshold(_ event: DeviceActivityEvent.Name, activity: DeviceActivityName) {
        super.eventDidReachThreshold(event, activity: activity)
        defaults?.set(true, forKey: kPunishmentPending)
        if defaults?.object(forKey: kPunishmentDeadline) == nil {
            defaults?.set(Date().addingTimeInterval(3 * 60 * 60), forKey: kPunishmentDeadline)
        }
        // PRIVACY: do NOT pass `event.rawValue` as the source. It is a custom
        // DeviceActivity event name, not one of the coarse buckets the contract
        // allows (app/category/web), and a threshold callback cannot reliably
        // classify which. ShieldEvent.source is optional, so we omit it here.
        appendShieldEvent(kind: "usage_threshold")
        defaults?.synchronize()
        schedulePunishmentNotification()
    }

    // Same event channel the shield action extension uses. The main app
    // reconciles "pending_shield_events" from the shared container on foreground.
    // `source`, when present, must be a coarse bucket only: "app"/"category"/"web".
    private nonisolated func appendShieldEvent(kind: String, source: String? = nil) {
        guard let defaults else { return }
        var event: [String: Any] = [
            "id": UUID().uuidString,
            "date": Date(),
            "kind": kind
        ]
        if let source { event["source"] = source }
        var events = defaults.array(forKey: "pending_shield_events") as? [[String: Any]] ?? []
        events.append(event)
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
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
        let request = UNNotificationRequest(identifier: "punishment-pending", content: content, trigger: trigger)
        center.add(request, withCompletionHandler: nil)
    }

    private func applyStoredBlock() {
        guard let data = defaults?.data(forKey: "activity_selection"),
              let selection = try? JSONDecoder().decode(FamilyActivitySelection.self, from: data) else { return }
        store.shield.applications = selection.applicationTokens.isEmpty ? nil : selection.applicationTokens
        store.shield.applicationCategories = selection.categoryTokens.isEmpty ? nil : .specific(selection.categoryTokens)
        store.shield.webDomains = selection.webDomainTokens.isEmpty ? nil : selection.webDomainTokens
    }
}
