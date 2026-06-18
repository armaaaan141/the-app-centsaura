import SwiftUI
import AVFoundation
import Vision
import UserNotifications

// MARK: - Unlock View
//
// The bypass intervention funnel. V1 collapses this to exactly four phases,
// push-ups only:
//
//   Cost Receipt  ->  Reflection  ->  Escalating push-ups  ->  Savings reveal
//
// Reflection ownership: when the user reaches UnlockView from the shield gate
// (ReflectionGateView), reflection already happened, so the host presents
// UnlockView(startAtChallenge: true) and we skip straight to the push-ups. A
// direct / forced punishment (a usage-threshold breach) runs the full four
// phases. Accessibility Mode swaps ONLY the push-up step for a single typed
// commitment, with no second track.
//
// Native Vision rep counting (BodyPoseRepCounter + RepCountingEngine) is reused
// verbatim. Push-ups are the only challenge type.

struct UnlockView: View {
    @EnvironmentObject var challenge: ChallengeManager
    @EnvironmentObject var blocking: BlockingManager
    @Environment(\.dismiss) var dismiss

    /// True when reflection already happened upstream (shield gate). Skips the
    /// Cost Receipt + reflection phases so the reflection step never runs twice.
    var startAtChallenge: Bool = false

    /// True for the reflection gate's push-up exchange: completing the reps
    /// grants a timed unlock instead of leaving the app blocked, so the
    /// missed-deadline mechanics (countdown, streak reset) don't apply.
    var grantsEntryOnComplete: Bool = false
    /// Reps required for this session, captured by the gate before this view's
    /// own bypass-attempt recording would shift the daily tier. Falls back to
    /// the weekly-escalation count for the forced/direct punishment flow.
    var repsOverride: Int? = nil
    /// The blocked app's token, captured by the gate so the unlock can be
    /// granted for the right app once reps are done.
    var entryTokenData: Data? = nil

    @State private var phase: UnlockPhase = .costReceipt

    // Reflection
    @State private var reflectionText: String = ""
    @State private var selectedReason: ImpulseReason? = nil
    @FocusState private var reflectionFocused: Bool

    // Accessibility fallback (single typed commitment, replaces push-ups only)
    @State private var commitmentInput: String = ""
    @FocusState private var commitmentFocused: Bool

    // Push-ups (Vision body pose)
    @State private var poseCounter: BodyPoseRepCounter? = nil
    @State private var isCounterReady = false
    @State private var repCount: Int = 0
    @State private var repFeedback: String = "Get ready..."
    @State private var repIntensity: Double = 0.0
    @State private var countdown = 3
    @State private var countdownTimer: Timer? = nil

    // Savings reveal
    @State private var savingsRevealTimer: Timer? = nil
    @State private var loggedBypassAmount: Double? = nil

    // Grace day
    @State private var usedGraceDay = false

    // Deadline countdown
    @State private var deadlineTimeRemaining: TimeInterval = 0
    @State private var deadlineTimer: Timer? = nil

    // One-shot completion guard
    @State private var didComplete = false

    private let store = CostReceiptStore()
    private let accessibilityPhrase = "I am choosing to stay on track."

    enum UnlockPhase {
        case costReceipt
        case reflection
        case instructions
        case countdown
        case exercising
        case commitment        // Accessibility Mode fallback for the push-up step
        case cameraDenied
        case punishmentComplete
        case entryGranted      // grantsEntryOnComplete: reps paid, unlock granted
        case savingsReveal
        case deadlineExpired
    }

    private var effectiveRepsRequired: Int { repsOverride ?? challenge.repsRequired }

    // MARK: - Body

    var body: some View {
        ZStack {
            Color.centsauraBackground.ignoresSafeArea()

            if challenge.isHardBlocked {
                hardBlockedView
            } else {
                switch phase {
                case .costReceipt:        costReceiptView
                case .reflection:         reflectionView
                case .instructions:       instructionsView
                case .countdown:          countdownView
                case .exercising:         exercisingView
                case .commitment:         commitmentView
                case .cameraDenied:       cameraDeniedView
                case .punishmentComplete: punishmentCompleteView
                case .entryGranted:       entryGrantedView
                case .savingsReveal:      savingsRevealView
                case .deadlineExpired:    deadlineExpiredView
                }
            }

            // Deadline banner on the funnel phases (not on terminal screens).
            if deadlineTimeRemaining > 0,
               phase != .punishmentComplete,
               phase != .entryGranted,
               phase != .savingsReveal,
               phase != .deadlineExpired,
               !challenge.isHardBlocked {
                VStack {
                    deadlineBanner
                    Spacer()
                }
            }
        }
        .onAppear {
            challenge.recordBypassAttempt()
            // The push-up exchange has no missed-deadline risk — only the
            // forced/direct punishment flow watches a countdown.
            if !grantsEntryOnComplete { startDeadlineCountdown() }
            // Skip Cost Receipt + reflection when the shield gate already ran them.
            phase = startAtChallenge ? .instructions : .costReceipt
        }
        .onDisappear {
            poseCounter?.stop()
            poseCounter = nil
            countdownTimer?.invalidate()
            deadlineTimer?.invalidate()
            savingsRevealTimer?.invalidate()
        }
    }

