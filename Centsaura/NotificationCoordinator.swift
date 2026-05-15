import SwiftUI
import UserNotifications
import UIKit

// Intercepts notification taps and routes the "centsaura://punishment" URL
// into the app's onOpenURL handler so the challenge sheet appears.
private final class NotificationCoordinator: NSObject, UNUserNotificationCenterDelegate {
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let urlString = response.notification.request.content.userInfo["url"] as? String
            ?? "centsaura://punishment"
        if let url = URL(string: urlString) {
            UIApplication.shared.open(url)
        }
        completionHandler()
    }
}

private let notificationCoordinator = NotificationCoordinator()

@main
struct CentsauraApp: App {
    @StateObject private var challenge = ChallengeManager.shared
    @StateObject private var blocking = BlockingManager.shared
    @StateObject private var theme = ThemeManager.shared
    @Environment(\.scenePhase) private var scenePhase
    @State private var splashDone = false
    @State private var showPunishment = false
    @State private var showDeadlineExpiredAlert = false
    @State private var showDay31 = false

    private let appGroupDefaults = UserDefaults(suiteName: "group.serenity.centsaura")

    init() {
        // Set delegate early so notification taps are routed before any view renders
        UNUserNotificationCenter.current().delegate = notificationCoordinator

        // Register the punishment category so the "Open Challenge" action button on
        // the notification banner is handled correctly by our delegate above.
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
        UNUserNotificationCenter.current().setNotificationCategories([category])
    }

    var body: some Scene {
        WindowGroup {
            if splashDone {
                ContentView()
                    .environmentObject(challenge)
                    .environmentObject(blocking)
                    .environmentObject(theme)
                    .preferredColorScheme(theme.currentTheme.colorScheme)
                    .sheet(isPresented: $showPunishment) {
                        UnlockView()
                            .environmentObject(challenge)
                    }
                    .onAppear {
                        // Request notification permission so shield taps can fire banners
                        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }

                        // Re-apply block on every launch if challenge is active
                        if challenge.challengeActive {
                            blocking.applyBlock()
                        }

                        // Check if user came from shield tap
                        checkPunishmentPending()
                    }
                    .alert("Streak Reset.", isPresented: $showDeadlineExpiredAlert) {
                        Button("Got It", role: .cancel) { }
                    } message: {
                        Text("You had 3 hours to complete your punishment challenge and didn't open the app. Your streak has been reset.")
                    }
                    .onOpenURL { url in
                        if url.scheme == "centsaura", url.host == "punishment" {
                            showPunishment = true
                        }
                    }
                    .onChange(of: scenePhase) { phase in
                        // Re-check every time the app comes back to foreground —
                        // onAppear doesn't re-fire when switching back from a blocked app
                        if phase == .active {
                            checkPunishmentPending()
                            checkEmergencyPauseExpiry()
                            if challenge.challengeActive {
                                blocking.applyBlock()
                            }
                        }
                    }
                    .fullScreenCover(isPresented: Binding(
                        get: { challenge.challengeComplete && !challenge.completionScreenSeen },
                        set: { if !$0 {
                            challenge.completionScreenSeen = true
                            challenge.saveSettings()
                            // Show Day31 transition after brief delay so it doesn't stack on the completion screen
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                                if !challenge.day31Shown { showDay31 = true }
                            }
                        }}
                    )) {
                        ChallengeCompleteView()
                            .environmentObject(challenge)
                            .environmentObject(theme)
                    }
                    .fullScreenCover(isPresented: $showDay31) {
                        Day31TransitionView()
                            .environmentObject(challenge)
                            .environmentObject(blocking)
                            .environmentObject(theme)
                    }
            } else {
                SplashView(splashDone: $splashDone)
                    .preferredColorScheme(theme.currentTheme.colorScheme)
            }
        }
    }

    // MARK: - Emergency Pause Expiry Check

    private func checkEmergencyPauseExpiry() {
        guard challenge.emergencyPauseUsed,
              let end = challenge.emergencyPauseEnd,
              Date() > end else { return }
        challenge.clearEmergencyPause()
        if challenge.challengeActive {
            blocking.applyBlock()
        }
    }

    // MARK: - Punishment Pending Check

    private func checkPunishmentPending() {
        // Check if a deadline has already expired (user ignored the punishment)
        if challenge.punishmentDeadlineExpired {
            challenge.handleExpiredPunishment()
            appGroupDefaults?.set(false, forKey: "punishment_pending")
            appGroupDefaults?.synchronize()
            showDeadlineExpiredAlert = true
            return
        }

        guard appGroupDefaults?.bool(forKey: "punishment_pending") == true else { return }

        // Clear the flag BEFORE showing the sheet so a force-kill mid-punishment
        // doesn't re-trigger it on next cold launch
        appGroupDefaults?.set(false, forKey: "punishment_pending")
        appGroupDefaults?.synchronize()

        // Log to in-app inbox so the user can see their history
        challenge.addNotification(AppNotification(
            title: "Punishment Pending",
            body: "You tried to open a blocked app. Complete your challenge to clear this.",
            date: Date(),
            category: .punishment
        ))

        showPunishment = true
    }
}
