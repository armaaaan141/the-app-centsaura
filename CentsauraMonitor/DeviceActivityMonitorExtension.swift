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
        defaults?.synchronize()
        schedulePunishmentNotification()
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
