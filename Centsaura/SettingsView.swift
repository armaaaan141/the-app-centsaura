import SwiftUI
import UserNotifications

struct SettingsView: View {
    @EnvironmentObject var challenge: ChallengeManager
    @EnvironmentObject var blocking: BlockingManager
    @EnvironmentObject var auth: AuthManager

    @State private var showResetConfirm = false
    @State private var showUnlockView = false
    @State private var savedFeedback = false
    @State private var passcodeCopied = false
    @State private var pauseConfirmText = ""
    @State private var showPauseAlert = false
    @State private var showSignOutConfirm = false
    @State private var showDeleteAccountConfirm = false
    @State private var accountActionError: String?

    @State private var notificationsDenied = false

    @State private var expandBlocking = true
    @State private var expandChallenge = true
    @State private var expandData = false
    @State private var expandAbout = false
    @State private var expandAccount = false
    @State private var expandDev = false

    private let pausePhrase = "I understand this pauses my challenge"
    private var pauseUnlocked: Bool { pauseConfirmText.lowercased() == pausePhrase.lowercased() }

    private var formattedPauseTimeRemaining: String {
        let s = Int(challenge.emergencyPauseTimeRemaining)
        let h = s / 3600; let m = (s % 3600) / 60
        return "Blocking suspended - \(h)h \(m)m remaining"
    }

