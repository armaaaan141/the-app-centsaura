import SwiftUI
import FamilyControls

struct OnboardingView: View {
    @EnvironmentObject var challenge: ChallengeManager
    @StateObject private var blocking = BlockingManager.shared
    @State private var currentPage = 0
    @State private var spherePulse = false
    @State private var showAppPicker = false
    @State private var authFailed = false
    @State private var isRequestingAuth = false
    @State private var nameText = ""
    @State private var goalText = ""
    @State private var passcodeCopied = false
    @State private var commitmentText = ""
    @State private var autoBlockWebsites: Bool? = nil
    @State private var legalScrolledToBottom = false
    @State private var legalAgreed = false

    // Cost Receipt setup
    @State private var wageText = ""
    @State private var isSalaried = false
    @State private var appNicknames: [String: String] = [:]
    @State private var appBudgets: [String: String] = [:]
    private let costStore = CostReceiptStore()

    let totalPages = 16

    var body: some View {
        ZStack {
            Color.centsauraBackground.ignoresSafeArea()
            Circle()
                .fill(Color.centsauraCoral.opacity(0.08))
                .frame(width: 260, height: 260)
                .blur(radius: 60)
                .offset(y: -80)
                .ignoresSafeArea()

            VStack(spacing: 0) {
                TabView(selection: $currentPage) {
                    page1.tag(0)
                    page2.tag(1)
                    page3.tag(2)
                    pageLegal.tag(3)
                    pageName.tag(4)
                    pageGoal.tag(5)
                    pageAccessibility.tag(6)
                    page4.tag(7)
                    pageAppLockInfo.tag(8)
                    page5.tag(9)
                    page6.tag(10)
                    page7.tag(11)
                    page8.tag(12)
                    pageCommitment.tag(13)
                    pageWage.tag(14)
                    pageAppConfig.tag(15)
                }
                .tabViewStyle(.page(indexDisplayMode: .never))

                HStack(spacing: 6) {
                    ForEach(0..<totalPages, id: \.self) { i in
                        RoundedRectangle(cornerRadius: 999)
                            .fill(i == currentPage ? Color.centsauraCoral : Color.centsauraDivider)
                            .frame(width: i == currentPage ? 22 : 5, height: 5)
                            .shadow(color: i == currentPage ? Color.centsauraCoral.opacity(0.5) : .clear, radius: 4)
                            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: currentPage)
                    }
                }
                .padding(.bottom, 20)

                ctaButton
                    .padding(.horizontal, 24)
                    .padding(.bottom, 52)
            }
        }
        .onAppear { spherePulse = true }
    
