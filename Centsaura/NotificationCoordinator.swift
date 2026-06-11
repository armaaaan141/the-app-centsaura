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
    @StateObject private var auth = AuthManager.shared
    @Environment(\.scenePhase) private var scenePhase
    @State private var splashDone = false
    @State private var showPunishment = false
    @State private var showDeadlineExpiredAlert = false
    @State private var showDay31 = false

    private let appGroupDefaults = UserDefaults(suiteName: "group.serenity.centsaura")

    init() {
        // The cinematic intro plays once — skip straight to the app afterwards
        _splashDone = State(initialValue:
            UserDefaults(suiteName: "group.serenity.centsaura")?.bool(forKey: "has_seen_intro") ?? false
        )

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
                    .environmentObject(auth)
                    .preferredColorScheme(.dark)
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

                        // Drain extension-written bypass events from the shared
                        // container and push them to Supabase
                        ShieldEventSync.shared.reconcileAndSync()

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
                    .onChange(of: scenePhase) { _, phase in
                        // Re-check every time the app comes back to foreground —
                        // onAppear doesn't re-fire when switching back from a blocked app
                        if phase == .active {
                            ShieldEventSync.shared.reconcileAndSync()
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
                    }
                    .fullScreenCover(isPresented: $showDay31) {
                        Day31TransitionView()
                            .environmentObject(challenge)
                            .environmentObject(blocking)
                    }
            } else {
                SplashView(splashDone: $splashDone)
                    .preferredColorScheme(.dark)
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
        // Deadline expired without completing — reset streak; handleExpiredPunishment clears the flag.
        if challenge.punishmentDeadlineExpired {
            challenge.handleExpiredPunishment()
            showDeadlineExpiredAlert = true
            return
        }

        guard appGroupDefaults?.bool(forKey: "punishment_pending") == true else { return }

        // Don't re-show or re-log if the sheet is already on screen.
        guard !showPunishment else { return }

        // Log once per punishment cycle — clearPunishmentNotifications() wipes this on completion.
        if !challenge.appNotifications.contains(where: { $0.category == .punishment }) {
            challenge.addNotification(AppNotification(
                title: "Punishment Pending",
                body: "You tried to open a blocked app. Complete your challenge to clear this.",
                date: Date(),
                category: .punishment
            ))
        }

        showPunishment = true
    }
}