    var body: some View {
        ZStack {
            Color.centsauraBackground.ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 20) {

                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("SETTINGS")
                                .font(.system(size: 10, weight: .semibold, design: .rounded))
                                .foregroundColor(.centsauraTextSecondary)
                                .kerning(2.5)
                            Text("Your setup")
                                .font(.system(size: 26, weight: .black, design: .rounded))
                                .foregroundColor(.centsauraTextPrimary)
                        }
                        Spacer()
                        Image("CentsauraLogo")
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: 44, height: 44)
                    }

                    HStack(spacing: 16) {
                        ZStack {
                            Circle()
                                .fill(LinearGradient(colors: [.centsauraCoral, .centsauraCoralDeep], startPoint: .topLeading, endPoint: .bottomTrailing))
                                .frame(width: 56, height: 56)
                                .coralGlow()
                            Text("\(challenge.auraLevel)")
                                .font(.system(size: 22, weight: .black, design: .rounded))
                                .foregroundColor(Color.centsauraTextInverted)
                        }
                        VStack(alignment: .leading, spacing: 4) {
                            Text(challenge.auraTitle)
                                .font(.system(size: 17, weight: .bold, design: .rounded))
                                .foregroundColor(.centsauraTextPrimary)
                            Text("Level \(challenge.auraLevel)  ·  \(challenge.auraXP) XP total")
                                .font(.system(size: 13, design: .rounded))
                                .foregroundColor(.centsauraTextSecondary)
                        }
                        Spacer()
                    }
                    .centsauraCard()

                    SettingsSection(icon: "shield.fill", title: "Blocking & Protection", isExpanded: $expandBlocking) {
                        if notificationsDenied { notificationWarningContent }
                        passkeyContent
                        if challenge.challengeActive { appRemovalContent }
                    }

                    SettingsSection(icon: "figure.strengthtraining.traditional", title: "Challenge", isExpanded: $expandChallenge) {
                        punishmentContent
                        accessibilityContent
                        if challenge.challengeActive { emergencyPauseContent }
                        testPunishmentRow
                        saveSettingsRow
                    }

                    SettingsSection(icon: "chart.bar.fill", title: "Your Data", isExpanded: $expandData) {
                        statsTable
                        progressCard
                    }

                    SettingsSection(icon: "info.circle.fill", title: "About", isExpanded: $expandAbout) {
                        goalCard
                        versionRow
                    }

                    SettingsSection(icon: "person.circle.fill", title: "Account", isExpanded: $expandAccount) {
                        accountContent
                        resetRow
                    }

                    #if DEBUG
                    SettingsSection(icon: "exclamationmark.triangle.fill", title: "Developer", isExpanded: $expandDev) {
                        devTestingContent
                    }
                    #endif

                    Spacer(minLength: 120)
                }
                .padding(.horizontal, 20)
                .padding(.top, 20)
            }
        }
        .alert("Reset Challenge?", isPresented: $showResetConfirm) {
            Button("Reset", role: .destructive) {
                blocking.removeBlock()
                challenge.resetChallenge()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This will erase all your progress and streak. All blocked apps will be unblocked. Are you sure?")
        }
        .sheet(isPresented: $showUnlockView) {
            UnlockView().environmentObject(challenge)
        }
        .alert("Sign Out?", isPresented: $showSignOutConfirm) {
            Button("Sign Out", role: .destructive) {
                Task {
                    blocking.removeBlock()
                    challenge.wipeAllLocalData()
                    try? await auth.signOut()
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("You'll be signed out and your challenge data on this device will be cleared. Apps will be unblocked.")
        }
        .alert("Delete Account?", isPresented: $showDeleteAccountConfirm) {
            Button("Delete Account", role: .destructive) {
                Task {
                    do {
                        try await auth.deleteAccount()
                        blocking.removeBlock()
                        challenge.wipeAllLocalData()
                    } catch {
                        accountActionError = auth.friendlyError(error)
                    }
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This permanently deletes your account and all associated data from our servers. This cannot be undone.")
        }
        .alert("Something went wrong", isPresented: Binding(
            get: { accountActionError != nil },
            set: { if !$0 { accountActionError = nil } }
        )) {
            Button("OK", role: .cancel) { accountActionError = nil }
        } message: {
            Text(accountActionError ?? "")
        }
        .alert("Activate Emergency Pause?", isPresented: $showPauseAlert) {
            Button("Activate", role: .destructive) {
                challenge.activateEmergencyPause()
                pauseConfirmText = ""
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This will suspend app blocking for 24 hours. You only get one per challenge. This cannot be undone.")
        }
        .onAppear {
            UNUserNotificationCenter.current().getNotificationSettings { settings in
                DispatchQueue.main.async {
                    notificationsDenied = settings.authorizationStatus == .denied
                }
            }
        }
    }

    // MARK: - Blocking & Protection

    private var passkeyContent: some View {
        Group {
            if challenge.challengeComplete, let passcode = challenge.revealedPasscode {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 10) {
                        Image(systemName: "lock.open.fill").foregroundColor(.centsauraCoral)
                        Text("Challenge complete. Here's your passcode.")
                            .font(.system(size: 14, weight: .semibold, design: .rounded))
                            .foregroundColor(.centsauraTextPrimary)
                    }
                    HStack(alignment: .top, spacing: 12) {
                        VStack(alignment: .leading, spacing: 4) {
                            ForEach(Array(stride(from: 0, to: 32, by: 8)), id: \.self) { i in
                                let end = min(i + 8, passcode.count)
                                let s = passcode.index(passcode.startIndex, offsetBy: i)
                                let e = passcode.index(passcode.startIndex, offsetBy: end)
                                Text(String(passcode[s..<e]))
                                    .font(.system(size: 17, weight: .black, design: .monospaced))
                                    .foregroundColor(.centsauraCoral)
                                    .tracking(2)
                            }
                        }
                        Spacer()
                        Button {
                            UIPasteboard.general.string = passcode
                            withAnimation { passcodeCopied = true }
                            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { withAnimation { passcodeCopied = false } }
                        } label: {
                            Image(systemName: passcodeCopied ? "checkmark.circle.fill" : "doc.on.doc.fill")
                                .font(.system(size: 20))
                                .foregroundColor(passcodeCopied ? .green : .centsauraCoral)
                        }
                    }
                    Text("Go to Settings -> Screen Time -> Change Screen Time Passcode to remove it.")
                        .font(.system(size: 12, design: .rounded))
                        .foregroundColor(.centsauraTextSecondary)
                }
                .centsauraCard()
            } else {
                HStack(spacing: 14) {
                    ZStack {
                        Circle().fill(Color.centsauraCoral.opacity(0.12)).frame(width: 44, height: 44)
                        Image(systemName: "lock.fill").font(.system(size: 20, weight: .semibold)).foregroundColor(.centsauraCoral)
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Passcode locked")
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                            .foregroundColor(.centsauraTextPrimary)
                        Text("Revealed when you hit Day 30  ·  \(challenge.daysRemaining) days left")
                            .font(.system(size: 12, design: .rounded))
                            .foregroundColor(.centsauraTextSecondary)
                    }
                }
                .centsauraCard()
            }
        }
    }

    @ViewBuilder
    private var appRemovalContent: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle().fill(Color.centsauraCoral.opacity(0.12)).frame(width: 44, height: 44)
                Image(systemName: "lock.fill").font(.system(size: 20, weight: .semibold)).foregroundColor(.centsauraCoral)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text("App removal is locked during your challenge")
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundColor(.centsauraTextPrimary)
                Text("You cannot delete apps while the challenge is active.")
                    .font(.system(size: 12, design: .rounded))
                    .foregroundColor(.centsauraTextSecondary)
            }
        }
        .centsauraCard()

        VStack(alignment: .leading, spacing: 12) {
            Text("To manually unlock app removal:")
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .foregroundColor(.centsauraTextSecondary)

            VStack(spacing: 0) {
                unlockStepRow(step: "1", text: "Open Settings")
                Divider().background(Color.centsauraDivider)
                unlockStepRow(step: "2", text: "Tap Screen Time")
                Divider().background(Color.centsauraDivider)
                unlockStepRow(step: "3", text: "Tap Content & Privacy Restrictions")
                Divider().background(Color.centsauraDivider)
                unlockStepRow(step: "4", text: "Tap iTunes & App Store Purchases")
                Divider().background(Color.centsauraDivider)
                unlockStepRow(step: "5", text: "Tap Deleting Apps -> set to Allow")
            }
            .background(Color.centsauraCardBg)
            .cornerRadius(14)
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.centsauraDivider, lineWidth: 1))

            Button {
                if let url = URL(string: "App-prefs:SCREEN_TIME") { UIApplication.shared.open(url) }
            } label: {
                Text("Open Screen Time Settings")
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity).frame(height: 46)
                    .background(Color.centsauraCoral)
                    .cornerRadius(12)
            }
        }
        .padding(16)
        .background(Color.centsauraCardBg)
        .cornerRadius(16)
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.centsauraDivider, lineWidth: 1))
    }

    // Notifications power the "Tell me why" return-to-app nudge. iOS only asks
    // once per install, so once denied the system dialog won't reappear; this
    // is the only way back into turning it on without deleting and reinstalling.
    private var notificationWarningContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 14) {
                ZStack {
                    Circle().fill(Color.orange.opacity(0.12)).frame(width: 44, height: 44)
                    Image(systemName: "bell.slash.fill").font(.system(size: 20, weight: .semibold)).foregroundColor(.orange)
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text("Notifications are off")
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundColor(.centsauraTextPrimary)
                    Text("\"Tell me why\" can't bring you back into the app without them.")
                        .font(.system(size: 12, design: .rounded))
                        .foregroundColor(.centsauraTextSecondary)
                }
            }
            Button {
                if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
            } label: {
                Text("Open Notification Settings")
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity).frame(height: 46)
                    .background(Color.centsauraCoral)
                    .cornerRadius(12)
            }
        }
        .padding(16)
        .background(Color.centsauraCardBg)
        .cornerRadius(16)
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.orange.opacity(0.3), lineWidth: 1))
    }

    // MARK: - Challenge

    private var punishmentContent: some View {
        VStack(spacing: 14) {
            HStack(spacing: 14) {
                ZStack {
                    Circle().fill(Color.centsauraCoral.opacity(0.12)).frame(width: 44, height: 44)
                    Image(systemName: "shuffle").font(.system(size: 20, weight: .semibold)).foregroundColor(.centsauraCoral)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text("Random Challenge")
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundColor(.centsauraTextPrimary)
                    Text("Pushups, situps, squats, wall sit, typing, or unscramble assigned randomly each attempt.")
                        .font(.system(size: 12, design: .rounded))
                        .foregroundColor(.centsauraTextSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .centsauraCard()

            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Base Rep Count")
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundColor(.centsauraTextPrimary)
                    Text("reps for physical challenges (attempts 1-2)")
                        .font(.system(size: 12, design: .rounded))
                        .foregroundColor(.centsauraTextSecondary)
                }
                Spacer()
                HStack(spacing: 16) {
                    Button {
                        if challenge.baseRepCount > 5 { challenge.baseRepCount -= 1 }
                    } label: {
                        Image(systemName: "minus.circle.fill").font(.system(size: 28)).foregroundColor(.centsauraCoral)
                    }
                    Text("\(challenge.baseRepCount)")
                        .font(.system(size: 22, weight: .black, design: .rounded))
                        .foregroundColor(.centsauraTextPrimary)
                        .frame(width: 36)
                    Button {
                        if challenge.baseRepCount < 50 { challenge.baseRepCount += 1 }
                    } label: {
                        Image(systemName: "plus.circle.fill").font(.system(size: 28)).foregroundColor(.centsauraCoral)
                    }
                }
            }
            .centsauraCard()

            VStack(spacing: 0) {
                escalationRow(label: "Attempts 1-2 / week", reps: challenge.baseRepCount,      active: challenge.weeklyUnlockCount <= 1)
                Divider().background(Color.centsauraDivider)
                escalationRow(label: "Attempts 3-4 / week", reps: challenge.baseRepCount + 5,  active: challenge.weeklyUnlockCount >= 2 && challenge.weeklyUnlockCount <= 3)
                Divider().background(Color.centsauraDivider)
                escalationRow(label: "Attempts 5-6 / week", reps: challenge.baseRepCount + 10, active: challenge.weeklyUnlockCount >= 4 && challenge.weeklyUnlockCount <= 5)
                Divider().background(Color.centsauraDivider)
                escalationRow(label: "Attempts 7-9 / week", reps: challenge.baseRepCount + 15, active: challenge.weeklyUnlockCount >= 6 && challenge.weeklyUnlockCount <= 8)
                Divider().background(Color.centsauraDivider)
                escalationRow(label: "10+ / week", reps: 0, active: challenge.weeklyUnlockCount >= 9, isBlock: true)
            }
            .background(Color.centsauraCardBg)
            .cornerRadius(14)
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.centsauraDivider, lineWidth: 1))
        }
    }

    private var accessibilityContent: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("Accessibility Mode")
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundColor(.centsauraTextPrimary)
                Text("Physical challenges replaced with typing & word unscramble only")
                    .font(.system(size: 12, design: .rounded))
                    .foregroundColor(.centsauraTextSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            Toggle("", isOn: $challenge.accessibilityMode)
                .tint(.centsauraCoral)
                .onChange(of: challenge.accessibilityMode) { _, _ in
                    challenge.pickRandomChallenge()
                    challenge.saveSettings()
                }
        }
        .centsauraCard()
    }

    @ViewBuilder
    private var emergencyPauseContent: some View {
        if challenge.emergencyPauseActive {
            HStack(spacing: 14) {
                ZStack {
                    Circle().fill(Color.orange.opacity(0.15)).frame(width: 44, height: 44)
                    Image(systemName: "pause.circle.fill").font(.system(size: 20)).foregroundColor(.orange)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text("Emergency Pause Active")
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundColor(.centsauraTextPrimary)
                    Text(formattedPauseTimeRemaining)
                        .font(.system(size: 13, design: .rounded))
                        .foregroundColor(.orange)
                }
                Spacer()
            }
            .centsauraCard()
        } else if challenge.emergencyPauseUsed {
            HStack(spacing: 14) {
                ZStack {
                    Circle().fill(Color.centsauraDivider.opacity(0.5)).frame(width: 44, height: 44)
                    Image(systemName: "checkmark.circle").font(.system(size: 20)).foregroundColor(.centsauraTextSecondary)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text("Emergency Pause Used")
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundColor(.centsauraTextSecondary)
                    Text("Your one pause for this challenge has been used.")
                        .font(.system(size: 12, design: .rounded))
                        .foregroundColor(.centsauraTextSecondary.opacity(0.6))
                }
            }
            .centsauraCard()
        } else {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 12) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 16))
                        .foregroundColor(.orange)
                    Text("One-time 24-hour suspension of all app blocking. Use only if truly necessary - you only get one per challenge.")
                        .font(.system(size: 13, design: .rounded))
                        .foregroundColor(.centsauraTextSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                VStack(alignment: .leading, spacing: 6) {
                    Text("Type to confirm:")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundColor(.centsauraTextSecondary)
                    TextField("\"I understand this pauses my challenge\"", text: $pauseConfirmText)
                        .font(.system(size: 13, design: .rounded))
                        .foregroundColor(.centsauraTextPrimary)
                        .padding(12)
                        .background(Color.centsauraBackground)
                        .cornerRadius(10)
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.centsauraDivider, lineWidth: 1))
                }
                Button { showPauseAlert = true } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "pause.circle.fill").font(.system(size: 16))
                        Text("Activate Emergency Pause")
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                    }
                    .foregroundColor(Color.centsauraTextInverted)
                    .frame(maxWidth: .infinity).frame(height: 46)
                    .background(pauseUnlocked ? Color.orange : Color.centsauraDivider)
                    .cornerRadius(12)
                }
                .disabled(!pauseUnlocked)
            }
            .padding(16)
            .background(Color.centsauraCardBg)
            .cornerRadius(14)
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.centsauraDivider, lineWidth: 1))
        }
    }

    private var testPunishmentRow: some View {
        Button { showUnlockView = true } label: {
            HStack {
                Image(systemName: "figure.strengthtraining.traditional")
                Text("Test Punishment Screen")
            }
            .ghostButtonStyle()
        }
    }

    private var saveSettingsRow: some View {
        Button {
            challenge.saveSettings()
            withAnimation { savedFeedback = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { withAnimation { savedFeedback = false } }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: savedFeedback ? "checkmark.circle.fill" : "square.and.arrow.down")
                    .font(.system(size: 16))
                Text(savedFeedback ? "Saved!" : "Save Settings")
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
            }
            .foregroundColor(Color.centsauraTextInverted)
            .frame(maxWidth: .infinity).frame(height: 52)
            .background(LinearGradient(colors: [.centsauraCoral, .centsauraCoralDeep], startPoint: .leading, endPoint: .trailing))
            .cornerRadius(14)
            .shadow(color: Color.centsauraCoral.opacity(0.4), radius: 12, x: 0, y: 4)
        }
    }

    // MARK: - Your Data

    private var statsTable: some View {
        VStack(spacing: 0) {
            settingsRow(label: "Current streak",        value: "\(challenge.currentStreak) days")
            Divider().background(Color.centsauraDivider)
            settingsRow(label: "Longest streak",        value: "\(challenge.longestStreak) days")
            Divider().background(Color.centsauraDivider)
            settingsRow(label: "Total clean days",      value: "\(challenge.totalDaysCompleted)")
            Divider().background(Color.centsauraDivider)
            settingsRow(label: "Total bypass attempts", value: "\(challenge.bypassCount)")
            Divider().background(Color.centsauraDivider)
            settingsRow(label: "Attempts this week",    value: "\(challenge.weeklyUnlockCount) / 10")
            Divider().background(Color.centsauraDivider)
            settingsRow(label: "Money saved",           value: "$\(String(format: "%.2f", challenge.savedAmount))")
        }
        .background(Color.centsauraCardBg)
        .cornerRadius(20)
        .overlay(RoundedRectangle(cornerRadius: 20).stroke(Color.centsauraDivider, lineWidth: 1))
    }

    private var progressCard: some View {
        VStack(spacing: 14) {
            HStack {
                Text("Challenge Progress")
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundColor(.centsauraTextPrimary)
                Spacer()
                Text("Day \(challenge.currentDay) of 30")
                    .font(.system(size: 13, design: .rounded))
                    .foregroundColor(.centsauraTextSecondary)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 999).fill(Color.centsauraDivider).frame(height: 8)
                    RoundedRectangle(cornerRadius: 999)
                        .fill(LinearGradient(colors: [.centsauraCoral, .centsauraCoralDeep], startPoint: .leading, endPoint: .trailing))
                        .frame(width: max(8, geo.size.width * CGFloat(challenge.progress)), height: 8)
                        .coralGlow()
                }
            }
            .frame(height: 8)
        }
        .centsauraCard()
    }

    // MARK: - About

    @ViewBuilder
    private var goalCard: some View {
        if !challenge.userGoal.isEmpty {
            HStack(spacing: 12) {
                Image(systemName: "quote.opening")
                    .font(.system(size: 20))
                    .foregroundColor(.centsauraCoral)
                Text(challenge.userGoal)
                    .font(.system(size: 15, design: .rounded).italic())
                    .foregroundColor(.centsauraTextPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .centsauraCard()
        }
    }

    private var versionRow: some View {
        Text("Centsaura v1.0")
            .font(.system(size: 12, design: .rounded))
            .foregroundColor(.centsauraTextSecondary.opacity(0.5))
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.vertical, 4)
    }

    // MARK: - Account

    private var accountContent: some View {
        VStack(spacing: 0) {
            Button { showSignOutConfirm = true } label: {
                HStack(spacing: 12) {
                    Image(systemName: "rectangle.portrait.and.arrow.right")
                        .font(.system(size: 16)).foregroundColor(.centsauraTextPrimary).frame(width: 24)
                    Text("Sign Out")
                        .font(.system(size: 15, design: .rounded)).foregroundColor(.centsauraTextPrimary)
                    Spacer()
                }
                .padding(.horizontal, 16).padding(.vertical, 14)
            }
            Divider().background(Color.centsauraDivider)
            Button { showDeleteAccountConfirm = true } label: {
                HStack(spacing: 12) {
                    Image(systemName: "trash")
                        .font(.system(size: 16)).foregroundColor(.red).frame(width: 24)
                    Text("Delete Account")
                        .font(.system(size: 15, design: .rounded)).foregroundColor(.red)
                    Spacer()
                }
                .padding(.horizontal, 16).padding(.vertical, 14)
            }
        }
        .background(Color.centsauraCardBg)
        .cornerRadius(14)
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.centsauraDivider, lineWidth: 1))
    }

    private var resetRow: some View {
        Button { showResetConfirm = true } label: {
            HStack {
                Image(systemName: "arrow.counterclockwise")
                Text("Reset Challenge")
            }
            .ghostButtonStyle()
        }
    }

    // MARK: - Developer (DEBUG only)

    @State private var shieldRunCount = 0
    @State private var shieldLastRun: Date? = nil

    @ViewBuilder
    private var devTestingContent: some View {
        shieldHeartbeatRow
        dayControlsBlock
        punishmentControlsBlock
    }

    private var dayControlsBlock: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Day \(challenge.currentDay) of 30")
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundColor(.centsauraTextPrimary)
                Spacer()
                Button { challenge.devGoBackDay() } label: {
                    Image(systemName: "chevron.left.circle.fill").font(.system(size: 28)).foregroundColor(.orange)
                }
                Button { challenge.devAdvanceDay() } label: {
                    Image(systemName: "chevron.right.circle.fill").font(.system(size: 28)).foregroundColor(.orange)
                }
            }
            .padding(.horizontal, 16).padding(.vertical, 12)

            Divider().background(Color.orange.opacity(0.2))

            HStack(spacing: 8) {
                ForEach([1, 7, 14, 15, 29, 30], id: \.self) { day in
                    Button { challenge.devSkipToDay(day) } label: {
                        Text("D\(day)")
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .foregroundColor(challenge.currentDay == day ? Color.centsauraTextInverted : .orange)
                            .padding(.horizontal, 8).padding(.vertical, 6)
                            .background(challenge.currentDay == day ? Color.orange : Color.orange.opacity(0.12))
                            .cornerRadius(8)
                    }
                }
            }
            .padding(.horizontal, 16).padding(.vertical, 12)
        }
        .background(Color.orange.opacity(0.06))
        .cornerRadius(14)
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.orange.opacity(0.25), lineWidth: 1))
    }

    private var punishmentControlsBlock: some View {
        VStack(spacing: 0) {
            devRow(label: "Simulate Punishment Pending", icon: "shield.slash.fill") { challenge.devSimulatePunishment() }
            Divider().background(Color.orange.opacity(0.2))
            devRow(label: "Trigger Deadline Expiry (on next launch)", icon: "timer.slash") { challenge.devTriggerDeadlineExpiry() }
            Divider().background(Color.orange.opacity(0.2))
            devRow(label: "Clear Punishment Deadline", icon: "xmark.circle") { challenge.clearPunishmentDeadline() }
            Divider().background(Color.orange.opacity(0.2))
            devRow(label: "Replay Completion Screen", icon: "party.popper.fill") {
                challenge.completionScreenSeen = false
                challenge.saveSettings()
            }
        }
        .background(Color.orange.opacity(0.06))
        .cornerRadius(14)
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.orange.opacity(0.25), lineWidth: 1))
    }

    private var shieldHeartbeatRow: some View {
        let group = UserDefaults(suiteName: "group.serenity.centsaura")
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: "shield.lefthalf.filled").foregroundColor(.orange)
                Text("Shield extension runs: \(shieldRunCount)")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundColor(.centsauraTextPrimary)
                Spacer()
                Button("Refresh") {
                    shieldRunCount = group?.integer(forKey: "shield_ext_run_count") ?? 0
                    shieldLastRun = group?.object(forKey: "shield_ext_last_run") as? Date
                }
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .foregroundColor(.orange)
            }
            Text(shieldLastRun.map { "Last ran: \($0.formatted(date: .omitted, time: .standard))" }
                 ?? "Never run - open a blocked app, then tap Refresh")
                .font(.system(size: 11, design: .rounded))
                .foregroundColor(.centsauraTextSecondary)
        }
        .padding(16)
        .background(Color.orange.opacity(0.06))
        .cornerRadius(14)
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.orange.opacity(0.25), lineWidth: 1))
        .onAppear {
            shieldRunCount = group?.integer(forKey: "shield_ext_run_count") ?? 0
            shieldLastRun = group?.object(forKey: "shield_ext_last_run") as? Date
        }
    }

    // MARK: - Row helpers

    func devRow(label: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: icon).font(.system(size: 16)).foregroundColor(.orange).frame(width: 24)
                Text(label).font(.system(size: 13, design: .rounded)).foregroundColor(.centsauraTextPrimary)
                Spacer()
                Image(systemName: "chevron.right").font(.system(size: 11)).foregroundColor(.orange.opacity(0.5))
            }
            .padding(.horizontal, 16).padding(.vertical, 13)
        }
    }

    func unlockStepRow(step: String, text: String) -> some View {
        HStack(spacing: 12) {
            ZStack {
                Circle().fill(Color.centsauraCoral).frame(width: 22, height: 22)
                Text(step).font(.system(size: 11, weight: .black, design: .rounded)).foregroundColor(.white)
            }
            Text(text).font(.system(size: 13, design: .rounded)).foregroundColor(.centsauraTextPrimary)
            Spacer()
        }
        .padding(.horizontal, 14).padding(.vertical, 11)
    }

    func settingsRow(label: String, value: String) -> some View {
        HStack {
            Text(label).font(.system(size: 15, design: .rounded)).foregroundColor(.centsauraTextPrimary)
            Spacer()
            Text(value).font(.system(size: 15, weight: .semibold, design: .rounded)).foregroundColor(.centsauraCoral)
        }
        .padding(.horizontal, 16).padding(.vertical, 14)
    }

    func escalationRow(label: String, reps: Int, active: Bool, isBlock: Bool = false) -> some View {
        HStack {
            Circle().fill(active ? Color.centsauraCoral : Color.centsauraDivider).frame(width: 8, height: 8)
            Text(label)
                .font(.system(size: 13, design: .rounded))
                .foregroundColor(active ? .centsauraTextPrimary : .centsauraTextSecondary)
            Spacer()
            if isBlock {
                Text("DAY BLOCK").font(.system(size: 12, weight: .bold, design: .rounded)).foregroundColor(.red)
            } else {
                Text("\(reps) reps")
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundColor(active ? .centsauraCoral : .centsauraTextSecondary)
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 12)
        .background(active ? Color.centsauraCoral.opacity(0.06) : Color.clear)
    }
}

// MARK: - SettingsSection

private struct SettingsSection<Content: View>: View {
    let icon: String
    let title: String
    @Binding var isExpanded: Bool
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(spacing: 0) {
            Button {
                withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) { isExpanded.toggle() }
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: icon)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.centsauraCoral)
                        .frame(width: 20)
                    Text(title)
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundColor(.centsauraTextPrimary)
                    Spacer()
                    Image(systemName: "chevron.down")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(.centsauraTextSecondary.opacity(0.5))
                        .rotationEffect(.degrees(isExpanded ? 0 : -90))
                        .animation(.spring(response: 0.32, dampingFraction: 0.82), value: isExpanded)
                }
                .padding(16)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if isExpanded {
                Rectangle().fill(Color.centsauraDivider).frame(height: 1)
                VStack(spacing: 14) {
                    content()
                }
                .padding(16)
                .transition(.opacity)
            }
        }
        .background(Color.centsauraCardBg)
        .cornerRadius(20)
        .overlay(RoundedRectangle(cornerRadius: 20).stroke(Color.centsauraDivider, lineWidth: 1))
        .shadow(color: .black.opacity(0.4), radius: 12, x: 0, y: 4)
        .clipped()
    }
}