        .familyActivityPicker(isPresented: $showAppPicker, selection: $blocking.activitySelection)
        .onChange(of: showAppPicker) { _, isShowing in
            if !isShowing { blocking.saveSelection() }
        }
    }

    // MARK: - CTA Button
    private let commitmentPhrase = "I commit to 30 days. No exceptions."

    @ViewBuilder
    var ctaButton: some View {
        switch currentPage {
        case 0, 1, 2, 6, 10:
            Button {
                withAnimation(.spring(response: 0.35)) { currentPage += 1 }
            } label: {
                Text("Continue").primaryButtonStyle()
            }

        case 3:
            let canAccept = legalScrolledToBottom && legalAgreed
            Button {
                withAnimation(.spring(response: 0.35)) { currentPage += 1 }
            } label: {
                Text(legalScrolledToBottom ? "I Agree — Continue" : "Scroll to Read")
                    .primaryButtonStyle()
                    .opacity(canAccept ? 1.0 : 0.38)
            }
            .disabled(!canAccept)

        case 8:
            Button {
                withAnimation(.spring(response: 0.35)) { currentPage += 1 }
            } label: {
                Text("Got it").primaryButtonStyle()
            }

        case 4:
            Button {
                let trimmed = nameText.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty {
                    challenge.saveName(trimmed)
                    withAnimation(.spring(response: 0.35)) { currentPage += 1 }
                }
            } label: {
                Text("Continue").primaryButtonStyle()
            }
            .disabled(nameText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            .opacity(nameText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0.5 : 1.0)

        case 5:
            Button {
                let trimmed = goalText.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty {
                    challenge.saveGoal(trimmed)
                    withAnimation(.spring(response: 0.35)) { currentPage += 1 }
                }
            } label: {
                Text("Save My Goal").primaryButtonStyle()
            }
            .disabled(goalText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            .opacity(goalText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0.5 : 1.0)

        case 7:
            Button {
                isRequestingAuth = true
                Task {
                    await blocking.requestAuthorization()
                    try? await Task.sleep(nanoseconds: 500_000_000)
                    await MainActor.run {
                        isRequestingAuth = false
                        blocking.checkAuthorizationStatus()
                        if blocking.isAuthorized {
                            withAnimation(.spring(response: 0.35)) { currentPage += 1 }
                        } else {
                            authFailed = true
                        }
                    }
                }
            } label: {
                if isRequestingAuth {
                    ProgressView()
                        .tint(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 56)
                        .background(
                            LinearGradient(
                                colors: [.centsauraCoral, .centsauraCoralDeep],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .cornerRadius(999)
                        .shadow(color: Color.centsauraCoral.opacity(0.4), radius: 16, x: 0, y: 6)
                } else {
                    Text("Grant Access").primaryButtonStyle()
                }
            }
            .disabled(isRequestingAuth)
            .alert("Permission Required", isPresented: $authFailed) {
                Button("Open Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                }
                Button("Try Again") {
                    isRequestingAuth = true
                    Task {
                        await blocking.requestAuthorization()
                        try? await Task.sleep(nanoseconds: 500_000_000)
                        await MainActor.run {
                            isRequestingAuth = false
                            blocking.checkAuthorizationStatus()
                            if blocking.isAuthorized {
                                withAnimation(.spring(response: 0.35)) { currentPage += 1 }
                            }
                        }
                    }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Centsaura needs Screen Time permission to block apps. Go to Settings → Screen Time and enable it, then try again.")
            }

        case 9:
            VStack(spacing: 12) {
                Button { showAppPicker = true } label: {
                    HStack(spacing: 8) {
                        Image(systemName: blocking.activitySelection.applicationTokens.isEmpty ? "plus.circle.fill" : "checkmark.circle.fill")
                        Text(blocking.activitySelection.applicationTokens.isEmpty
                             ? "Open App & Website Picker"
                             : "Change Selection")
                    }
                    .ghostButtonStyle()
                }
                Button {
                    withAnimation(.spring(response: 0.35)) { currentPage += 1 }
                } label: {
                    Text("Continue").primaryButtonStyle()
                }
                .disabled(blocking.activitySelection.applicationTokens.isEmpty
                          && blocking.activitySelection.categoryTokens.isEmpty)
                .opacity(blocking.activitySelection.applicationTokens.isEmpty
                         && blocking.activitySelection.categoryTokens.isEmpty ? 0.5 : 1.0)
            }

        case 11:
            VStack(spacing: 12) {
                Button {
                    if let url = URL(string: "App-prefs:SCREEN_TIME") {
                        UIApplication.shared.open(url)
                    }
                } label: {
                    Text("Set Screen Time Passcode").ghostButtonStyle()
                }
                Button {
                    withAnimation(.spring(response: 0.35)) { currentPage += 1 }
                } label: {
                    Text("Continue").primaryButtonStyle()
                }
            }

        case 12:
            VStack(spacing: 12) {
                Button {
                    if let url = URL(string: "App-prefs:SCREEN_TIME") {
                        UIApplication.shared.open(url)
                    }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "trash.slash.fill")
                        Text("Open Screen Time Settings")
                    }
                    .ghostButtonStyle()
                }
                Button {
                    withAnimation(.spring(response: 0.35)) { currentPage += 1 }
                } label: {
                    Text("Almost there — Last step").primaryButtonStyle()
                }
            }

        case 13:
            let ready = commitmentText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                == commitmentPhrase.lowercased()
            Button {
                withAnimation(.spring(response: 0.35)) { currentPage += 1 }
            } label: {
                Text("Continue")
                    .primaryButtonStyle()
                    .opacity(ready ? 1.0 : 0.4)
            }
            .disabled(!ready)

        case 14:
            VStack(spacing: 12) {
                Button {
                    saveWage()
                    withAnimation(.spring(response: 0.35)) { currentPage += 1 }
                } label: {
                    Text("Continue").primaryButtonStyle()
                }
                Button {
                    // Skip → no wage. Receipt drops to Tiers 3/4 (money/count only).
                    challenge.setCostReceiptWage(nil)
                    withAnimation(.spring(response: 0.35)) { currentPage += 1 }
                } label: {
                    Text("Skip — I'd rather not say").ghostButtonStyle()
                }
            }

        case 15:
            Button {
                saveAppConfigs()
                blocking.startChallenge(with: blocking.activitySelection, blockWebsites: autoBlockWebsites == true)
                challenge.startChallenge()
            } label: {
                Text("Start My 30 Days").primaryButtonStyle()
            }

        default:
            EmptyView()
        }
    }

    // MARK: - Cost Receipt setup helpers

    private func saveWage() {
        let raw = Double(wageText.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ""))
        guard let raw, raw > 0 else { challenge.setCostReceiptWage(nil); return }
        // Salaried users enter an annual figure → divide by 2080 work-hours/year.
        let hourly = isSalaried ? raw / 2080.0 : raw
        challenge.setCostReceiptWage(hourly)
    }

    private func saveAppConfigs() {
        for token in blocking.activitySelection.applicationTokens {
            let key = CostReceiptStore.tokenKey(token)
            let nickname = appNicknames[key]?.trimmingCharacters(in: .whitespaces) ?? ""
            let budget = Double(appBudgets[key]?.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: "") ?? "")
            costStore.setAppMeta(
                AppMeta(nickname: nickname, weeklyBudget: (budget ?? 0) > 0 ? budget : nil, spentThisWeek: nil),
                forKey: key
            )
        }
    }

    // MARK: - Page: Hourly Wage

    var pageWage: some View {
        VStack(spacing: 24) {
            Spacer()
            ZStack {
                Circle().fill(Color.centsauraCoral.opacity(0.12)).frame(width: 96, height: 96)
                    .overlay(Circle().stroke(Color.centsauraCoral.opacity(0.18), lineWidth: 1))
                Image(systemName: "clock.badge.dollar")
                    .font(.system(size: 44, weight: .bold))
                    .foregroundColor(.centsauraCoral)
            }.coralGlow()

            VStack(spacing: 10) {
                Text("What's an hour\nworth to you?")
                    .font(.system(size: 30, weight: .black, design: .rounded))
                    .foregroundColor(.centsauraTextPrimary)
                    .multilineTextAlignment(.center)
                Text("So the shield can show what a purchase really costs — in hours of your work, not just dollars.")
                    .font(.system(size: 15, design: .rounded))
                    .foregroundColor(.centsauraTextSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 16)
            }

            VStack(spacing: 14) {
                HStack(spacing: 8) {
                    Text("$").font(.system(size: 22, weight: .bold, design: .rounded))
                        .foregroundColor(.centsauraTextSecondary)
                    TextField(isSalaried ? "Yearly salary" : "Per hour", text: $wageText)
                        .keyboardType(.decimalPad)
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                        .foregroundColor(.centsauraTextPrimary)
                    Text(isSalaried ? "/year" : "/hour")
                        .font(.system(size: 15, design: .rounded))
                        .foregroundColor(.centsauraTextSecondary)
                }
                .padding(16)
                .background(Color.centsauraCardBg)
                .clipShape(RoundedRectangle(cornerRadius: 14))
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.centsauraDivider, lineWidth: 1))

                Toggle(isOn: $isSalaried) {
                    Text("I'm salaried — let me enter my yearly pay")
                        .font(.system(size: 14, design: .rounded))
                        .foregroundColor(.centsauraTextSecondary)
                }
                .tint(.centsauraCoral)

                Text("Stays on your device. You can skip this.")
                    .font(.system(size: 12, design: .rounded))
                    .foregroundColor(.centsauraTextSecondary.opacity(0.8))
            }
            .padding(.horizontal, 28)

            Spacer()
        }
    }

    // MARK: - Page: Per-App Budgets + Nicknames

    var pageAppConfig: some View {
        VStack(spacing: 18) {
            VStack(spacing: 10) {
                Text("Name your blocks")
                    .font(.system(size: 28, weight: .black, design: .rounded))
                    .foregroundColor(.centsauraTextPrimary)
                Text("Give each app a nickname and an optional monthly budget. The shield uses these to show what opening it costs.")
                    .font(.system(size: 14, design: .rounded))
                    .foregroundColor(.centsauraTextSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 16)
            }
            .padding(.top, 40)

            let tokens = Array(blocking.activitySelection.applicationTokens)
            if tokens.isEmpty {
                Spacer()
                Text("You blocked categories or websites — no per-app setup needed. You can add budgets later in Settings.")
                    .font(.system(size: 14, design: .rounded))
                    .foregroundColor(.centsauraTextSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 28)
                Spacer()
            } else {
                ScrollView {
                    VStack(spacing: 14) {
                        ForEach(Array(tokens.enumerated()), id: \.offset) { index, token in
                            appConfigRow(index: index, key: CostReceiptStore.tokenKey(token))
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 8)
                }
            }
        }
    }

    private func appConfigRow(index: Int, key: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Blocked app #\(index + 1)")
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundColor(.centsauraCoral)
            TextField("Nickname (e.g. Shein)", text: nicknameBinding(key))
                .font(.system(size: 15, design: .rounded))
                .foregroundColor(.centsauraTextPrimary)
                .padding(12)
                .background(Color.centsauraCardBg)
                .clipShape(RoundedRectangle(cornerRadius: 10))
            HStack(spacing: 8) {
                Text("$").foregroundColor(.centsauraTextSecondary)
                TextField("Monthly budget (optional)", text: budgetBinding(key))
                    .keyboardType(.decimalPad)
                    .font(.system(size: 15, design: .rounded))
                    .foregroundColor(.centsauraTextPrimary)
                Text("/week").font(.system(size: 13, design: .rounded))
                    .foregroundColor(.centsauraTextSecondary)
            }
            .padding(12)
            .background(Color.centsauraCardBg)
            .clipShape(RoundedRectangle(cornerRadius: 10))
        }
        .padding(14)
        .background(Color.centsauraCardElevated)
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private func nicknameBinding(_ key: String) -> Binding<String> {
        Binding(get: { appNicknames[key] ?? "" }, set: { appNicknames[key] = $0 })
    }
    private func budgetBinding(_ key: String) -> Binding<String> {
        Binding(get: { appBudgets[key] ?? "" }, set: { appBudgets[key] = $0 })
    }

    // MARK: - Page: Accessibility
    var pageAccessibility: some View {
        VStack(spacing: 28) {
            Spacer()
            ZStack {
                Circle().fill(Color.centsauraCoral.opacity(0.12)).frame(width: 96, height: 96).overlay(Circle().stroke(Color.centsauraCoral.opacity(0.18), lineWidth: 1))
                Image(systemName: "figure.walk")
                    .font(.system(size: 48, weight: .bold))
                    .foregroundColor(.centsauraCoral)
            }.coralGlow()

            VStack(spacing: 12) {
                Text("One Quick\nQuestion")
                    .font(.system(size: 32, weight: .black, design: .rounded))
                    .foregroundColor(.centsauraTextPrimary)
                    .multilineTextAlignment(.center)
                Text("Bypass challenges include push-ups, sit-ups, and squats. Is there any reason those won't work for you?")
                    .font(.system(size: 15, design: .rounded))
                    .foregroundColor(.centsauraTextSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 8)
            }

            VStack(spacing: 12) {
                accessibilityOption(
                    icon: "figure.strengthtraining.traditional",
                    title: "Physical challenges are fine",
                    subtitle: "Push-ups, sit-ups, squats, wall sits",
                    selected: !challenge.accessibilityMode
                ) {
                    challenge.accessibilityMode = false
                }
                accessibilityOption(
                    icon: "keyboard",
                    title: "Use text-based challenges",
                    subtitle: "Typing challenges and word unscramble only",
                    selected: challenge.accessibilityMode
                ) {
                    challenge.accessibilityMode = true
                }
            }
            .padding(.horizontal, 24)

            Spacer()
        }
    }

    private func accessibilityOption(icon: String, title: String, subtitle: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill(selected ? Color.centsauraCoral.opacity(0.15) : Color.centsauraDivider.opacity(0.4))
                        .frame(width: 44, height: 44)
                    Image(systemName: icon)
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundColor(selected ? .centsauraCoral : .centsauraTextSecondary)
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundColor(selected ? .centsauraTextPrimary : .centsauraTextSecondary)
                    Text(subtitle)
                        .font(.system(size: 12, design: .rounded))
                        .foregroundColor(.centsauraTextSecondary)
                }
                Spacer()
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 22))
                    .foregroundColor(selected ? .centsauraCoral : .centsauraDivider)
            }
            .padding(16)
            .background(Color.centsauraCardBg)
            .cornerRadius(14)
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .stroke(selected ? Color.centsauraCoral.opacity(0.4) : Color.centsauraDivider, lineWidth: 1.5)
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Page: App Lock Info (inserted after FamilyControls grant)
    var pageAppLockInfo: some View {
        VStack(spacing: 28) {
            Spacer()
            ZStack {
                Circle().fill(Color.centsauraCoral.opacity(0.12)).frame(width: 96, height: 96).overlay(Circle().stroke(Color.centsauraCoral.opacity(0.18), lineWidth: 1))
                Image(systemName: "lock.fill")
                    .font(.system(size: 48, weight: .bold))
                    .foregroundColor(.centsauraCoral)
            }.coralGlow()

            VStack(spacing: 12) {
                Text("One more thing.")
                    .font(.system(size: 32, weight: .black, design: .rounded))
                    .foregroundColor(.centsauraTextPrimary)
                    .multilineTextAlignment(.center)
                Text("To make this challenge stick, we recommend disabling app deletion during the 30 days. We'll walk you through setting it up yourself in your Screen Time settings — you stay fully in control.")
                    .font(.system(size: 17, design: .rounded))
                    .foregroundColor(.centsauraTextSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 8)
            }

            Spacer()
        }
        .padding(.horizontal, 32)
    }

    // MARK: - Page: Commitment Ceremony
    var pageCommitment: some View {
        VStack(spacing: 28) {
            Spacer()
            ZStack {
                Circle().fill(Color.centsauraCoral.opacity(0.12)).frame(width: 96, height: 96).overlay(Circle().stroke(Color.centsauraCoral.opacity(0.18), lineWidth: 1))
                Image(systemName: "hand.raised.fill")
                    .font(.system(size: 48, weight: .bold))
                    .foregroundColor(.centsauraCoral)
            }.coralGlow()

            VStack(spacing: 12) {
                Text("Make the\nCommitment")
                    .font(.system(size: 32, weight: .black, design: .rounded))
                    .foregroundColor(.centsauraTextPrimary)
                    .multilineTextAlignment(.center)
                Text("Type the following phrase to start your challenge. This is a promise to yourself — not just an app.")
                    .font(.system(size: 15, design: .rounded))
                    .foregroundColor(.centsauraTextSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 8)
            }

            VStack(spacing: 12) {
                Text("\"\(commitmentPhrase)\"")
                    .font(.system(size: 16, weight: .black, design: .rounded))
                    .foregroundColor(.centsauraCoral)
                    .multilineTextAlignment(.center)
                    .padding(14)
                    .frame(maxWidth: .infinity)
                    .background(Color.centsauraCoral.opacity(0.08))
                    .cornerRadius(12)

                TextField("Type the phrase above...", text: $commitmentText)
                    .font(.system(size: 15, design: .rounded))
                    .foregroundColor(.centsauraTextPrimary)
                    .padding(14)
                    .background(Color.centsauraCardBg)
                    .cornerRadius(12)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(
                                commitmentText.lowercased() == commitmentPhrase.lowercased()
                                    ? Color.centsauraCoral.opacity(0.6)
                                    : Color.centsauraDivider,
                                lineWidth: 1.5
                            )
                    )
            }
            .padding(.horizontal, 24)

            Spacer()
        }
    }

    // MARK: - Page 1 - Brand
    var page1: some View {
        VStack(spacing: 28) {
            Spacer()
            Image("CentsauraLogo")
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: 110, height: 110)
                .scaleEffect(spherePulse ? 1.05 : 1.0)
                .animation(.easeInOut(duration: 2.5).repeatForever(autoreverses: true), value: spherePulse)
            VStack(spacing: 10) {
                Text("Centsaura")
                    .font(.system(size: 40, weight: .black, design: .rounded))
                    .foregroundColor(.centsauraTextPrimary)
                Text("Take control of your\nspending. For real this time.")
                    .font(.system(size: 18, design: .rounded))
                    .foregroundColor(.centsauraTextSecondary)
                    .multilineTextAlignment(.center)
            }
            Spacer()
        }
        .padding(.horizontal, 32)
    }

    // MARK: - Page 2 - How it works
    var page2: some View {
        VStack(spacing: 28) {
            Spacer()
            ZStack {
                Circle().fill(Color.centsauraCoral.opacity(0.12)).frame(width: 96, height: 96).overlay(Circle().stroke(Color.centsauraCoral.opacity(0.18), lineWidth: 1))
                Image(systemName: "shield.fill")
                    .font(.system(size: 48, weight: .bold))
                    .foregroundColor(.centsauraCoral)
            }.coralGlow()
            Text("How it works")
                .font(.system(size: 30, weight: .black, design: .rounded))
                .foregroundColor(.centsauraTextPrimary)
            VStack(alignment: .leading, spacing: 18) {
                featureRow(icon: "xmark.app.fill",                    text: "Blocks Amazon, SHEIN, Temu and more")
                featureRow(icon: "figure.strengthtraining.traditional", text: "Bypass attempts result in a physical challenge")
                featureRow(icon: "flame.fill",                         text: "Clean days build your streak and XP")
            }
            Spacer()
        }.padding(.horizontal, 32)
    }

    // MARK: - Page 3 - The Challenge
    var page3: some View {
        VStack(spacing: 28) {
            Spacer()
            ZStack {
                Circle().fill(Color.centsauraCoral.opacity(0.12)).frame(width: 96, height: 96).overlay(Circle().stroke(Color.centsauraCoral.opacity(0.18), lineWidth: 1))
                Image(systemName: "calendar.badge.checkmark")
                    .font(.system(size: 48, weight: .bold))
                    .foregroundColor(.centsauraCoral)
            }.coralGlow()
            VStack(spacing: 12) {
                Text("The 30-Day\nChallenge")
                    .font(.system(size: 32, weight: .black, design: .rounded))
                    .foregroundColor(.centsauraTextPrimary)
                    .multilineTextAlignment(.center)
                Text("Commit to 30 days of conscious spending.\nNo impulse purchases. No exceptions.")
                    .font(.system(size: 17, design: .rounded))
                    .foregroundColor(.centsauraTextSecondary)
                    .multilineTextAlignment(.center)
                Text("The apps stay blocked the entire time. Completing a challenge does not unlock them — that's the point.")
                    .font(.system(size: 13, design: .rounded))
                    .foregroundColor(.centsauraTextSecondary.opacity(0.6))
                    .multilineTextAlignment(.center)
                    .padding(.top, 4)
            }
            Spacer()
        }.padding(.horizontal, 32)
    }

    // MARK: - Name Page
    var pageName: some View {
        VStack(spacing: 28) {
            Spacer()
            ZStack {
                Circle().fill(Color.centsauraCoral.opacity(0.12)).frame(width: 96, height: 96).overlay(Circle().stroke(Color.centsauraCoral.opacity(0.18), lineWidth: 1))
                Image(systemName: "person.fill")
                    .font(.system(size: 48, weight: .bold))
                    .foregroundColor(.centsauraCoral)
            }.coralGlow()

            VStack(spacing: 12) {
                Text("What's Your\nName?")
                    .font(.system(size: 32, weight: .black, design: .rounded))
                    .foregroundColor(.centsauraTextPrimary)
                    .multilineTextAlignment(.center)
                Text("We'll put it on your certificate when you complete the 30 days.")
                    .font(.system(size: 15, design: .rounded))
                    .foregroundColor(.centsauraTextSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 8)
            }

            TextField("Your first name", text: $nameText)
                .font(.system(size: 22, weight: .bold, design: .rounded))
                .foregroundColor(.centsauraTextPrimary)
                .multilineTextAlignment(.center)
                .padding(16)
                .background(Color.centsauraCardBg)
                .cornerRadius(14)
                .overlay(
                    RoundedRectangle(cornerRadius: 14)
                        .stroke(
                            nameText.isEmpty ? Color.centsauraDivider : Color.centsauraCoral.opacity(0.5),
                            lineWidth: 1.5
                        )
                )
                .padding(.horizontal, 32)
                .autocorrectionDisabled()

            Spacer()
        }
        .padding(.horizontal, 32)
    }

    // MARK: - Goal Page
    var pageGoal: some View {
        VStack(spacing: 28) {
            Spacer()
            ZStack {
                Circle().fill(Color.centsauraCoral.opacity(0.12)).frame(width: 96, height: 96).overlay(Circle().stroke(Color.centsauraCoral.opacity(0.18), lineWidth: 1))
                Image(systemName: "pencil.line")
                    .font(.system(size: 48, weight: .bold))
                    .foregroundColor(.centsauraCoral)
            }.coralGlow()
            VStack(spacing: 12) {
                Text("Set Your\nIntention")
                    .font(.system(size: 32, weight: .black, design: .rounded))
                    .foregroundColor(.centsauraTextPrimary)
                    .multilineTextAlignment(.center)
                Text("Every time you try to bypass a block, we'll show you this.")
                    .font(.system(size: 16, design: .rounded))
                    .foregroundColor(.centsauraTextSecondary)
                    .multilineTextAlignment(.center)
            }

            ZStack(alignment: .topLeading) {
                if goalText.isEmpty {
                    Text("e.g. I want to save $500 for a trip...")
                        .foregroundColor(.centsauraTextSecondary.opacity(0.5))
                        .padding(.horizontal, 16)
                        .padding(.top, 16)
                }
                TextEditor(text: $goalText)
                    .foregroundColor(.centsauraTextPrimary)
                    .scrollContentBackground(.hidden)
                    .padding(12)
                    .frame(minHeight: 100, maxHeight: 140)
            }
            .font(.system(size: 15, design: .rounded))
            .background(Color.centsauraCoral.opacity(0.08))
            .cornerRadius(16)
            .padding(.horizontal, 24)

            Text("Your goal is only visible to you.")
                .font(.system(size: 12, design: .rounded).italic())
                .foregroundColor(.centsauraTextSecondary.opacity(0.6))

            Spacer()
        }.padding(.horizontal, 32)
    }

    // MARK: - Page 4 - Permission
    var page4: some View {
        VStack(spacing: 28) {
            Spacer()
            ZStack {
                Circle().fill(Color.centsauraCoral.opacity(0.12)).frame(width: 96, height: 96).overlay(Circle().stroke(Color.centsauraCoral.opacity(0.18), lineWidth: 1))
                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 48, weight: .bold))
                    .foregroundColor(.centsauraCoral)
            }.coralGlow()
            VStack(spacing: 12) {
                Text("One Permission.\nFull Control.")
                    .font(.system(size: 32, weight: .black, design: .rounded))
                    .foregroundColor(.centsauraTextPrimary)
                    .multilineTextAlignment(.center)
                Text("Centsaura needs Screen Time access to block shopping apps on your device.")
                    .font(.system(size: 17, design: .rounded))
                    .foregroundColor(.centsauraTextSecondary)
                    .multilineTextAlignment(.center)
                Text("Your data stays on your device. We never see it.")
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundColor(.centsauraCoral)
                    .multilineTextAlignment(.center)
                    .padding(.top, 4)
                Text("A system dialog will appear. Tap \"Continue\" then \"Allow\" to grant access.")
                    .font(.system(size: 12, design: .rounded).italic())
                    .foregroundColor(.centsauraTextSecondary.opacity(0.6))
                    .multilineTextAlignment(.center)
            }
            Spacer()
        }.padding(.horizontal, 32)
    }

    // MARK: - Page 5 - Pick Apps
    var page5: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 20) {
                Spacer().frame(height: 20)
                ZStack {
                    Circle().fill(Color.centsauraCoral.opacity(0.12)).frame(width: 96, height: 96).overlay(Circle().stroke(Color.centsauraCoral.opacity(0.18), lineWidth: 1))
                    Image(systemName: "apps.iphone")
                        .font(.system(size: 48, weight: .bold))
                        .foregroundColor(.centsauraCoral)
                }.coralGlow()

                VStack(spacing: 8) {
                    Text("Choose What\nto Block")
                        .font(.system(size: 32, weight: .black, design: .rounded))
                        .foregroundColor(.centsauraTextPrimary)
                        .multilineTextAlignment(.center)
                    Text("Use the picker below to add apps and websites. This is how Centsaura enforces the challenge.")
                        .font(.system(size: 14, design: .rounded))
                        .foregroundColor(.centsauraTextSecondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 16)
                }

                // Auto-block consent card
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 8) {
                        Image(systemName: "globe.badge.chevron.backward")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(.centsauraCoral)
                        Text("AUTO-BLOCK SHOPPING WEBSITES?")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .foregroundColor(.centsauraTextSecondary)
                            .kerning(1.5)
                    }
                    Text("Silently blocks Amazon, Temu, SHEIN, eBay and 15+ other shopping sites in Safari. No challenge required — just a hard stop. For full punishment you'll still need to add them in the picker below.")
                        .font(.system(size: 13, design: .rounded))
                        .foregroundColor(.centsauraTextSecondary)
                        .fixedSize(horizontal: false, vertical: true)

                    HStack(spacing: 10) {
                        Button {
                            withAnimation(.spring(response: 0.3)) { autoBlockWebsites = true }
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: autoBlockWebsites == true ? "checkmark.circle.fill" : "circle")
                                    .font(.system(size: 16))
                                Text("Yes, block them")
                                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                            }
                            .foregroundColor(autoBlockWebsites == true ? .centsauraCoral : .centsauraTextSecondary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(autoBlockWebsites == true ? Color.centsauraCoral.opacity(0.12) : Color.centsauraCardBg)
                            .cornerRadius(10)
                            .overlay(RoundedRectangle(cornerRadius: 10).stroke(autoBlockWebsites == true ? Color.centsauraCoral.opacity(0.4) : Color.centsauraDivider, lineWidth: 1.5))
                        }
                        .buttonStyle(.plain)

                        Button {
                            withAnimation(.spring(response: 0.3)) { autoBlockWebsites = false }
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: autoBlockWebsites == false ? "checkmark.circle.fill" : "circle")
                                    .font(.system(size: 16))
                                Text("No thanks")
                                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                            }
                            .foregroundColor(autoBlockWebsites == false ? .centsauraCoral : .centsauraTextSecondary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(autoBlockWebsites == false ? Color.centsauraCoral.opacity(0.12) : Color.centsauraCardBg)
                            .cornerRadius(10)
                            .overlay(RoundedRectangle(cornerRadius: 10).stroke(autoBlockWebsites == false ? Color.centsauraCoral.opacity(0.4) : Color.centsauraDivider, lineWidth: 1.5))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(16)
                .background(Color.centsauraCardBg)
                .cornerRadius(16)
                .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.centsauraDivider, lineWidth: 1))
                .padding(.horizontal, 20)

                // Two-tier explanation
                VStack(spacing: 10) {
                    // Shield tier
                    HStack(alignment: .top, spacing: 12) {
                        ZStack {
                            Circle().fill(Color.centsauraCoral.opacity(0.15)).frame(width: 36, height: 36)
                            Image(systemName: "bell.badge.fill")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundColor(.centsauraCoral)
                        }
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Added in picker → Full punishment")
                                .font(.system(size: 13, weight: .bold, design: .rounded))
                                .foregroundColor(.centsauraTextPrimary)
                            Text("Shield screen appears, notification sent, challenge required within 3 hours.")
                                .font(.system(size: 12, design: .rounded))
                                .foregroundColor(.centsauraTextSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer()
                    }
                    .padding(14)
                    .background(Color.centsauraCoral.opacity(0.07))
                    .cornerRadius(12)
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.centsauraCoral.opacity(0.25), lineWidth: 1))

                    // Silent tier
                    HStack(alignment: .top, spacing: 12) {
                        ZStack {
                            Circle().fill(Color.centsauraDivider).frame(width: 36, height: 36)
                            Image(systemName: "speaker.slash.fill")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundColor(.centsauraTextSecondary)
                        }
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Not in picker → Silent block only")
                                .font(.system(size: 13, weight: .bold, design: .rounded))
                                .foregroundColor(.centsauraTextSecondary)
                            Text("Safari blocks the page with no warning. No challenge required — easy to work around.")
                                .font(.system(size: 12, design: .rounded))
                                .foregroundColor(.centsauraTextSecondary.opacity(0.7))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer()
                    }
                    .padding(14)
                    .background(Color.centsauraCardBg)
                    .cornerRadius(12)
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.centsauraDivider, lineWidth: 1))
                }
                .padding(.horizontal, 20)

                // Step by step instructions
                VStack(spacing: 10) {
                    stepCard(
                        step: "1",
                        title: "Tap \"Open App & Website Picker\"",
                        body: "A system sheet slides up. This is iOS's official consent screen."
                    )
                    stepCard(
                        step: "2",
                        title: "Add shopping apps",
                        body: "In the Apps tab, search for and tap: Amazon, Temu, SHEIN, eBay, Wish — any app you impulse buy on."
                    )
                    stepCard(
                        step: "3",
                        title: "Add shopping websites",
                        body: "Tap the Websites tab at the top of the picker. Add: amazon.com, temu.com, shein.com, ebay.com, aliexpress.com — so Safari also triggers the challenge."
                    )
                    stepCard(
                        step: "4",
                        title: "Block other browsers",
                        body: "Back in the Apps tab, add Chrome, Firefox, Edge, or Brave if installed — they can bypass website blocks. Tap Done."
                    )
                }
                .padding(.horizontal, 20)

                // Selection status
                VStack(spacing: 8) {
                    if !blocking.activitySelection.applicationTokens.isEmpty || !blocking.activitySelection.webDomainTokens.isEmpty {
                        HStack(spacing: 16) {
                            if !blocking.activitySelection.applicationTokens.isEmpty {
                                HStack(spacing: 6) {
                                    Image(systemName: "checkmark.circle.fill").foregroundColor(.centsauraCoral)
                                    Text("\(blocking.activitySelection.applicationTokens.count) apps")
                                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                                        .foregroundColor(.centsauraTextPrimary)
                                }
                            }
                            if !blocking.activitySelection.webDomainTokens.isEmpty {
                                HStack(spacing: 6) {
                                    Image(systemName: "checkmark.circle.fill").foregroundColor(.centsauraCoral)
                                    Text("\(blocking.activitySelection.webDomainTokens.count) websites")
                                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                                        .foregroundColor(.centsauraTextPrimary)
                                }
                            }
                            Text("selected — all will trigger punishment")
                                .font(.system(size: 12, design: .rounded))
                                .foregroundColor(.centsauraTextSecondary)
                        }
                        .centsauraCard()
                        .padding(.horizontal, 20)
                    } else {
                        HStack(spacing: 8) {
                            Image(systemName: "exclamationmark.circle")
                                .foregroundColor(.centsauraTextSecondary)
                            Text("Nothing selected yet — open the picker below")
                                .font(.system(size: 13, design: .rounded))
                                .foregroundColor(.centsauraTextSecondary)
                        }
                        .padding(.horizontal, 20)
                    }
                }

                Spacer().frame(height: 20)
            }
        }
    }

    // MARK: - Page 6 - Browser warning
    // FIX: Removed toggles that didn't actually block browsers.
    // Now just a clear info page telling users what they already did (or still need to do).
    var page6: some View {
        VStack(spacing: 24) {
            Spacer()
            ZStack {
                Circle().fill(Color.centsauraCoral.opacity(0.12)).frame(width: 96, height: 96).overlay(Circle().stroke(Color.centsauraCoral.opacity(0.18), lineWidth: 1))
                Image(systemName: "globe")
                    .font(.system(size: 48, weight: .bold))
                    .foregroundColor(.centsauraCoral)
            }.coralGlow()

            VStack(spacing: 12) {
                Text("Double Check\nBrowsers")
                    .font(.system(size: 32, weight: .black, design: .rounded))
                    .foregroundColor(.centsauraTextPrimary)
                    .multilineTextAlignment(.center)
                Text("Safari is blocked via the websites you selected. But other browsers installed on your phone can bypass that.")
                    .font(.system(size: 15, design: .rounded))
                    .foregroundColor(.centsauraTextSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 16)
            }

            VStack(spacing: 10) {
                browserInfoRow(name: "Google Chrome",   icon: "globe.badge.chevron.backward")
                browserInfoRow(name: "Firefox",         icon: "flame")
                browserInfoRow(name: "Microsoft Edge",  icon: "e.circle")
                browserInfoRow(name: "Opera",           icon: "o.circle")
                browserInfoRow(name: "Brave",           icon: "shield")
                browserInfoRow(name: "DuckDuckGo",      icon: "hand.raised")
            }
            .padding(.horizontal, 24)

            Text("If any of these are on your phone and you didn't select them in the picker, go back and add them.")
                .font(.system(size: 12, design: .rounded).italic())
                .foregroundColor(.centsauraTextSecondary.opacity(0.7))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)

            Spacer()
        }
    }

    // MARK: - Page 7 - Passcode
    var page7: some View {
        VStack(spacing: 24) {
            Spacer()

            ZStack {
                Circle().fill(Color.centsauraCoral.opacity(0.12)).frame(width: 96, height: 96).overlay(Circle().stroke(Color.centsauraCoral.opacity(0.18), lineWidth: 1))
                Image(systemName: "lock.fill")
                    .font(.system(size: 48, weight: .bold))
                    .foregroundColor(.centsauraCoral)
            }.coralGlow()

            VStack(spacing: 10) {
                Text("Lock It In.")
                    .font(.system(size: 32, weight: .black, design: .rounded))
                    .foregroundColor(.centsauraTextPrimary)
                Text("This is your Screen Time passcode. Copy it, paste it into Screen Time settings, then we'll hide it for 30 days.")
                    .font(.system(size: 16, design: .rounded))
                    .foregroundColor(.centsauraTextSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 8)
            }

            // Passcode display — shown in 8-char groups for readability
            VStack(spacing: 12) {
                VStack(spacing: 6) {
                    ForEach(Array(stride(from: 0, to: 32, by: 8)), id: \.self) { i in
                        let end = min(i + 8, challenge.setupPasscode.count)
                        let startIndex = challenge.setupPasscode.index(challenge.setupPasscode.startIndex, offsetBy: i)
                        let endIndex = challenge.setupPasscode.index(challenge.setupPasscode.startIndex, offsetBy: end)
                        Text(String(challenge.setupPasscode[startIndex..<endIndex]))
                            .font(.system(size: 20, weight: .black, design: .monospaced))
                            .foregroundColor(.centsauraCoral)
                            .tracking(3)
                    }
                }
                .coralGlow()
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
                .frame(maxWidth: .infinity)
                .background(Color.centsauraCoral.opacity(0.08))
                .cornerRadius(16)
                .padding(.horizontal, 24)

                Button {
                    UIPasteboard.general.string = challenge.setupPasscode
                    withAnimation { passcodeCopied = true }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                        withAnimation { passcodeCopied = false }
                    }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: passcodeCopied ? "checkmark.circle.fill" : "doc.on.doc.fill")
                        Text(passcodeCopied ? "Copied!" : "Copy Passcode")
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                    }
                    .foregroundColor(passcodeCopied ? .green : .centsauraCoral)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 12)
                    .background(Color.centsauraCoral.opacity(0.1))
                    .cornerRadius(12)
                }
            }

            VStack(spacing: 6) {
                Text("After copying, tap \"Set Screen Time Passcode\" below, paste it in, and confirm.")
                    .font(.system(size: 13, design: .rounded))
                    .foregroundColor(.centsauraTextSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
                Text("You won't see this again until day 30.")
                    .font(.system(size: 12, design: .rounded).italic())
                    .foregroundColor(.centsauraTextSecondary.opacity(0.6))
                    .multilineTextAlignment(.center)
            }

            Spacer()
        }
    }

    // MARK: - Page 8 - Prevent Deletion
    var page8: some View {
        VStack(spacing: 24) {
            Spacer()

            ZStack {
                Circle().fill(Color.centsauraCoral.opacity(0.12)).frame(width: 96, height: 96).overlay(Circle().stroke(Color.centsauraCoral.opacity(0.18), lineWidth: 1))
                Image(systemName: "trash.slash.fill")
                    .font(.system(size: 48, weight: .bold))
                    .foregroundColor(.centsauraCoral)
            }.coralGlow()

            VStack(spacing: 10) {
                Text("Disable App Deletion.")
                    .font(.system(size: 32, weight: .black, design: .rounded))
                    .foregroundColor(.centsauraTextPrimary)
                    .multilineTextAlignment(.center)
                Text("We want to turn off your ability to delete apps on this device for 30 days. This means you cannot delete Centsaura — or any other app — until the challenge is over.")
                    .font(.system(size: 15, design: .rounded))
                    .foregroundColor(.centsauraTextSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 8)
            }

            // What this does / doesn't do
            VStack(spacing: 8) {
                HStack(spacing: 10) {
                    Image(systemName: "checkmark.circle.fill").foregroundColor(.centsauraCoral)
                    Text("Stops you from deleting Centsaura mid-challenge")
                        .font(.system(size: 13, design: .rounded))
                        .foregroundColor(.centsauraTextPrimary)
                    Spacer()
                }
                HStack(spacing: 10) {
                    Image(systemName: "checkmark.circle.fill").foregroundColor(.centsauraCoral)
                    Text("Requires your Screen Time passcode to undo — which you won't have")
                        .font(.system(size: 13, design: .rounded))
                        .foregroundColor(.centsauraTextPrimary)
                    Spacer()
                }
                HStack(spacing: 10) {
                    Image(systemName: "xmark.circle.fill").foregroundColor(.centsauraTextSecondary)
                    Text("Does not affect how any apps work — only deletion")
                        .font(.system(size: 13, design: .rounded))
                        .foregroundColor(.centsauraTextSecondary)
                    Spacer()
                }
            }
            .centsauraCard()
            .padding(.horizontal, 20)

            VStack(spacing: 4) {
                Text("How to enable it:")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundColor(.centsauraTextSecondary)
                Text("Screen Time → Content & Privacy Restrictions → iTunes & App Store Purchases → Deleting Apps → Don't Allow")
                    .font(.system(size: 12, design: .rounded))
                    .foregroundColor(.centsauraTextSecondary.opacity(0.7))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
            }

            Spacer()
        }
    }

    // MARK: - Helpers

    func stepCard(step: String, title: String, body: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            ZStack {
                Circle().fill(Color.centsauraCoral).frame(width: 28, height: 28)
                Text(step)
                    .font(.system(size: 14, weight: .black, design: .rounded))
                    .foregroundColor(.white)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundColor(.centsauraTextPrimary)
                Text(body)
                    .font(.system(size: 13, design: .rounded))
                    .foregroundColor(.centsauraTextSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .centsauraCard()
    }

    func browserInfoRow(name: String, icon: String) -> some View {
        HStack(spacing: 12) {
            ZStack {
                Circle().fill(Color.centsauraCoral.opacity(0.12)).frame(width: 36, height: 36)
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.centsauraCoral)
            }
            Text(name)
                .font(.system(size: 15, weight: .semibold, design: .rounded))
                .foregroundColor(.centsauraTextPrimary)
            Spacer()
            Text("Block in picker")
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .foregroundColor(.centsauraCoral.opacity(0.8))
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color.centsauraCoral.opacity(0.08))
                .cornerRadius(6)
        }
        .centsauraCard()
    }

    func featureRow(icon: String, text: String) -> some View {
        HStack(spacing: 16) {
            ZStack {
                Circle().fill(Color.centsauraCoral.opacity(0.12)).frame(width: 40, height: 40)
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(.centsauraCoral)
            }
            Text(text)
                .font(.system(size: 16, design: .rounded))
                .foregroundColor(.centsauraTextPrimary)
        }
    }

    // MARK: - Page: Legal Consent

    var pageLegal: some View {
        VStack(spacing: 0) {

            // Fixed header
            VStack(spacing: 8) {
                ZStack {
                    Circle()
                        .fill(Color.centsauraCoral.opacity(0.12))
                        .frame(width: 80, height: 80)
                        .overlay(Circle().stroke(Color.centsauraCoral.opacity(0.18), lineWidth: 1))
                    Image(systemName: "doc.text.fill")
                        .font(.system(size: 38, weight: .bold))
                        .foregroundColor(.centsauraCoral)
                }
                .coralGlow()
                .padding(.top, 28)

                Text("Before We Start")
                    .font(.system(size: 28, weight: .black, design: .rounded))
                    .foregroundColor(.centsauraTextPrimary)

                Text("Read our Privacy Policy and Terms of Service. Scroll all the way to the bottom to unlock the Continue button.")
                    .font(.system(size: 14, design: .rounded))
                    .foregroundColor(.centsauraTextSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 28)

                HStack(spacing: 6) {
                    Image(systemName: legalScrolledToBottom ? "checkmark.circle.fill" : "arrow.down.circle")
                        .font(.system(size: 13, weight: .semibold))
                    Text(legalScrolledToBottom ? "Documents read" : "Scroll to read")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                }
                .foregroundColor(legalScrolledToBottom ? Color(hex: "34C759") : .centsauraTextSecondary.opacity(0.6))
                .animation(.easeOut(duration: 0.3), value: legalScrolledToBottom)
                .padding(.bottom, 6)
            }

            // Scrollable legal content
            ScrollView(.vertical, showsIndicators: true) {
                VStack(alignment: .leading, spacing: 0) {

                    // ── PRIVACY POLICY ──────────────────────
                    legalDocHeader("PRIVACY POLICY")

                    legalBlock(heading: "The Short Version",
                        body: "Most of what Centsaura records about your behavior — journal entries, moods, vault items, savings figures — stays on your device only. Your account email and your challenge progress (streak, days, and a record that a bypass occurred) sync to your account so they survive a reinstall. We never receive which apps or websites you block, and we never sell anything.")

                    legalBlock(heading: "What We Collect",
                        body: "• Email address and password — handled by our authentication provider, Supabase\n• Challenge progress synced to your account: streak, days completed, and bypass events (time, a coarse type, and any exercise reps completed) — protected by row-level security so only you can read it\n• Journal entries, emotions, moods, vault items, savings amounts, and goals — stored locally on your device only, never transmitted\n• Camera: activated in real-time for rep counting only. No images, video, or biometric data are recorded, saved, or transmitted. Processing is done entirely in device memory and discarded after each rep.\n• Screen Time selections and any blocked-app attempts: kept entirely on your device via Apple's system. We never receive which apps or websites you choose to block.")

                    legalBlock(heading: "What We Do Not Collect",
                        body: "No location data. No contacts. No health data. No advertising identifiers. No analytics SDK. No crash telemetry. No browsing history. No social network data.")

                    legalBlock(heading: "How We Use Your Information",
                        body: "Your email is used only for account login and recovery. All behavioral data powers the app's features locally on your device. We do not use your information for advertising, profiling, or sale to any third party.")

                    legalBlock(heading: "Third Parties",
                        body: "Supabase, Inc. processes your email address and hashed password for authentication. No other third party receives your data. We do not sell, share, or broker your personal information.")

                    legalBlock(heading: "Your Rights",
                        body: "You may request access, correction, or deletion of your account data at any time. EU/EEA residents have additional rights under GDPR including portability and the right to lodge a complaint. California residents have rights under CCPA. Contact us at the email below to exercise any right.")

                    legalBlock(heading: "Minors",
                        body: "Centsaura is for users 13 and older. We do not knowingly collect data from anyone under 13. If you are between 13 and 17, you may use Centsaura only with the knowledge and consent of a parent or guardian, who is responsible for supervising the physical-activity challenges.")

                    legalBlock(heading: "Data Retention",
                        body: "Account data (email) is retained until you request account deletion. On-device data is removed when you delete the app. Request account deletion by emailing us.")

                    legalBlock(heading: "Changes",
                        body: "We will notify you of material changes by email or in-app notice at least 14 days before they take effect. Continued use after the effective date constitutes acceptance.")

                    // Divider
                    Rectangle()
                        .fill(Color.centsauraDivider)
                        .frame(height: 1)
                        .padding(.vertical, 20)

                    // ── TERMS OF SERVICE ─────────────────────
                    legalDocHeader("TERMS OF SERVICE")

                    legalBlock(heading: "Who Can Use Centsaura",
                        body: "You must be 13 or older. By using Centsaura you confirm you meet this requirement. If you are between 13 and 17, you confirm that a parent or guardian has agreed to these terms on your behalf and supervises your use of the physical-activity challenges.")

                    legalBlock(heading: "What Centsaura Is",
                        body: "Centsaura is a personal finance habit tool — not a financial advisor, therapist, or medical device. Nothing in the app is professional advice. No specific financial or behavioral outcome is guaranteed.")

                    legalBlock(heading: "Physical Activity",
                        body: "Challenge features include push-ups, squats, sit-ups, and wall sits. By using these features you confirm you are voluntarily choosing to exercise and are solely responsible for your physical safety. Consult a physician before starting any exercise program. If you are under 18, a parent or guardian must approve and supervise your use of these features. Team Centsaura is not responsible for any injury resulting from use of the exercise features. Non-physical, text-based challenges are always available as an alternative — you can switch to them at any time in Settings if physical exercise is not appropriate for you.")

                    legalBlock(heading: "Screen Time Access",
                        body: "Centsaura uses Apple's Screen Time API under your explicit authorization. You can revoke this at any time through Settings → Screen Time. Centsaura does not control your device — all restrictions operate through Apple's own system under your authorization.")

                    legalBlock(heading: "Acceptable Use",
                        body: "You may not use Centsaura for unlawful purposes, create multiple accounts to circumvent features, or attempt to reverse engineer or tamper with the app.")

                    legalBlock(heading: "Intellectual Property",
                        body: "All Centsaura content — name, logo, design, code, challenge structure — is owned by Team Centsaura. Your personal content (journals, vault items) belongs to you.")

                    legalBlock(heading: "Limitation of Liability",
                        body: "Team Centsaura's total liability to you shall not exceed the amount you paid in the 12 months before a claim (or $10 USD if no payment was made). We are not liable for indirect, incidental, or consequential damages.")

                    legalBlock(heading: "Governing Law",
                        body: "These Terms are governed by applicable law. Contact us at the email address listed in the app to resolve disputes informally before filing any formal claim.")

                    legalBlock(heading: "Changes to Terms",
                        body: "Material changes will be communicated by email at least 14 days before taking effect. Continued use after that date constitutes acceptance.")

                    // Agreement checkbox
                    Button {
                        withAnimation(.spring(response: 0.3)) { legalAgreed.toggle() }
                    } label: {
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: legalAgreed ? "checkmark.square.fill" : "square")
                                .font(.system(size: 22))
                                .foregroundColor(legalAgreed ? .centsauraCoral : .centsauraTextSecondary)
                                .animation(.spring(response: 0.3), value: legalAgreed)
                            Text("I have read and agree to the Privacy Policy and Terms of Service.")
                                .font(.system(size: 14, weight: .semibold, design: .rounded))
                                .foregroundColor(.centsauraTextPrimary)
                                .multilineTextAlignment(.leading)
                            Spacer()
                        }
                        .padding(16)
                        .background(legalAgreed ? Color.centsauraCoral.opacity(0.08) : Color.centsauraCardBg)
                        .cornerRadius(14)
                        .overlay(
                            RoundedRectangle(cornerRadius: 14)
                                .stroke(legalAgreed ? Color.centsauraCoral.opacity(0.4) : Color.centsauraDivider, lineWidth: 1.5)
                        )
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 12)

                    // Scroll-to-bottom detector
                    Color.clear
                        .frame(height: 1)
                        .onAppear { legalScrolledToBottom = true }
                        .padding(.bottom, 24)
                }
                .padding(.horizontal, 20)
            }
        }
    }

    private func legalDocHeader(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 11, weight: .black, design: .rounded))
            .foregroundColor(.centsauraCoral)
            .kerning(3)
            .padding(.vertical, 14)
    }

    private func legalBlock(heading: String, body: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(heading)
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundColor(.centsauraTextPrimary)
            Text(body)
                .font(.system(size: 12, design: .rounded))
                .foregroundColor(.centsauraTextSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .lineSpacing(3)
        }
        .padding(.bottom, 14)
    }
}