    // MARK: - Step indicator (HIG: clear progress through the linear flow)

    private var stepNumber: Int {
        switch phase {
        case .costReceipt:                     return 1
        case .reflection:                      return 2
        case .instructions, .countdown,
             .exercising, .commitment,
             .cameraDenied:                    return 3
        case .punishmentComplete, .entryGranted, .savingsReveal: return 4
        case .deadlineExpired:                 return 4
        }
    }

    private var stepIndicator: some View {
        HStack(spacing: 7) {
            ForEach(1...4, id: \.self) { i in
                Capsule()
                    .fill(i <= stepNumber ? Color.centsauraCoral : Color.centsauraDivider)
                    .frame(width: i == stepNumber ? 22 : 7, height: 6)
                    .animation(.spring(response: 0.3, dampingFraction: 0.8), value: stepNumber)
            }
        }
        .accessibilityLabel("Step \(stepNumber) of 4")
        .padding(.top, 18)
    }

    // MARK: - Phase 1: Cost Receipt

    private var receipt: String {
        let counts = store.counts(forKey: tokenKey)
        return store.receiptText(forKey: tokenKey, todayCount: counts.today, weekCount: counts.week)
    }

    private var activeTokenData: Data? {
        UserDefaults(suiteName: CostReceiptKeys.suite)?.data(forKey: CostReceiptKeys.activeToken)
    }

    private var tokenKey: String {
        if let data = activeTokenData { return CostReceiptStore.tokenKey(fromData: data) }
        return "unknown"
    }

    private var activeSource: String? {
        UserDefaults(suiteName: CostReceiptKeys.suite)?.string(forKey: CostReceiptKeys.activeSource)
    }

