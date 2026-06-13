import Foundation
import FamilyControls
import ManagedSettings
import DeviceActivity
import Combine
import UserNotifications

// Activity name used to keep the block alive via DeviceActivityMonitor.
// The monitor extension calls applyStoredBlock() in intervalDidStart,
// which re-applies ManagedSettingsStore shields even after the main app is killed.
private let kActivityName = DeviceActivityName("centsaura.daily.block")

// MARK: - BlockingManager
// Handles Family Controls authorization and applying/removing app blocks
// Add this to the main Centsaura target only

class BlockingManager: ObservableObject {

    static let shared = BlockingManager()

    private let store = ManagedSettingsStore()
    private let center = AuthorizationCenter.shared
    private let activityCenter = DeviceActivityCenter()

    @Published var isAuthorized: Bool = false
    @Published var activitySelection: FamilyActivitySelection = FamilyActivitySelection()
    @Published var isBlocking: Bool = false
    @Published var browserBlocking: [String: Bool] = [:]
    @Published var blockDefaultWebsites: Bool = false

    private let defaults = UserDefaults(suiteName: "group.serenity.centsaura") ?? .standard
    private let kIsBlocking            = "is_blocking"
    private let kActivitySelection     = "activity_selection"
    private let kBrowserBlocking       = "browser_blocking"
    private let kBlockDefaultWebsites  = "block_default_websites"

    static let defaultShoppingDomains = [
        "amazon.com", "amazon.co.uk", "amazon.ca", "amazon.com.au",
        "temu.com",
        "shein.com", "us.shein.com",
        "ebay.com", "ebay.co.uk",
        "aliexpress.com",
        "walmart.com",
        "target.com",
        "etsy.com",
        "wish.com",
        "fashionnova.com",
        "zaful.com",
        "romwe.com",
        "asos.com",
        "boohoo.com",
        "prettylittlething.com",
        "shop.app"
    ]

    init() {
        isBlocking = defaults.bool(forKey: kIsBlocking)
        blockDefaultWebsites = defaults.bool(forKey: kBlockDefaultWebsites)
        loadSelection()
        loadBrowserBlocking()
        checkAuthorizationStatus()

        // Re-apply block if it was active before app was killed
        if isBlocking && isAuthorized {
            applyBlock()
        }
    }

    // MARK: - Authorization

