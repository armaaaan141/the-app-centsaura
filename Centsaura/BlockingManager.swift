import Foundation
import FamilyControls
import ManagedSettings
import DeviceActivity
import Combine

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

        store.application.denyAppRemoval = true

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
        store.application.denyAppRemoval = false
        store.shield.applications = nil
        store.shield.applicationCategories = nil
        store.shield.webDomains = nil
        store.webContent.blockedByFilter = nil
        isBlocking = false
        defaults.set(false, forKey: kIsBlocking)
        defaults.set(false, forKey: kBlockDefaultWebsites)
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