    var costReceiptView: some View {
        VStack(spacing: 24) {
            stepIndicator
            Spacer()

            Image("CentsauraLogo")
                .resizable().aspectRatio(contentMode: .fit)
                .frame(width: 64, height: 64)

            Text("Before you do.")
                .font(.system(size: 30, weight: .black, design: .rounded))
                .foregroundColor(.centsauraTextPrimary)

            Text(receipt)
                .font(.system(size: 18, weight: .semibold, design: .rounded))
                .foregroundColor(.centsauraTextPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(18)
                .background(Color.centsauraCardElevated)
                .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.centsauraCoral.opacity(0.4), lineWidth: 1))
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .padding(.horizontal, 24)

            Spacer()

            Button { withAnimation { phase = .reflection } } label: {
                Text("Continue").primaryButtonStyle()
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 40)
        }
    }

    // MARK: - Phase 2: Reflection (reason + written, fuzzy-matched, no AI)

    private var trimmedReflection: String {
        reflectionText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var reflectionValid: Bool {
        let t = trimmedReflection
        guard t.count >= 15 else { return false }
        return Set(t.filter { !$0.isWhitespace }).count > 1
    }

    var reflectionView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                stepIndicator
                    .frame(maxWidth: .infinity)

                VStack(alignment: .leading, spacing: 6) {
                    Text("Why this, right now?")
                        .font(.system(size: 26, weight: .bold, design: .rounded))
                        .foregroundColor(.centsauraTextPrimary)
                    Text("Name it before you push through. Ten seconds of honesty.")
                        .font(.system(size: 15, design: .rounded))
                        .foregroundColor(.centsauraTextSecondary)
                }

                // Reason dropdown
                VStack(alignment: .leading, spacing: 8) {
                    Text("What's pulling you here?")
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                        .foregroundColor(.centsauraTextPrimary)
                    Menu {
                        ForEach(ImpulseReason.allCases, id: \.self) { reason in
                            Button {
                                selectedReason = reason
                            } label: {
                                if selectedReason == reason {
                                    Label(reason.rawValue, systemImage: "checkmark")
                                } else {
                                    Text(reason.rawValue)
                                }
                            }
                        }
                    } label: {
                        HStack {
                            Text(selectedReason?.rawValue ?? "Pick a reason")
                                .font(.system(size: 15, weight: .medium, design: .rounded))
                                .foregroundColor(selectedReason == nil ? .centsauraTextSecondary : .centsauraTextPrimary)
                            Spacer()
                            Image(systemName: "chevron.up.chevron.down")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(.centsauraTextSecondary)
                        }
                        .padding(.horizontal, 14).padding(.vertical, 13)
                        .background(Color.centsauraCardBg)
                        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.centsauraDivider, lineWidth: 1))
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                    }
                    .accessibilityLabel("Pick the reason you reached for this")
                }

                // Written reflection
                VStack(alignment: .leading, spacing: 8) {
                    Text("Say it in your own words.")
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                        .foregroundColor(.centsauraTextPrimary)
                    ZStack(alignment: .topLeading) {
                        if reflectionText.isEmpty {
                            Text("Be honest. What is actually going on?")
                                .font(.system(size: 15, design: .rounded))
                                .foregroundColor(.centsauraTextSecondary.opacity(0.6))
                                .padding(.horizontal, 14).padding(.vertical, 14)
                        }
                        TextEditor(text: $reflectionText)
                            .focused($reflectionFocused)
                            .font(.system(size: 15, design: .rounded))
                            .foregroundColor(.centsauraTextPrimary)
                            .scrollContentBackground(.hidden)
                            .padding(8)
                            .frame(minHeight: 110)
                            .accessibilityLabel("Write why you reached for this, at least fifteen characters")
                    }
                    .background(Color.centsauraCardBg)
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.centsauraDivider, lineWidth: 1))
                    .clipShape(RoundedRectangle(cornerRadius: 14))

                    if !trimmedReflection.isEmpty && !reflectionValid {
                        Text("A few more words. Be real with yourself.")
                            .font(.system(size: 12, design: .rounded))
                            .foregroundColor(.centsauraCoral.opacity(0.9))
                    }
                }

                Button {
                    guard reflectionValid else { return }
                    recordReflectionEvent()
                    reflectionFocused = false
                    withAnimation { phase = .instructions }
                } label: {
                    Text("Continue")
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                        .foregroundColor(reflectionValid ? .white : .centsauraTextSecondary)
                        .frame(maxWidth: .infinity).padding(.vertical, 16)
                        .background(reflectionValid ? Color.centsauraCoral : Color.centsauraCardElevated)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                }
                .disabled(!reflectionValid)
            }
            .padding(20)
            .padding(.bottom, 40)
        }
    }

    /// Writes the reflection CostEvent (on-device queue, archived by the main app).
    /// Reason = the picked dropdown value, or the nearest ImpulseReason inferred
    /// from the written text by pure string similarity (NO AI).
    private func recordReflectionEvent() {
        let reason = selectedReason ?? inferReason(from: trimmedReflection)
        let count = store.counts(forKey: tokenKey).today
        store.appendEvent(CostEvent(
            id: UUID().uuidString,
            occurredAt: Date(),
            tokenKey: tokenKey,
            shieldShownCount: count,
            reflectionText: trimmedReflection.isEmpty ? nil : trimmedReflection,
            outcome: CostOutcome.didPushups.rawValue,
            unlockDurationGranted: 0,
            reason: reason.rawValue,
            source: activeSource
        ))
        ShieldEventSync.shared.archivePendingCostEvents()
    }

    /// Nearest ImpulseReason by word-overlap similarity. Deterministic, on-device,
    /// no model. Short keys match whole words (so "ad" does not match "had").
    private func inferReason(from text: String) -> ImpulseReason {
        let lower = text.lowercased()
        let words = Set(lower.split { !$0.isLetter }.map(String.init))
        func has(_ k: String) -> Bool { k.contains(" ") ? lower.contains(k) : words.contains(k) }
        let table: [(ImpulseReason, [String])] = [
            (.bored,        ["bored", "boredom", "restless", "nothing to do"]),
            (.stressed,     ["stressed", "stress", "anxious", "anxiety", "overwhelmed", "worried", "upset"]),
            (.saleFOMO,     ["sale", "deal", "discount", "fomo", "limited", "cheap", "missing out"]),
            (.sawAnAd,      ["ad", "advert", "saw an ad", "instagram", "tiktok", "influencer", "promoted"]),
            (.treatingSelf, ["treat", "deserve", "reward", "earned", "myself"]),
            (.habit,        ["habit", "usually", "always", "routine", "automatic", "every time"])
        ]
        var best: (ImpulseReason, Int) = (.other, 0)
        for (reason, keys) in table {
            let score = keys.reduce(0) { $0 + (has($1) ? 1 : 0) }
            if score > best.1 { best = (reason, score) }
        }
        return best.0
    }

    // MARK: - Phase 3: Instructions (push-ups)

    var instructionsView: some View {
        VStack(spacing: 24) {
            stepIndicator
            Spacer()

            Image("CentsauraLogo")
                .resizable().aspectRatio(contentMode: .fit)
                .frame(width: 70, height: 70)

            VStack(spacing: 8) {
                Text("Earn it back.")
                    .font(.system(size: 32, weight: .black, design: .rounded))
                    .foregroundColor(.centsauraTextPrimary)
                Text(challenge.unlockWarningMessage)
                    .font(.system(size: 16, design: .rounded))
                    .foregroundColor(.centsauraTextSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
            }

            HStack(spacing: 12) {
                Image(systemName: challenge.accessibilityMode ? "keyboard" : "figure.strengthtraining.traditional")
                    .font(.system(size: 24))
                    .foregroundColor(.centsauraCoral)
                VStack(alignment: .leading, spacing: 2) {
                    Text(challenge.accessibilityMode ? "Type a commitment" : "\(effectiveRepsRequired) Push-Ups")
                        .font(.system(size: 18, weight: .black, design: .rounded))
                        .foregroundColor(.centsauraTextPrimary)
                    Text(grantsEntryOnComplete ? "Attempt \(challenge.dailyBypassCount + 1) today" : "Attempt \(challenge.weeklyUnlockCount + 1) this week")
                        .font(.system(size: 12, design: .rounded))
                        .foregroundColor(.centsauraTextSecondary)
                }
            }
            .centsauraCard()
            .padding(.horizontal, 32)

            if !challenge.accessibilityMode {
                VStack(spacing: 8) {
                    HStack(spacing: 8) {
                        Image(systemName: "camera.fill").foregroundColor(.centsauraCoral)
                        Text("Camera Tracking")
                            .font(.system(size: 14, weight: .semibold, design: .rounded))
                            .foregroundColor(.centsauraTextPrimary)
                    }
                    Text("Prop your phone sideways at body level so the camera can see your full body. It counts your reps for you.")
                        .font(.system(size: 14, design: .rounded))
                        .foregroundColor(.centsauraTextSecondary)
                        .multilineTextAlignment(.center)
                }
                .centsauraCard()
                .padding(.horizontal, 32)
            }

            Spacer()

            if challenge.nextAttemptTriggersHardBlock {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundColor(.orange)
                    Text("One more attempt will block access for the rest of the day.")
                        .font(.system(size: 13, design: .rounded)).foregroundColor(.orange)
                }
                .padding(.horizontal, 32)
            }

            if challenge.bypassCount >= 5 {
                VStack(spacing: 4) {
                    Text("You've had \(challenge.bypassCount) bypass attempts.")
                        .font(.system(size: 12, design: .rounded))
                        .foregroundColor(.centsauraTextSecondary)
                    Text("Free financial counseling is available at nfcc.org")
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundColor(.centsauraCoral.opacity(0.8))
                }
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
            }

            Button { beginChallenge() } label: {
                Text("Begin").primaryButtonStyle()
            }
            .padding(.horizontal, 24)

            Button { dismiss() } label: {
                Text("Go Back").ghostButtonStyle()
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 40)
        }
    }

    private func beginChallenge() {
        if challenge.accessibilityMode {
            withAnimation { phase = .commitment }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { commitmentFocused = true }
        } else {
            requestCameraThenStart()
        }
    }

    // MARK: - Camera permission (HIG: request at point of use, graceful denial)

    private func requestCameraThenStart() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            startCountdown()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { granted in
                DispatchQueue.main.async {
                    if granted { startCountdown() }
                    else { withAnimation { phase = .cameraDenied } }
                }
            }
        default:
            withAnimation { phase = .cameraDenied }
        }
    }

    var cameraDeniedView: some View {
        VStack(spacing: 24) {
            Spacer()
            Image(systemName: "camera.metering.none")
                .font(.system(size: 56)).foregroundColor(.centsauraCoral)
            VStack(spacing: 10) {
                Text("Camera is off.")
                    .font(.system(size: 28, weight: .black, design: .rounded))
                    .foregroundColor(.centsauraTextPrimary)
                Text("The push-up counter needs the camera. Turn it on in Settings, or switch on Accessibility Mode for a typed alternative.")
                    .font(.system(size: 15, design: .rounded))
                    .foregroundColor(.centsauraTextSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
            }
            Spacer()
            Button {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            } label: {
                Text("Open Settings").primaryButtonStyle()
            }
            .padding(.horizontal, 24)
            Button { dismiss() } label: {
                Text("Go Back").ghostButtonStyle()
            }
            .padding(.horizontal, 24).padding(.bottom, 40)
        }
    }

    // MARK: - Countdown

    var countdownView: some View {
        VStack(spacing: 24) {
            Spacer()
            Text(countdown == 0 ? "GO!" : "\(countdown)")
                .font(.system(size: 100, weight: .black, design: .rounded))
                .foregroundColor(countdown == 0 ? .centsauraCoral : .centsauraTextPrimary)
                .coralGlow()
                .animation(.spring(), value: countdown)
            Text("Get into position")
                .font(.system(size: 18, design: .rounded))
                .foregroundColor(.centsauraTextSecondary)
            Spacer()
        }
    }

    func startCountdown() {
        phase = .countdown
        countdown = 3
        countdownTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { timer in
            if countdown > 0 {
                countdown -= 1
            } else {
                timer.invalidate()
                withAnimation { phase = .exercising }
            }
        }
    }

    // MARK: - Exercising (Vision body pose rep detection), preserved verbatim

    var exercisingView: some View {
        ZStack(alignment: .top) {
            if isCounterReady, let counter = poseCounter {
                CameraPreviewView(session: counter.session)
                    .ignoresSafeArea()
            } else {
                Color.black.ignoresSafeArea()
            }

            VStack(spacing: 0) {
                VStack(spacing: 4) {
                    Text("\(repCount)")
                        .font(.system(size: 80, weight: .black, design: .rounded))
                        .foregroundColor(.centsauraCoral)
                        .shadow(color: .black.opacity(0.6), radius: 6)
                    Text("of \(effectiveRepsRequired) PUSH-UPS")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                        .shadow(color: .black.opacity(0.7), radius: 2)
                        .kerning(2)
                }
                .padding(.horizontal, 24).padding(.vertical, 14)
                .background(.black.opacity(0.45))
                .cornerRadius(16)
                .padding(.top, 60)

                VStack(spacing: 4) {
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            RoundedRectangle(cornerRadius: 4).fill(Color.white.opacity(0.18))
                            RoundedRectangle(cornerRadius: 4)
                                .fill(repIntensity >= 0.98 ? Color.centsauraGold : Color.centsauraCoral)
                                .frame(width: geo.size.width * repIntensity)
                                .animation(.linear(duration: 0.1), value: repIntensity)
                        }
                    }
                    .frame(height: 8)
                    Text("DEPTH")
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .foregroundColor(.white.opacity(0.6)).kerning(2)
                }
                .padding(.horizontal, 60).padding(.top, 14)

                Spacer()

                VStack(spacing: 8) {
                    Text(repFeedback)
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                        .foregroundColor(.white)
                        .multilineTextAlignment(.center)
                        .shadow(color: .black.opacity(0.7), radius: 2)
                    HStack(spacing: 6) {
                        Image(systemName: "iphone.landscape").font(.system(size: 12))
                        Text("Prop phone sideways at body level")
                            .font(.system(size: 13, design: .rounded))
                    }
                    .foregroundColor(.white.opacity(0.75))
                    .shadow(color: .black.opacity(0.5), radius: 2)
                }
                .padding(.horizontal, 24).padding(.vertical, 16)
                .background(.black.opacity(0.5))
                .cornerRadius(16)
                .padding(.horizontal, 20).padding(.bottom, 50)
            }
        }
        .onAppear { startPoseSession() }
        .onDisappear { poseCounter?.stop(); poseCounter = nil; isCounterReady = false }
    }

    func startPoseSession() {
        repCount = 0
        repFeedback = "Get in position..."
        repIntensity = 0
        let counter = BodyPoseRepCounter(
            exercise: .pushups,
            targetReps: effectiveRepsRequired,
            onUpdate: { count, feedback, depth in
                self.repCount = count
                self.repFeedback = feedback
                self.repIntensity = depth
            },
            onComplete: {
                markChallengeComplete()
            }
        )
        poseCounter = counter
        isCounterReady = true
        counter.start()
    }

    // MARK: - Accessibility fallback (single typed commitment, replaces push-ups)

    var commitmentView: some View {
        VStack(spacing: 24) {
            stepIndicator
            Spacer()

            Image(systemName: "keyboard")
                .font(.system(size: 48)).foregroundColor(.centsauraCoral)

            VStack(spacing: 10) {
                Text("Type to continue.")
                    .font(.system(size: 28, weight: .black, design: .rounded))
                    .foregroundColor(.centsauraTextPrimary)
                Text("Type the line below, word for word.")
                    .font(.system(size: 15, design: .rounded))
                    .foregroundColor(.centsauraTextSecondary)
            }

            Text("\"\(accessibilityPhrase)\"")
                .font(.system(size: 17, weight: .semibold, design: .rounded))
                .foregroundColor(.centsauraCoral)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 28)

            TextField("Type here", text: $commitmentInput, axis: .vertical)
                .focused($commitmentFocused)
                .font(.system(size: 16, design: .rounded))
                .foregroundColor(.centsauraTextPrimary)
                .padding(14)
                .background(Color.centsauraCardBg)
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.centsauraDivider, lineWidth: 1))
                .clipShape(RoundedRectangle(cornerRadius: 14))
                .padding(.horizontal, 24)
                .onChange(of: commitmentInput) { _, newValue in
                    if newValue.trimmingCharacters(in: .whitespacesAndNewlines).caseInsensitiveCompare(accessibilityPhrase) == .orderedSame {
                        commitmentFocused = false
                        markChallengeComplete()
                    }
                }

            Spacer()
        }
    }

    // MARK: - Punishment Complete

    var punishmentCompleteView: some View {
        VStack(spacing: 28) {
            Spacer()

            ZStack {
                Circle().fill(Color.centsauraCoral.opacity(0.12)).frame(width: 120, height: 120)
                Image(systemName: "xmark.shield.fill")
                    .font(.system(size: 64)).foregroundColor(.centsauraCoral).coralGlow()
            }

            VStack(spacing: 12) {
                Text("Still Blocked.")
                    .font(.system(size: 32, weight: .black, design: .rounded))
                    .foregroundColor(.centsauraTextPrimary)
                Text("You completed the challenge. The app stays blocked. That was always the outcome, and the point.")
                    .font(.system(size: 16, design: .rounded))
                    .foregroundColor(.centsauraTextSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
            }

            if !challenge.userGoal.isEmpty {
                VStack(spacing: 6) {
                    Text("Remember why you started:")
                        .font(.system(size: 12, design: .rounded))
                        .foregroundColor(.centsauraTextSecondary)
                    Text("\"\(challenge.userGoal)\"")
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundColor(.centsauraTextPrimary)
                        .multilineTextAlignment(.center)
                }
                .centsauraCard()
                .padding(.horizontal, 32)
            }

            if challenge.graceDaysRemaining > 0 {
                Button {
                    usedGraceDay = true
                    recordPunishmentOnce()
                    withAnimation { phase = .savingsReveal }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "shield.fill").font(.system(size: 14))
                        Text("Use Grace Day, keep my streak (\(challenge.graceDaysRemaining) left)")
                            .font(.system(size: 14, weight: .semibold, design: .rounded))
                    }
                    .foregroundColor(.centsauraCoral)
                }
                .padding(.horizontal, 32)
            }

            Spacer()

            Button {
                usedGraceDay = false
                recordPunishmentOnce()
                withAnimation { phase = .savingsReveal }
            } label: {
                Text("I Accept This").primaryButtonStyle()
            }
            .padding(.horizontal, 24).padding(.bottom, 40)
        }
    }

    // MARK: - Entry Granted (push-up exchange paid off)

    var entryGrantedView: some View {
        VStack(spacing: 28) {
            Spacer()

            ZStack {
                Circle().fill(Color.centsauraGold.opacity(0.12)).frame(width: 120, height: 120)
                Image(systemName: "checkmark.shield.fill")
                    .font(.system(size: 64)).foregroundColor(.centsauraGold).goldGlow()
            }

            VStack(spacing: 12) {
                Text("You're In.")
                    .font(.system(size: 32, weight: .black, design: .rounded))
                    .foregroundColor(.centsauraTextPrimary)
                Text("Reps done. You have 10 minutes before the block returns.")
                    .font(.system(size: 16, design: .rounded))
                    .foregroundColor(.centsauraTextSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
            }

            Spacer()

            Button { dismiss() } label: {
                Text("Continue").primaryButtonStyle()
            }
            .padding(.horizontal, 24).padding(.bottom, 40)
        }
    }

    // MARK: - Phase 4: Savings Reveal (amount logging kept)

    var savingsRevealView: some View {
        VStack(spacing: 0) {
            Spacer()

            VStack(spacing: 12) {
                ZStack {
                    Circle().fill(Color.centsauraGold.opacity(0.12)).frame(width: 100, height: 100)
                    Image(systemName: "flame.fill")
                        .font(.system(size: 46)).foregroundColor(.centsauraGold)
                }
                .goldGlow()

                Text("You just resisted.")
                    .font(.system(size: 28, weight: .black, design: .rounded))
                    .foregroundColor(.centsauraTextPrimary)
                Text("That was the point.")
                    .font(.system(size: 15, design: .rounded))
                    .foregroundColor(.centsauraTextSecondary)
            }

            Spacer().frame(height: 32)

            if let amount = loggedBypassAmount {
                VStack(spacing: 8) {
                    Text(String(format: "+$%.0f logged", amount))
                        .font(.system(size: 40, weight: .black, design: .rounded))
                        .foregroundStyle(LinearGradient(
                            colors: [Color.centsauraGold, Color.centsauraGoldDeep],
                            startPoint: .topLeading, endPoint: .bottomTrailing
                        ))
                        .goldGlow()
                }
                .padding(.bottom, 16)
            } else {
                VStack(spacing: 14) {
                    Text("How much were you about to spend?")
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                        .foregroundColor(.centsauraTextPrimary)
                    Text("Optional. Helps track what you've saved over the challenge.")
                        .font(.system(size: 12, design: .rounded))
                        .foregroundColor(.centsauraTextSecondary)
                        .multilineTextAlignment(.center)

                    let amounts: [Double] = [10, 25, 50, 100, 200, 500]
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                        ForEach(amounts, id: \.self) { amt in
                            Button {
                                savingsRevealTimer?.invalidate()
                                loggedBypassAmount = amt
                                challenge.savedAmount += amt
                                challenge.saveSettings()
                                savingsRevealTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: false) { _ in
                                    dismissFromSavings()
                                }
                            } label: {
                                Text(String(format: "$%.0f", amt))
                                    .font(.system(size: 16, weight: .bold, design: .rounded))
                                    .foregroundColor(.centsauraGold)
                                    .frame(maxWidth: .infinity).padding(.vertical, 14)
                                    .background(Color.centsauraGold.opacity(0.08))
                                    .cornerRadius(12)
                                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.centsauraGold.opacity(0.22), lineWidth: 1))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(.horizontal, 24)
            }

            Spacer().frame(height: 24)

            if challenge.savedAmount > 0 || challenge.currentStreak > 0 {
                HStack(spacing: 0) {
                    if challenge.savedAmount > 0 {
                        savingsStat(value: String(format: "$%.0f", challenge.savedAmount), label: "Total Saved")
                        if challenge.currentStreak > 0 {
                            Rectangle().fill(Color.centsauraDivider).frame(width: 1, height: 36)
                        }
                    }
                    if challenge.currentStreak > 0 {
                        savingsStat(value: "\(challenge.currentStreak)", label: "Day Streak")
                    }
                }
                .padding(.vertical, 14)
                .background(Color.centsauraCardBg)
                .cornerRadius(14)
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.centsauraDivider, lineWidth: 1))
                .padding(.horizontal, 24)
            }

            Spacer()

            Button {
                savingsRevealTimer?.invalidate()
                dismissFromSavings()
            } label: {
                Text(loggedBypassAmount != nil ? "Continue" : "Skip").primaryButtonStyle()
            }
            .padding(.horizontal, 24).padding(.bottom, 40)
        }
        .onAppear {
            loggedBypassAmount = nil
            savingsRevealTimer = Timer.scheduledTimer(withTimeInterval: 8.0, repeats: false) { _ in
                dismissFromSavings()
            }
        }
        .onDisappear { savingsRevealTimer?.invalidate() }
    }

    private func savingsStat(value: String, label: String) -> some View {
        VStack(spacing: 3) {
            Text(value)
                .font(.system(size: 18, weight: .black, design: .rounded))
                .foregroundColor(.centsauraGold)
            Text(label)
                .font(.system(size: 10, design: .rounded))
                .foregroundColor(.centsauraTextSecondary)
        }
        .frame(maxWidth: .infinity)
    }

    /// Records the completed punishment exactly once (with the chosen grace-day
    /// state) and stops the deadline watcher. Called when the user leaves the
    /// punishment-complete screen, BEFORE the optional savings logging, so a
    /// swipe-away on the savings screen can never skip the record, and so the
    /// deadline timer cannot flip to "expired" after a real completion.
    private func recordPunishmentOnce() {
        guard !didComplete else { return }
        didComplete = true
        deadlineTimer?.invalidate()
        challenge.recordPunishment(useGraceDay: usedGraceDay)
        challenge.clearPunishmentDeadline()
        challenge.clearPunishmentNotifications()
    }

    /// The challenge was completed (reps done or commitment typed). Stop the
    /// deadline watcher first so it cannot race to "expired" after a real win.
    private func markChallengeComplete() {
        guard phase != .deadlineExpired, !didComplete else { return }
        deadlineTimer?.invalidate()
        if grantsEntryOnComplete {
            didComplete = true
            challenge.recordPunishment(preservesStreak: true)
            blocking.grantTimedUnlock(tokenData: entryTokenData, minutes: 10)
            withAnimation { phase = .entryGranted }
        } else {
            withAnimation { phase = .punishmentComplete }
        }
    }

    private func dismissFromSavings() {
        savingsRevealTimer?.invalidate()
        dismiss()
    }

    // MARK: - Deadline

    var deadlineBanner: some View {
        HStack(spacing: 8) {
            Image(systemName: "timer").font(.system(size: 13, weight: .semibold))
            Text("Complete within")
                .font(.system(size: 13, weight: .semibold, design: .rounded))
            Text(timeString(deadlineTimeRemaining))
                .font(.system(size: 13, weight: .black, design: .monospaced))
            Text("or your streak resets")
                .font(.system(size: 13, weight: .semibold, design: .rounded))
        }
        .foregroundColor(deadlineTimeRemaining < 1800 ? .red : .orange)
        .padding(.horizontal, 16).padding(.vertical, 10)
        .background((deadlineTimeRemaining < 1800 ? Color.red : Color.orange).opacity(0.12))
        .cornerRadius(10)
        .padding(.top, 16).padding(.horizontal, 20)
    }

    func startDeadlineCountdown() {
        deadlineTimeRemaining = challenge.punishmentTimeRemaining
        guard deadlineTimeRemaining > 0 else { return }
        deadlineTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { _ in
            // Once the challenge is completed (or recorded), stop watching the
            // deadline so a cleared deadline cannot read as "expired".
            if didComplete || phase == .punishmentComplete || phase == .savingsReveal {
                deadlineTimer?.invalidate()
                return
            }
            deadlineTimeRemaining = challenge.punishmentTimeRemaining
            if deadlineTimeRemaining <= 0 {
                deadlineTimer?.invalidate()
                challenge.handleExpiredPunishment()
                withAnimation { phase = .deadlineExpired }
            }
        }
    }

    func timeString(_ seconds: TimeInterval) -> String {
        let h = Int(seconds) / 3600
        let m = (Int(seconds) % 3600) / 60
        let s = Int(seconds) % 60
        if h > 0 { return String(format: "%d:%02d:%02d", h, m, s) }
        return String(format: "%d:%02d", m, s)
    }

    var deadlineExpiredView: some View {
        VStack(spacing: 28) {
            Spacer()
            ZStack {
                Circle().fill(Color.red.opacity(0.12)).frame(width: 120, height: 120)
                Image(systemName: "timer.slash").font(.system(size: 64)).foregroundColor(.red)
            }
            VStack(spacing: 12) {
                Text("Time's Up.")
                    .font(.system(size: 32, weight: .black, design: .rounded))
                    .foregroundColor(.centsauraTextPrimary)
                Text("You had 3 hours to complete your challenge and didn't open the app in time. Your streak has been reset.")
                    .font(.system(size: 16, design: .rounded))
                    .foregroundColor(.centsauraTextSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
            }
            Spacer()
            Button { dismiss() } label: { Text("Got It").primaryButtonStyle() }
                .padding(.horizontal, 24).padding(.bottom, 40)
        }
    }

    // MARK: - Hard Block (terminal; consequence-mirror projections removed)

    var hardBlockedView: some View {
        VStack(spacing: 28) {
            Spacer()
            ZStack {
                Circle().fill(Color.centsauraCoral.opacity(0.12)).frame(width: 120, height: 120)
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 60)).foregroundColor(.centsauraCoral)
            }
            VStack(spacing: 12) {
                Text("Blocked Today.")
                    .font(.system(size: 32, weight: .black, design: .rounded))
                    .foregroundColor(.centsauraTextPrimary)
                if challenge.hardBlockTimeRemaining > 0 {
                    Text("Access resumes in \(timeString(challenge.hardBlockTimeRemaining))")
                        .font(.system(size: 15, weight: .semibold, design: .monospaced))
                        .foregroundColor(.centsauraTextSecondary)
                }
                Text("You hit 10 bypass attempts this week. Access is paused for the rest of today so the urge can settle.")
                    .font(.system(size: 16, design: .rounded))
                    .foregroundColor(.centsauraTextSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
            }
            Spacer()
            Button { scheduleHardBlockReminder() } label: {
                Text("Remind me when block lifts").ghostButtonStyle()
            }
            .padding(.horizontal, 24)
            Button { dismiss() } label: { Text("Got It").primaryButtonStyle() }
                .padding(.horizontal, 24).padding(.bottom, 40)
        }
    }

    private func scheduleHardBlockReminder() {
        let content = UNMutableNotificationContent()
        content.title = "Block Lifted"
        content.body = "Your hard block has expired. You can access Centsaura again."
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(
            timeInterval: max(challenge.hardBlockTimeRemaining, 60), repeats: false)
        UNUserNotificationCenter.current().add(
            UNNotificationRequest(identifier: "hard_block_lifted", content: content, trigger: trigger),
            withCompletionHandler: nil)
    }
}