    func checkAuthorizationStatus() {
        if #available(iOS 16.0, *) {
            isAuthorized = center.authorizationStatus == .approved
        }
    }

    func requestAuthorization() async {
        do {
            try await center.requestAuthorization(for: .individual)
            await MainActor.run { self.isAuthorized = true }
        } catch {
            await MainActor.run {
                self.isAuthorized = false
                print("Family Controls auth failed: \(error.localizedDescription)")
                print("Full error: \(error)")
            }
        }
    }

    // MARK: - Browser Blocking

    func setBrowserBlocking(chrome: Bool, firefox: Bool, edge: Bool, opera: Bool, brave: Bool, duckduckgo: Bool) {
        browserBlocking = [
            "chrome": chrome,
            "firefox": firefox,
            "edge": edge,
            "opera": opera,
            "brave": brave,
            "duckduckgo": duckduckgo
        ]
        if let data = try? JSONEncoder().encode(browserBlocking) {
            defaults.set(data, forKey: kBrowserBlocking)
        }
    }

    private func loadBrowserBlocking() {
        if let data = defaults.data(forKey: kBrowserBlocking),
           let saved = try? JSONDecoder().decode([String: Bool].self, from: data) {
            browserBlocking = saved
        }
    }

    // MARK: - Blocking

    /// Apply the block — called when challenge starts and on every app launch
    func applyBlock() {
        guard isAuthorized else { return }

        store.shield.applications = activitySelection.applicationTokens.isEmpty
            ? nil : activitySelection.applicationTokens

        store.shield.applicationCategories = activitySelection.categoryTokens.isEmpty
            ? nil : .specific(activitySelection.categoryTokens)

        store.shield.webDomains = activitySelection.webDomainTokens.isEmpty
            ? nil : activitySelection.webDomainTokens

        // Optionally block default shopping domains silently in Safari
        if blockDefaultWebsites {
            let blockedDomains = Set(BlockingManager.defaultShoppingDomains.map { WebDomain(domain: $0) })
            store.webContent.blockedByFilter = .specific(blockedDomains)
        } else {
            store.webContent.blockedByFilter = nil
        }

        isBlocking = true
        defaults.set(true, forKey: kIsBlocking)
    }

    /// Remove all blocks — called when challenge ends or resets
    func removeBlock() {

        store.shield.applications = nil
        store.shield.applicationCategories = nil
        store.shield.webDomains = nil
        store.webContent.blockedByFilter = nil
        isBlocking = false
        defaults.set(false, forKey: kIsBlocking)
        defaults.set(false, forKey: kBlockDefaultWebsites)
    }

    // MARK: - Timed Unlock (Cost Receipt "Proceed for N min")

    /// True while a granted unlock window is still open.
    var hasActiveUnlock: Bool {
        guard let until = defaults.object(forKey: CostReceiptKeys.unlockUntil) as? Date else { return false }
        return Date() < until
    }

    /// Grant a timed unlock for a single app (or, if the token can't be decoded,
    /// lift the app shield entirely for the window). Re-blocking happens on the
    /// next foreground via `enforceBlockState()` plus a scheduled reminder —
    /// only the main app can call ManagedSettingsStore, so an unlock can overstay
    /// if the user never reopens Centsaura. That is a known V1 limitation.
    func grantTimedUnlock(tokenData: Data?, minutes: Int) {
        guard isAuthorized else { return }
        let until = Date().addingTimeInterval(TimeInterval(minutes * 60))
        defaults.set(until, forKey: CostReceiptKeys.unlockUntil)
        if let tokenData { defaults.set(tokenData, forKey: CostReceiptKeys.unlockToken) }
        else { defaults.removeObject(forKey: CostReceiptKeys.unlockToken) }
        applyShield(excludingUnlocked: true)

        // Nudge the user back when the window closes (the app re-blocks on the
        // foreground this notification produces).
        let content = UNMutableNotificationContent()
        content.title = "Time's up"
        content.body = "Your unlock window closed. Open Centsaura — the block is back on."
        content.sound = .default
        content.categoryIdentifier = "CENTSAURA_PUNISHMENT"
        content.userInfo = ["url": "centsaura://reflect"]
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: TimeInterval(max(60, minutes * 60)), repeats: false)
        UNUserNotificationCenter.current().add(
            UNNotificationRequest(identifier: "unlock-expired", content: content, trigger: trigger),
            withCompletionHandler: nil
        )
    }

    /// Call on every foreground. Clears an expired unlock and re-applies the full
    /// block; while an unlock is active, applies the block MINUS the unlocked app
    /// so re-applying on foreground doesn't slam the door the user just earned.
    func enforceBlockState() {
        guard isAuthorized else { return }
        if defaults.object(forKey: CostReceiptKeys.unlockUntil) != nil {
            if hasActiveUnlock {
                applyShield(excludingUnlocked: true)
                return
            }
            // Expired — clean up and fully re-block.
            defaults.removeObject(forKey: CostReceiptKeys.unlockUntil)
            defaults.removeObject(forKey: CostReceiptKeys.unlockToken)
            UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["unlock-expired"])
        }
        if isBlocking { applyBlock() }
    }

    /// Apply the app shield, optionally subtracting the currently-unlocked token.
    private func applyShield(excludingUnlocked: Bool) {
        var apps = activitySelection.applicationTokens
        if excludingUnlocked,
           let data = defaults.data(forKey: CostReceiptKeys.unlockToken),
           let token = try? PropertyListDecoder().decode(ApplicationToken.self, from: data) {
            apps.remove(token)
        }
        store.shield.applications = apps.isEmpty ? nil : apps
        store.shield.applicationCategories = activitySelection.categoryTokens.isEmpty
            ? nil : .specific(activitySelection.categoryTokens)
        store.shield.webDomains = activitySelection.webDomainTokens.isEmpty
            ? nil : activitySelection.webDomainTokens
        // Mirror applyBlock()'s default-shopping-domains filter so it isn't
        // dropped during an unlock window.
        if blockDefaultWebsites {
            let blockedDomains = Set(BlockingManager.defaultShoppingDomains.map { WebDomain(domain: $0) })
            store.webContent.blockedByFilter = .specific(blockedDomains)
        } else {
            store.webContent.blockedByFilter = nil
        }
        isBlocking = true
        defaults.set(true, forKey: kIsBlocking)
    }

    /// Single call to kick off the challenge — call this at the end of onboarding
    func startChallenge(with newSelection: FamilyActivitySelection, blockWebsites: Bool) {
        blockDefaultWebsites = blockWebsites
        defaults.set(blockWebsites, forKey: kBlockDefaultWebsites)
        activitySelection = newSelection
        saveSelection()
        applyBlock()
    }

    // MARK: - Save / Load Selection

    func saveSelection() {
        if let data = try? JSONEncoder().encode(activitySelection) {
            defaults.set(data, forKey: kActivitySelection)
        }
        if isBlocking { applyBlock() }
    }

    private func loadSelection() {
        if let data = defaults.data(forKey: kActivitySelection),
           let selection = try? JSONDecoder().decode(FamilyActivitySelection.self, from: data) {
            activitySelection = selection
        }
    }
}
