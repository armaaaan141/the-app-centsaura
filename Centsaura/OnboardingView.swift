import SwiftUI
import FamilyControls

struct OnboardingView: View {
    @EnvironmentObject var challenge: ChallengeManager
    @EnvironmentObject var theme: ThemeManager
    @StateObject private var blocking = BlockingManager.shared
    @State private var currentPage = 0
    @State private var spherePulse = false
    @State private var cinematicGlow = false
    @State private var showAppPicker = false
    @State private var authFailed = false
    @State private var isRequestingAuth = false
    @State private var nameText = ""
    @State private var goalText = ""
    @State private var passcodeCopied = false
    @State private var commitmentText = ""
    @State private var autoBlockWebsites: Bool? = nil

    let totalPages = 13

    var body: some View {
        ZStack {
            theme.background.ignoresSafeArea()

            // Cinematic animated orbs
            Circle()
                .fill(Color.centsauraCoral.opacity(cinematicGlow ? 0.1 : 0.04))
                .frame(width: 300, height: 300)
                .blur(radius: 70)
                .offset(x: cinematicGlow ? 40 : -40, y: -120)
                .ignoresSafeArea()

            Circle()
                .fill(Color.centsauraCoral.opacity(cinematicGlow ? 0.06 : 0.02))
                .frame(width: 200, height: 200)
                .blur(radius: 50)
                .offset(x: cinematicGlow ? -60 : 60, y: 200)
                .ignoresSafeArea()

            VStack(spacing: 0) {
                TabView(selection: $currentPage) {
                    page1.tag(0)
                    page2.tag(1)
                    page3.tag(2)
                    pageName.tag(3)
                    pageGoal.tag(4)
                    pageAccessibility.tag(5)
                    page4.tag(6)
                    pageAppLockInfo.tag(7)
                    page5.tag(8)
                    page6.tag(9)
                    page7.tag(10)
                    page8.tag(11)
                    pageCommitment.tag(12)
                }
                .tabViewStyle(.page(indexDisplayMode: .never))

                HStack(spacing: 6) {
                    ForEach(0..<totalPages, id: \.self) { i in
                        RoundedRectangle(cornerRadius: 999)
                            .fill(i == currentPage ? Color.centsauraCoral : Color(hex: "262220"))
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
        .onAppear {
            spherePulse = true
            withAnimation(.easeInOut(duration: 4.0).repeatForever(autoreverses: true)) {
                cinematicGlow = true
            }
        }
        .onChange(of: currentPage) { _ in
            SoundManager.shared.selection()
        }
    
        .familyActivityPicker(isPresented: $showAppPicker, selection: $blocking.activitySelection)
        .onChange(of: showAppPicker) { isShowing in
            if !isShowing { blocking.saveSelection() }
        }
    }

    // MARK: - CTA Button
    private let commitmentPhrase = "I commit to 30 days. No exceptions."

    @ViewBuilder
    var ctaButton: some View {
        switch currentPage {
        case 0, 1, 2, 5, 9:
            Button {
                withAnimation(.spring(response: 0.35)) { currentPage += 1 }
            } label: {
                Text("Continue").primaryButtonStyle()
            }

        case 7:
            Button {
                withAnimation(.spring(response: 0.35)) { currentPage += 1 }
            } label: {
                Text("Got it").primaryButtonStyle()
            }

        case 3:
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

        case 4:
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

        case 6:
            // FIX: Re-check authorization status after dialog closes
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

        case 8:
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

        case 10:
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

        case 11:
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

        case 12:
            let ready = commitmentText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                == commitmentPhrase.lowercased()
            Button {
                blocking.startChallenge(with: blocking.activitySelection, blockWebsites: autoBlockWebsites == true)
                challenge.startChallenge()
            } label: {
                Text("Start My 30 Days")
                    .primaryButtonStyle()
                    .opacity(ready ? 1.0 : 0.4)
            }
            .disabled(!ready)

        default:
            EmptyView()
        }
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
                Text("To make your challenge stick, we'll lock app deletion while your challenge is active. You agreed to this — hold yourself to it.")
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
            CentsauraSphere(size: 110)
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
}
