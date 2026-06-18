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

// Posted on the main thread when the shield action extension fires its Darwin
// notification. The app re-runs its punishment check so, if it happens to be
// alive, the push-up sequence appears without waiting for the next cold launch.
extension Notification.Name {
    static let centsauraChallengeRequested = Notification.Name("CentsauraChallengeRequested")
}

/// Bridges the cross-process Darwin notification posted by the shield action
/// extension into an in-app NotificationCenter post. The reliable path is still
/// the scenePhase `.active` check on next launch; this only helps when the app
/// is already running in the background.
private func registerShieldDarwinObserver() {
    let name = "serenity.centsaura.challengeRequested" as CFString
    CFNotificationCenterAddObserver(
        CFNotificationCenterGetDarwinNotifyCenter(),
        nil,
        { _, _, _, _, _ in
            DispatchQueue.main.async {
                NotificationCenter.default.post(name: .centsauraChallengeRequested, object: nil)
            }
        },
        name, nil, .deliverImmediately
    )
}

@main
struct CentsauraApp: App {
    @StateObject private var challenge = ChallengeManager.shared
    @StateObject private var blocking = BlockingManager.shared
    @StateObject private var auth = AuthManager.shared
    @StateObject private var report = WeeklyReportManager.shared
    @Environment(\.scenePhase) private var scenePhase
    @State private var splashDone = false
    @State private var showPunishment = false
    // True only when the punishment is reached from the shield gate (reflection
    // already done), so UnlockView skips its Cost Receipt + reflection phases.
    // Also the signal that this is the push-up exchange, not a forced/direct
    // punishment, so UnlockView grants entry on completion instead of "Still
    // Blocked." The reps + token below are captured by the gate before this
    // view's own bypass-attempt recording would shift the daily tier.
    @State private var punishmentStartAtChallenge = false
    @State private var pushupEntryReps: Int = 0
    @State private var pushupEntryToken: Data? = nil
    @State private var showReflection = false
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
        let openChallengeAction = UNNotificationAction(
            identifier: "OPEN_CHALLENGE",
            title: "Open Challenge",
            options: [.foreground]
        )
        let punishmentCategory = UNNotificationCategory(
            identifier: "CENTSAURA_PUNISHMENT",
            actions: [openChallengeAction],
            intentIdentifiers: [],
            options: []
        )

        // Separate category for the "Tell me why" reflect notification — distinct
        // copy from punishment, since no challenge exists at this point.
        let openReflectAction = UNNotificationAction(
            identifier: "OPEN_REFLECT",
            title: "Open Centsaura",
            options: [.foreground]
        )
        let reflectCategory = UNNotificationCategory(
            identifier: "CENTSAURA_REFLECT",
            actions: [openReflectAction],
            intentIdentifiers: [],
            options: []
        )

        UNUserNotificationCenter.current().setNotificationCategories([punishmentCategory, reflectCategory])

        // Listen for the shield action extension's cross-process nudge.
        registerShieldDarwinObserver()
    }

    var body: some Scene {
        WindowGroup {
            if splashDone {
                ContentView()
                    .environmentObject(challenge)
                    .environmentObject(blocking)
                    .environmentObject(auth)
                    .environmentObject(report)
                    .preferredColorScheme(.dark)
                    .sheet(isPresented: $showPunishment) {
                        UnlockView(
                            startAtChallenge: punishmentStartAtChallenge,
                            grantsEntryOnComplete: punishmentStartAtChallenge,
                            repsOverride: punishmentStartAtChallenge ? pushupEntryReps : nil,
                            entryTokenData: punishmentStartAtChallenge ? pushupEntryToken : nil
                        )
                            .environmentObject(challenge)
                            .environmentObject(blocking)
                            // A swipe-away after completing the reps but before
                            // tapping through would skip recordPunishment. Force
                            // the buttons (Go Back exits intentionally via dismiss).
                            .interactiveDismissDisabled()
                    }
                    .sheet(isPresented: $showReflection) {
                        ReflectionGateView(onDoPushups: { reps, token in
                            showReflection = false
                            // Reflection gate already ran; hand off to the push-up
                            // exchange and skip UnlockView's reflection phase.
                            pushupEntryReps = reps
                            pushupEntryToken = token
                            punishmentStartAtChallenge = true
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                                showPunishment = true
                            }
                        })
                        .environmentObject(challenge)
                        .environmentObject(blocking)
                        // Force one of the two logged choices — a swipe-dismiss
                        // would escape the gate AND skip the event log.
                        .interactiveDismissDisabled()
                    }
                    .onAppear {
                        // Request notification permission so shield taps can fire banners
                        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }

                        // Re-apply block on every launch if challenge is active
                        // (honors an active timed unlock).
                        if challenge.challengeActive {
                            blocking.enforceBlockState()
                        }

                        // Drain extension-written bypass + cost events and push to Supabase
                        ShieldEventSync.shared.reconcileAndSync()

                        // Build any missing weekly report snapshots (on-device).
                        report.generateIfNeeded()

                        // Check if user came from a shield tap
                        checkReflectionPending()
                        checkPunishmentPending()
                    }
                    .alert("Streak Reset.", isPresented: $showDeadlineExpiredAlert) {
                        Button("Got It", role: .cancel) { }
                    } message: {
                        Text("You had 3 hours to complete your punishment challenge and didn't open the app. Your streak has been reset.")
                    }
                    .onOpenURL { url in
                        if url.scheme == "centsaura" {
                            if url.host == "reflect" {
                                checkReflectionPending()
                            } else if url.host == "punishment" {
                                punishmentStartAtChallenge = false
                                showPunishment = true
                            }
                        }
                    }
                    .onReceive(NotificationCenter.default.publisher(for: .centsauraChallengeRequested)) { _ in
                        // Darwin nudge arrived while the app is alive — surface
                        // the gate immediately instead of waiting for foreground.
                        if scenePhase == .active { checkReflectionPending() }
                    }
                    .onChange(of: scenePhase) { _, phase in
                        // Re-check every time the app comes back to foreground —
                        // onAppear doesn't re-fire when switching back from a blocked app
                        if phase == .active {
                            ShieldEventSync.shared.reconcileAndSync()
                            report.generateIfNeeded()
                            checkReflectionPending()
                            checkPunishmentPending()
                            checkEmergencyPauseExpiry()
                            // Respect an active timed unlock; otherwise re-apply.
                            if challenge.challengeActive {
                                blocking.enforceBlockState()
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

    // MARK: - Reflection Gate Pending Check

    private func checkReflectionPending() {
        guard appGroupDefaults?.bool(forKey: CostReceiptKeys.reflectionPending) == true else { return }
        guard !showReflection else { return }
        showReflection = true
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

        // The reflection gate takes precedence — don't stack the pushup sheet
        // under it. (This flag is only set by a forced/direct punishment, e.g.
        // a usage-threshold breach from the monitor extension; the gate's own
        // push-up exchange never touches it.)
        guard appGroupDefaults?.bool(forKey: CostReceiptKeys.reflectionPending) != true, !showReflection else { return }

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

        // Forced/direct punishment (no prior reflection): run the full 4-phase flow.
        punishmentStartAtChallenge = false
        showPunishment = true
    }
}
