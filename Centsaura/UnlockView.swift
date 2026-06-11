import SwiftUI
import AVFoundation
import Vision
import UserNotifications

// MARK: - Unlock View
// Random challenge assigned each attempt — completing it is the PUNISHMENT, not a reward

struct UnlockView: View {
    @EnvironmentObject var challenge: ChallengeManager
    @Environment(\.dismiss) var dismiss

    @State private var poseCounter: BodyPoseRepCounter? = nil
    @State private var isCounterReady = false
    @State private var repCount: Int = 0
    @State private var repFeedback: String = "Get ready..."
    @State private var repIntensity: Double = 0.0
    @State private var phase: UnlockPhase = .goalReminder
    @State private var countdown = 3
    @State private var countdownTimer: Timer? = nil

    // Deadline countdown
    @State private var deadlineTimeRemaining: TimeInterval = 0
    @State private var deadlineTimer: Timer? = nil

    // Wall sit
    @State private var wallSitTimeRemaining: Int = 60
    @State private var wallSitTimer: Timer? = nil

    // Typing challenge
    @State private var typedText: String = ""
    @State private var lastKeystroke: Date = Date()
    @State private var keystrokeDelay: Double = 0.35
    @State private var isTypingLocked = false
    @FocusState private var isTypingFocused: Bool
    var targetPhrase: String { challenge.personalizedTypingPhrase }

    // Unscramble
    @State private var currentWord = MoneyWords.random()
    @State private var unscrambleInput: String = ""
    @State private var unscrambleWrong = false
    @State private var unscrambleAttempts = 0

    // Journal prompt
    @State private var journalResponse: String = ""
    @State private var selectedCopingChoice: CopingChoice? = nil

    // Reward audit
    @State private var selectedBypassEmotion: BypassEmotion? = nil
    @State private var selectedBypassNeed: BypassNeed? = nil

    // Savings reveal
    @State private var savingsRevealTimer: Timer? = nil
    @State private var loggedBypassAmount: Double? = nil

    // Grace day + emotion tag
    @State private var usedGraceDay = false
    @State private var selectedEmotion: EmotionTag? = nil

    @State private var goalConfirmText: String = ""
    @State private var goalConfirmFail: Bool = false
    @State private var reflectionText: String = ""

    // Breathing
    @State private var breathPhase: BreathPhase = .inhale
    @State private var breathCount: Int = 0
    @State private var breathProgress: Double = 0
    @State private var breathTimer: Timer? = nil
    @State private var breathSecondsLeft: Int = 4

    enum BreathPhase { case inhale, hold, exhale }

    enum UnlockPhase {
        case goalReminder
        case goalConfirmation
        case mandatoryReflection
        case journalPrompt
        case emotionalSupport
        case rewardAuditEmotion
        case rewardAuditNeed
        case instructions
        case countdown
        case exercising
        case wallSitting
        case typing
        case unscrambling
        case breathing
        case punishmentComplete
        case savingsReveal
        case emotionTagging
        case hardBlocked
        case deadlineExpired
    }

    var body: some View {
        ZStack {
            Color.centsauraBackground.ignoresSafeArea()

            if challenge.isHardBlocked {
                hardBlockedView
            } else {
                switch phase {
                case .goalReminder:        goalReminderView
                case .goalConfirmation:    goalConfirmationView
                case .mandatoryReflection: mandatoryReflectionView
                case .journalPrompt:       journalPromptView
                case .emotionalSupport:    emotionalSupportView
                case .rewardAuditEmotion:  rewardAuditEmotionView
                case .rewardAuditNeed:     rewardAuditNeedView
                case .instructions:        instructionsView
                case .countdown:           countdownView
                case .exercising:          exercisingView
                case .wallSitting:         wallSitView
                case .typing:              typingView
                case .unscrambling:        unscrambleView
                case .breathing:           breathingView
                case .punishmentComplete:  punishmentCompleteView
                case .savingsReveal:       savingsRevealView
                case .emotionTagging:      emotionTaggingView
                case .hardBlocked:         hardBlockedView
                case .deadlineExpired:     deadlineExpiredView
                }
            }

            // Countdown banner — shown on all phases except completion/expired
            if deadlineTimeRemaining > 0,
               phase != .punishmentComplete,
               phase != .hardBlocked,
               phase != .deadlineExpired {
                VStack {
                    deadlineBanner
                    Spacer()
                }
            }
        }
        .onAppear {
            challenge.recordBypassAttempt()
            let daily = challenge.dailyBypassCount
            currentWord = MoneyWords.random()
            startDeadlineCountdown()
            if daily == 2 {
                withAnimation { phase = .goalConfirmation }
            } else if daily >= 3 {
                withAnimation { phase = .mandatoryReflection }
            }
        }
        .onDisappear {
            poseCounter?.stop()
            poseCounter = nil
            countdownTimer?.invalidate()
            wallSitTimer?.invalidate()
            breathTimer?.invalidate()
            deadlineTimer?.invalidate()
            savingsRevealTimer?.invalidate()
        }
    }

    // MARK: - Goal Reminder Screen
    var goalReminderView: some View {
        VStack(spacing: 32) {
            Spacer()

            VStack(spacing: 12) {
                Text("Your goal.")
                    .font(.system(size: 22, weight: .black, design: .rounded))
                    .foregroundColor(.centsauraTextSecondary)

                if challenge.userGoal.isEmpty {
                    Text("oops! You didn't set a goal.\nGo back and set one.")
                        .font(.system(size: 18, design: .rounded))
                        .foregroundColor(.centsauraTextSecondary)
                        .multilineTextAlignment(.center)
                } else {
                    Text("\"\(challenge.userGoal)\"")
                        .font(.system(size: 24, weight: .black, design: .rounded))
                        .foregroundColor(.centsauraTextPrimary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 32)
                }
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 32)
            .background(Color.centsauraCoral.opacity(0.08))
            .cornerRadius(20)
            .padding(.horizontal, 24)

            Text("Keep this in mind as you continue.")
                .font(.system(size: 16, design: .rounded))
                .foregroundColor(.centsauraTextSecondary)

            Spacer()

            Button {
                withAnimation { phase = .journalPrompt }
            } label: {
                Text("Continue").primaryButtonStyle()
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 40)
        }
    }

    // MARK: - Journal Prompt Screen
    var journalPromptView: some View {
        VStack(spacing: 28) {
            Spacer()

            VStack(spacing: 12) {
                Text("Before we continue.")
                    .font(.system(size: 26, weight: .black, design: .rounded))
                    .foregroundColor(.centsauraTextPrimary)
                Text("What's happening right now that's making you want to open this app?")
                    .font(.system(size: 16, design: .rounded))
                    .foregroundColor(.centsauraTextSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 16)
            }

            ZStack(alignment: .topLeading) {
                if journalResponse.isEmpty {
                    Text("e.g. bored, stressed, saw an ad...")
                        .foregroundColor(.centsauraTextSecondary.opacity(0.5))
                        .padding(.horizontal, 16).padding(.top, 16)
                }
                TextEditor(text: $journalResponse)
                    .foregroundColor(.centsauraTextPrimary)
                    .scrollContentBackground(.hidden)
                    .padding(12)
                    .frame(minHeight: 100, maxHeight: 140)
            }
            .font(.system(size: 15, design: .rounded))
            .background(Color.centsauraCoral.opacity(0.06))
            .cornerRadius(16)
            .padding(.horizontal, 24)

            Text("Your response is private. It helps you notice patterns over time.")
                .font(.system(size: 12, design: .rounded).italic())
                .foregroundColor(.centsauraTextSecondary.opacity(0.6))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)

            Spacer()

            Button {
                withAnimation { phase = .emotionalSupport }
            } label: {
                Text(journalResponse.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Skip" : "Continue")
                    .primaryButtonStyle()
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 40)
        }
    }

    // MARK: - Emotional Support Screen
    var emotionalSupportView: some View {
        ScrollView {
            VStack(spacing: 28) {
                Spacer().frame(height: 24)

                VStack(spacing: 10) {
                    Text("Try this first.")
                        .font(.system(size: 28, weight: .black, design: .rounded))
                        .foregroundColor(.centsauraTextPrimary)
                    Text("The urge usually passes in 10 minutes.\nOne of these might be all you need.")
                        .font(.system(size: 15, weight: .medium, design: .rounded))
                        .foregroundColor(.centsauraTextSecondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 20)
                }

                VStack(spacing: 12) {
                    ForEach(CopingChoice.allCases, id: \.self) { choice in
                        Button {
                            selectedCopingChoice = choice
                            challenge.recordBypassCopingChoice(choice)
                            dismiss()
                        } label: {
                            HStack(spacing: 16) {
                                Image(systemName: choice.icon)
                                    .font(.system(size: 22))
                                    .foregroundColor(.centsauraCoral)
                                    .frame(width: 32)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(choice.label)
                                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                                        .foregroundColor(.centsauraTextPrimary)
                                    Text(choice.followUpMessage)
                                        .font(.system(size: 12, design: .rounded))
                                        .foregroundColor(.centsauraTextSecondary)
                                        .multilineTextAlignment(.leading)
                                }
                                Spacer()
                                Image(systemName: "arrow.right")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundColor(.centsauraTextSecondary)
                            }
                            .padding(16)
                            .background(Color.centsauraCardBg)
                            .cornerRadius(16)
                            .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.centsauraDivider, lineWidth: 1))
                        }
                    }
                }
                .padding(.horizontal, 24)

                Button {
                    withAnimation { phase = .rewardAuditEmotion }
                } label: {
                    Text("I'd rather take the challenge")
                        .ghostButtonStyle()
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 40)
            }
        }
    }

    // MARK: - Reward Audit: Emotion Screen
    var rewardAuditEmotionView: some View {
        VStack(spacing: 28) {
            Spacer()

            VStack(spacing: 10) {
                Text("What's really going on?")
                    .font(.system(size: 26, weight: .black, design: .rounded))
                    .foregroundColor(.centsauraTextPrimary)
                Text("Be honest. This helps rewire the pattern.")
                    .font(.system(size: 15, weight: .medium, design: .rounded))
                    .foregroundColor(.centsauraTextSecondary)
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal, 24)

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                ForEach(BypassEmotion.allCases, id: \.self) { emotion in
                    Button {
                        withAnimation(.spring(response: 0.25)) { selectedBypassEmotion = emotion }
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                            withAnimation { phase = .rewardAuditNeed }
                        }
                    } label: {
                        VStack(spacing: 6) {
                            Text(emotion.icon)
                                .font(.system(size: 30))
                            Text(emotion.label)
                                .font(.system(size: 12, weight: .semibold, design: .rounded))
                                .foregroundColor(selectedBypassEmotion == emotion ? .centsauraCoral : .centsauraTextPrimary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(selectedBypassEmotion == emotion ? Color.centsauraCoral.opacity(0.12) : Color.centsauraCardBg)
                        .cornerRadius(14)
                        .overlay(
                            RoundedRectangle(cornerRadius: 14)
                                .stroke(selectedBypassEmotion == emotion ? Color.centsauraCoral.opacity(0.5) : Color.centsauraDivider, lineWidth: 1.5)
                        )
                        .scaleEffect(selectedBypassEmotion == emotion ? 1.04 : 1.0)
                    }
                }
            }
            .padding(.horizontal, 24)

            Spacer()
        }
    }

    // MARK: - Reward Audit: Need Screen
    var rewardAuditNeedView: some View {
        VStack(spacing: 28) {
            Spacer()

            VStack(spacing: 10) {
                if let emotion = selectedBypassEmotion {
                    Text("When you feel \(emotion.label.lowercased()),")
                        .font(.system(size: 18, weight: .semibold, design: .rounded))
                        .foregroundColor(.centsauraTextSecondary)
                }
                Text("what do you actually need?")
                    .font(.system(size: 26, weight: .black, design: .rounded))
                    .foregroundColor(.centsauraTextPrimary)
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal, 24)

            VStack(spacing: 10) {
                ForEach(BypassNeed.allCases, id: \.self) { need in
                    Button {
                        selectedBypassNeed = need
                        if let emotion = selectedBypassEmotion {
                            challenge.recordBypassAudit(emotion: emotion, need: need)
                        }
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                            withAnimation { phase = .instructions }
                        }
                    } label: {
                        HStack(spacing: 14) {
                            Image(systemName: need.icon)
                                .font(.system(size: 20))
                                .foregroundColor(.centsauraCoral)
                                .frame(width: 28)
                            Text(need.label)
                                .font(.system(size: 16, weight: .semibold, design: .rounded))
                                .foregroundColor(.centsauraTextPrimary)
                            Spacer()
                            if selectedBypassNeed == need {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundColor(.centsauraCoral)
                            }
                        }
                        .padding(16)
                        .background(selectedBypassNeed == need ? Color.centsauraCoral.opacity(0.10) : Color.centsauraCardBg)
                        .cornerRadius(16)
                        .overlay(
                            RoundedRectangle(cornerRadius: 16)
                                .stroke(selectedBypassNeed == need ? Color.centsauraCoral.opacity(0.45) : Color.centsauraDivider, lineWidth: 1.5)
                        )
                    }
                }
            }
            .padding(.horizontal, 24)

            Spacer()
        }
    }

    // MARK: - Goal Confirmation Screen (2nd daily bypass)
    var goalConfirmationView: some View {
        VStack(spacing: 28) {
            Spacer()
            VStack(spacing: 12) {
                Image(systemName: "quote.opening")
                    .font(.system(size: 36))
                    .foregroundColor(.centsauraCoral)
                Text("Type your goal.")
                    .font(.system(size: 28, weight: .black, design: .rounded))
                    .foregroundColor(.centsauraTextPrimary)
                Text("Second bypass today.\nType your goal exactly to continue.")
                    .font(.system(size: 15, design: .rounded))
                    .foregroundColor(.centsauraTextSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
            }
            if !challenge.userGoal.isEmpty {
                Text("\"\(challenge.userGoal)\"")
                    .font(.system(size: 18, weight: .semibold, design: .rounded))
                    .foregroundColor(.centsauraCoral)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
            }
            ZStack(alignment: .topLeading) {
                if goalConfirmText.isEmpty {
                    Text("Type your goal here...")
                        .foregroundColor(.centsauraTextSecondary.opacity(0.5))
                        .padding(.horizontal, 16).padding(.top, 16)
                }
                TextEditor(text: $goalConfirmText)
                    .foregroundColor(.centsauraTextPrimary)
                    .scrollContentBackground(.hidden)
                    .padding(12)
                    .frame(minHeight: 80, maxHeight: 120)
            }
            .font(.system(size: 15, design: .rounded))
            .background(Color.centsauraCoral.opacity(0.06))
            .cornerRadius(16)
            .padding(.horizontal, 24)
            if goalConfirmFail {
                Text("That doesn't match your goal. Try again.")
                    .font(.system(size: 13, design: .rounded))
                    .foregroundColor(.red)
            }
            Spacer()
            Button {
                let typed = goalConfirmText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                let saved = challenge.userGoal.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                if typed == saved {
                    goalConfirmFail = false
                    withAnimation { phase = .goalReminder }
                } else {
                    withAnimation { goalConfirmFail = true }
                }
            } label: {
                Text("Confirm & Continue").primaryButtonStyle()
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 40)
        }
    }

    // MARK: - Mandatory Reflection Screen (3rd+ daily bypass)
    var mandatoryReflectionView: some View {
        VStack(spacing: 28) {
            Spacer()
            VStack(spacing: 12) {
                Image(systemName: "exclamationmark.bubble.fill")
                    .font(.system(size: 36))
                    .foregroundColor(.orange)
                Text("Reflect first.")
                    .font(.system(size: 28, weight: .black, design: .rounded))
                    .foregroundColor(.centsauraTextPrimary)
                Text("Third bypass today.\nWrite at least 20 characters about why you're here again.")
                    .font(.system(size: 15, design: .rounded))
                    .foregroundColor(.centsauraTextSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
            }
            ZStack(alignment: .topLeading) {
                if reflectionText.isEmpty {
                    Text("What's pulling you back? Be honest...")
                        .foregroundColor(.centsauraTextSecondary.opacity(0.5))
                        .padding(.horizontal, 16).padding(.top, 16)
                }
                TextEditor(text: $reflectionText)
                    .foregroundColor(.centsauraTextPrimary)
                    .scrollContentBackground(.hidden)
                    .padding(12)
                    .frame(minHeight: 120, maxHeight: 180)
            }
            .font(.system(size: 15, design: .rounded))
            .background(Color.centsauraCoral.opacity(0.06))
            .cornerRadius(16)
            .padding(.horizontal, 24)
            HStack {
                Spacer()
                Text("\(reflectionText.count) / 20 characters")
                    .font(.system(size: 12, design: .rounded))
                    .foregroundColor(reflectionText.count >= 20 ? .centsauraCoral : .centsauraTextSecondary)
            }
            .padding(.horizontal, 28)
            Spacer()
            Button {
                withAnimation { phase = .goalReminder }
            } label: {
                Text("Continue to Challenge").primaryButtonStyle()
                    .opacity(reflectionText.count >= 20 ? 1.0 : 0.4)
            }
            .disabled(reflectionText.count < 20)
            .padding(.horizontal, 24)
            .padding(.bottom, 40)
        }
    }

    // MARK: - Instructions Screen
    var instructionsView: some View {
        VStack(spacing: 24) {
            Spacer()

            Image("CentsauraLogo")
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: 70, height: 70)

            VStack(spacing: 8) {
                Text("App Blocked.")
                    .font(.system(size: 32, weight: .black, design: .rounded))
                    .foregroundColor(.centsauraTextPrimary)
                Text(challenge.unlockWarningMessage)
                    .font(.system(size: 16, design: .rounded))
                    .foregroundColor(.centsauraTextSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
            }

            // Challenge badge
            HStack(spacing: 12) {
                Image(systemName: challenge.weeklyUnlockCount == 0
                      ? "lungs.fill"
                      : challenge.currentChallengeType.icon)
                    .font(.system(size: 24))
                    .foregroundColor(.centsauraCoral)
                VStack(alignment: .leading, spacing: 2) {
                    Text(challengeDescription)
                        .font(.system(size: 18, weight: .black, design: .rounded))
                        .foregroundColor(.centsauraTextPrimary)
                    Text("Attempt \(challenge.weeklyUnlockCount + 1) this week")
                        .font(.system(size: 12, design: .rounded))
                        .foregroundColor(.centsauraTextSecondary)
                }
            }
            .centsauraCard()
            .padding(.horizontal, 32)



            // Camera tracking instruction for physical exercises
            if challenge.weeklyUnlockCount > 0 && challenge.currentChallengeType.usesMotion {
                VStack(spacing: 8) {
                    HStack(spacing: 8) {
                        Image(systemName: "camera.fill").foregroundColor(.centsauraCoral)
                        Text("Camera Tracking")
                            .font(.system(size: 14, weight: .semibold, design: .rounded))
                            .foregroundColor(.centsauraTextPrimary)
                    }
                    Text("Prop your phone sideways at body level so the camera can see your full body. The AI tracks your reps automatically.")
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
                        .font(.system(size: 13, design: .rounded))
                        .foregroundColor(.orange)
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
                Text("Begin Challenge").primaryButtonStyle()
            }
            .padding(.horizontal, 24)

            Button { dismiss() } label: {
                Text("Go Back").ghostButtonStyle()
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 40)
        }
    }

    // MARK: - Breathing Challenge
    var breathingView: some View {
        VStack(spacing: 32) {
            Spacer()

            ZStack {
                // Ambient pulsing glow behind the circle
                Circle()
                    .fill(Color.centsauraCoral.opacity(breathPhase == .inhale ? 0.22 : 0.08))
                    .frame(width: 180, height: 180)
                    .blur(radius: 28)
                    .animation(.easeInOut(duration: 1), value: breathPhase == .inhale)

                // Outer track ring
                Circle()
                    .stroke(Color.centsauraCoral.opacity(0.18), lineWidth: 3)
                    .frame(width: 240, height: 240)

                // Expanding fill — grows on inhale, shrinks on exhale
                Circle()
                    .fill(Color.centsauraCoral.opacity(0.12))
                    .frame(width: 240 * breathProgress, height: 240 * breathProgress)
                    .animation(.linear(duration: 1), value: breathProgress)

                // Inner coral glow pulse ring
                Circle()
                    .stroke(
                        LinearGradient(
                            colors: [Color.centsauraCoral.opacity(0.6), Color.centsauraCoral.opacity(0.2)],
                            startPoint: .topLeading, endPoint: .bottomTrailing
                        ),
                        lineWidth: 2
                    )
                    .frame(width: 240 * max(breathProgress, 0.3), height: 240 * max(breathProgress, 0.3))
                    .animation(.linear(duration: 1), value: breathProgress)

                VStack(spacing: 4) {
                    Text(breathPhaseLabel)
                        .font(.system(size: 22, weight: .black, design: .rounded))
                        .foregroundColor(.centsauraCoral)
                    Text("\(breathSecondsLeft)")
                        .font(.system(size: 56, weight: .black, design: .rounded))
                        .foregroundColor(.centsauraTextPrimary)
                }
            }
            .coralGlow()

            VStack(spacing: 8) {
                Text("Breathe.")
                    .font(.system(size: 32, weight: .black, design: .rounded))
                    .foregroundColor(.centsauraTextPrimary)
                Text("Cycle \(breathCount + 1) of \(totalBreathCycles)")
                    .font(.system(size: 14, design: .rounded))
                    .foregroundColor(.centsauraTextSecondary)
                Text("Take a moment before making a decision.\nA few seconds of intention can change the outcome.")
                    .font(.system(size: 14, design: .rounded))
                    .foregroundColor(.centsauraTextSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
            }

            Spacer()
        }
        .onAppear { startBreathing() }
    }

    var breathPhaseLabel: String {
        switch breathPhase {
        case .inhale: return "Inhale"
        case .hold:   return "Hold"
        case .exhale: return "Exhale"
        }
    }

    var totalBreathCycles: Int {
        switch challenge.weeklyUnlockCount {
        case 0:     return 1
        case 1...2: return 2
        default:    return 3
        }
    }

    func startBreathing() {
        breathPhase = .inhale
        breathSecondsLeft = 4
        breathProgress = 0
        breathCount = 0
        runBreathCycle()
    }

    func runBreathCycle() {
        let phases: [(BreathPhase, Int, Double)] = [
            (.inhale, 4, 1.0),
            (.hold,   4, 1.0),
            (.exhale, 4, 0.0)
        ]
        var phaseIndex = 0

        func nextPhase() {
            if phaseIndex >= phases.count {
                breathCount += 1
                if breathCount >= totalBreathCycles {
                    withAnimation { phase = .punishmentComplete }
                    return
                }
                phaseIndex = 0
            }
            let (bp, seconds, progress) = phases[phaseIndex]
            breathPhase = bp
            breathSecondsLeft = seconds
            breathProgress = progress
            phaseIndex += 1
            var remaining = seconds
            breathTimer?.invalidate()
            breathTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { timer in
                remaining -= 1
                breathSecondsLeft = remaining
                if remaining <= 0 {
                    timer.invalidate()
                    nextPhase()
                }
            }
        }
        nextPhase()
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

    // MARK: - Exercising (Vision body pose rep detection)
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
                    Text("of \(challenge.repsRequired) \(challenge.currentChallengeType.displayName.uppercased())")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                        .shadow(color: .black.opacity(0.7), radius: 2)
                        .kerning(2)
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 14)
                .background(.black.opacity(0.45))
                .cornerRadius(16)
                .padding(.top, 60)

                // Live depth bar — fills as the user descends so they can
                // self-correct range of motion in real time
                VStack(spacing: 4) {
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            RoundedRectangle(cornerRadius: 4)
                                .fill(Color.white.opacity(0.18))
                            RoundedRectangle(cornerRadius: 4)
                                .fill(repIntensity >= 0.98 ? Color.centsauraGold : Color.centsauraCoral)
                                .frame(width: geo.size.width * repIntensity)
                                .animation(.linear(duration: 0.1), value: repIntensity)
                        }
                    }
                    .frame(height: 8)
                    Text("DEPTH")
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .foregroundColor(.white.opacity(0.6))
                        .kerning(2)
                }
                .padding(.horizontal, 60)
                .padding(.top, 14)

                Spacer()

                VStack(spacing: 8) {
                    Text(repFeedback)
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                        .foregroundColor(.white)
                        .multilineTextAlignment(.center)
                        .shadow(color: .black.opacity(0.7), radius: 2)
                    HStack(spacing: 6) {
                        Image(systemName: "iphone.landscape")
                            .font(.system(size: 12))
                        Text("Prop phone sideways at body level")
                            .font(.system(size: 13, design: .rounded))
                    }
                    .foregroundColor(.white.opacity(0.75))
                    .shadow(color: .black.opacity(0.5), radius: 2)
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 16)
                .background(.black.opacity(0.5))
                .cornerRadius(16)
                .padding(.horizontal, 20)
                .padding(.bottom, 50)
            }
        }
        .onAppear { startPoseSession() }
        .onDisappear { poseCounter?.stop(); poseCounter = nil; isCounterReady = false }
    }

    // MARK: - Wall Sit
    var wallSitView: some View {
        VStack(spacing: 32) {
            Spacer()

            ZStack {
                Circle()
                    .stroke(Color.centsauraCoral.opacity(0.2), lineWidth: 12)
                    .frame(width: 160, height: 160)
                Circle()
                    .trim(from: 0, to: CGFloat(wallSitTimeRemaining) / 60.0)
                    .stroke(Color.centsauraCoral, style: StrokeStyle(lineWidth: 12, lineCap: .round))
                    .frame(width: 160, height: 160)
                    .rotationEffect(.degrees(-90))
                    .animation(.linear(duration: 1), value: wallSitTimeRemaining)
                Text("\(wallSitTimeRemaining)")
                    .font(.system(size: 52, weight: .black, design: .rounded))
                    .foregroundColor(.centsauraTextPrimary)
            }

            VStack(spacing: 8) {
                Text("Wall Sit.")
                    .font(.system(size: 32, weight: .black, design: .rounded))
                    .foregroundColor(.centsauraTextPrimary)
                Text("Back against the wall. Thighs parallel to the floor.\nHold the position until the timer ends.")
                    .font(.system(size: 15, design: .rounded))
                    .foregroundColor(.centsauraTextSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
            }

            Spacer()
        }
    }

    // MARK: - Typing Challenge
    var typingView: some View {
        VStack(spacing: 28) {
            Spacer()

            VStack(spacing: 12) {
                Text("Type this phrase.")
                    .font(.system(size: 28, weight: .black, design: .rounded))
                    .foregroundColor(.centsauraTextPrimary)
                Text("\"\(targetPhrase)\"")
                    .font(.system(size: 18, design: .rounded).italic())
                    .foregroundColor(.centsauraCoral)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
            }

            VStack(spacing: 8) {
                Text(typedText.isEmpty ? "Start typing..." : typedText)
                    .font(.system(size: 16, design: .rounded))
                    .foregroundColor(typedText.isEmpty ? .centsauraTextSecondary : .centsauraTextPrimary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 16)
                    .frame(maxWidth: .infinity, minHeight: 80)
                    .background(Color.centsauraCoral.opacity(0.08))
                    .cornerRadius(16)
                    .padding(.horizontal, 24)

                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        RoundedRectangle(cornerRadius: 999)
                            .fill(Color.white.opacity(0.1)).frame(height: 6)
                        RoundedRectangle(cornerRadius: 999)
                            .fill(Color.centsauraCoral)
                            .frame(
                                width: geo.size.width * CGFloat(typedText.count) / CGFloat(targetPhrase.count),
                                height: 6
                            )
                    }
                }
                .frame(height: 6).padding(.horizontal, 24)
            }

            if isTypingLocked {
                Text("Slow down. Type at a deliberate pace.")
                    .font(.system(size: 13, design: .rounded))
                    .foregroundColor(.orange)
            }

            TextField("", text: $typedText)
                .focused($isTypingFocused)
                .opacity(0)
                .frame(width: 1, height: 1)
                .onChange(of: typedText) { _, newValue in
                    handleTypingInput(newValue)
                }

            Button { isTypingFocused = true } label: {
                HStack(spacing: 8) {
                    Image(systemName: isTypingFocused ? "keyboard.fill" : "keyboard")
                        .font(.system(size: 14))
                    Text(isTypingFocused ? "Typing..." : "Tap to Type")
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                }
                .foregroundColor(.centsauraCoral)
                .padding(.horizontal, 32)
                .padding(.vertical, 14)
                .background(Color.centsauraCoral.opacity(isTypingFocused ? 0.18 : 0.12))
                .cornerRadius(14)
            }

            Spacer()
        }
    }

    // MARK: - Unscramble
    var unscrambleView: some View {
        VStack(spacing: 28) {
            Spacer()

            VStack(spacing: 8) {
                Text("Unscramble this word.")
                    .font(.system(size: 28, weight: .black, design: .rounded))
                    .foregroundColor(.centsauraTextPrimary)
                Text("Hint: \(currentWord.hint)")
                    .font(.system(size: 14, design: .rounded).italic())
                    .foregroundColor(.centsauraTextSecondary)
            }

            Text(currentWord.scrambled)
                .font(.system(size: 42, weight: .black, design: .rounded))
                .foregroundColor(.centsauraCoral)
                .tracking(8)
                .coralGlow()

            VStack(spacing: 8) {
                ZStack {
                    if unscrambleInput.isEmpty {
                        Text("Your answer")
                            .foregroundColor(.centsauraTextSecondary.opacity(0.35))
                    }
                    TextField("", text: $unscrambleInput)
                        .multilineTextAlignment(.center)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                }
                .font(.system(size: 24, weight: .bold, design: .rounded))
                .padding()
                .background(Color.centsauraCoral.opacity(0.08))
                .cornerRadius(14)
                .padding(.horizontal, 32)

                if unscrambleWrong {
                    Text("Incorrect. Try again. (\(unscrambleAttempts) attempts)")
                        .font(.system(size: 13, design: .rounded))
                        .foregroundColor(.red)
                }
            }

            Button { checkUnscramble() } label: {
                Text("Submit").primaryButtonStyle()
            }
            .padding(.horizontal, 24)

            Spacer()
        }
    }

    // MARK: - Punishment Complete
    var punishmentCompleteView: some View {
        VStack(spacing: 28) {
            Spacer()

            ZStack {
                Circle()
                    .fill(Color.centsauraCoral.opacity(0.12))
                    .frame(width: 120, height: 120)
                Image(systemName: "xmark.shield.fill")
                    .font(.system(size: 64))
                    .foregroundColor(.centsauraCoral)
                    .coralGlow()
            }

            VStack(spacing: 12) {
                Text("Still Blocked.")
                    .font(.system(size: 32, weight: .black, design: .rounded))
                    .foregroundColor(.centsauraTextPrimary)
                Text("You completed the challenge. The app remains blocked. That was always the outcome — and the point.")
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

            HStack(spacing: 16) {
                VStack(spacing: 4) {
                    Text("\(challenge.weeklyUnlockCount + 1)")
                        .font(.system(size: 28, weight: .black, design: .rounded))
                        .foregroundColor(.centsauraCoral)
                    Text("attempts\nthis week")
                        .font(.system(size: 12, design: .rounded))
                        .foregroundColor(.centsauraTextSecondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)

                VStack(spacing: 4) {
                    Text(challenge.weeklyUnlockCount == 0
                         ? "Breathing"
                         : challenge.currentChallengeType.displayName)
                        .font(.system(size: 16, weight: .black, design: .rounded))
                        .foregroundColor(.centsauraCoral)
                    Text("challenge\ncompleted")
                        .font(.system(size: 12, design: .rounded))
                        .foregroundColor(.centsauraTextSecondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
            }
            .centsauraCard()
            .padding(.horizontal, 32)

            if challenge.nextAttemptTriggersHardBlock {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundColor(.orange)
                    Text("One more attempt will block access for the rest of the day.")
                        .font(.system(size: 13, design: .rounded)).foregroundColor(.orange)
                }
                .padding(.horizontal, 32)
            }

            // Grace day option
            if challenge.graceDaysRemaining > 0 {
                Button {
                    usedGraceDay = true
                    withAnimation { phase = .savingsReveal }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "shield.fill")
                            .font(.system(size: 14))
                        Text("Use Grace Day — keep my streak (\(challenge.graceDaysRemaining) left)")
                            .font(.system(size: 14, weight: .semibold, design: .rounded))
                    }
                    .foregroundColor(.centsauraCoral)
                }
                .padding(.horizontal, 32)
            }

            Spacer()

            Button {
                usedGraceDay = false
                withAnimation { phase = .savingsReveal }
            } label: {
                Text("I Accept This").primaryButtonStyle()
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 40)
        }
    }

    // MARK: - Savings Reveal Screen
    var savingsRevealView: some View {
        VStack(spacing: 0) {
            Spacer()

            // Header
            VStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(Color.centsauraGold.opacity(0.12))
                        .frame(width: 100, height: 100)
                    Text("💪")
                        .font(.system(size: 52))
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

            // Amount logging
            if let amount = loggedBypassAmount {
                // Confirmation state
                VStack(spacing: 8) {
                    Text(String(format: "+$%.0f logged", amount))
                        .font(.system(size: 40, weight: .black, design: .rounded))
                        .foregroundStyle(LinearGradient(
                            colors: [Color.centsauraGold, Color.centsauraGoldDeep],
                            startPoint: .topLeading, endPoint: .bottomTrailing
                        ))
                        .goldGlow()

                    if challenge.hourlyWage > 0 {
                        Text(String(format: "%.1f hours of work you kept.", amount / challenge.hourlyWage))
                            .font(.system(size: 14, design: .rounded))
                            .foregroundColor(.centsauraTextSecondary)
                    }
                }
                .padding(.bottom, 16)
            } else {
                // Input state
                VStack(spacing: 14) {
                    Text("How much were you about to spend?")
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                        .foregroundColor(.centsauraTextPrimary)
                    Text("Optional — helps track what you've saved over the challenge.")
                        .font(.system(size: 12, design: .rounded))
                        .foregroundColor(.centsauraTextSecondary)
                        .multilineTextAlignment(.center)

                    // Quick-tap amount grid
                    let amounts: [Double] = [10, 25, 50, 100, 200, 500]
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                        ForEach(amounts, id: \.self) { amt in
                            Button {
                                savingsRevealTimer?.invalidate()
                                loggedBypassAmount = amt
                                challenge.savedAmount += amt
                                challenge.saveSettings()
                                savingsRevealTimer = Timer.scheduledTimer(withTimeInterval: 2.5, repeats: false) { _ in
                                    withAnimation { phase = .emotionTagging }
                                }
                            } label: {
                                Text(String(format: "$%.0f", amt))
                                    .font(.system(size: 16, weight: .bold, design: .rounded))
                                    .foregroundColor(.centsauraGold)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 14)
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

            // Cumulative stats strip — only shows real data
            if challenge.savedAmount > 0 || challenge.currentStreak > 0 {
                HStack(spacing: 0) {
                    if challenge.savedAmount > 0 {
                        savingsStat(
                            value: String(format: "$%.0f", challenge.savedAmount),
                            label: "Total Saved"
                        )
                        if challenge.currentStreak > 0 {
                            Rectangle().fill(Color.centsauraDivider).frame(width: 1, height: 36)
                        }
                    }
                    if challenge.currentStreak > 0 {
                        savingsStat(
                            value: "\(challenge.currentStreak)",
                            label: "Day Streak"
                        )
                    }
                    let vaultSaved = challenge.vaultItems
                        .filter { $0.decision == .dismissed }
                        .reduce(0) { $0 + $1.estimatedCost }
                    if vaultSaved > 0 {
                        Rectangle().fill(Color.centsauraDivider).frame(width: 1, height: 36)
                        savingsStat(
                            value: String(format: "$%.0f", vaultSaved),
                            label: "Vault Saves"
                        )
                    }
                }
                .padding(.vertical, 14)
                .background(Color.centsauraCardBg)
                .cornerRadius(14)
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.centsauraDivider, lineWidth: 1))
                .padding(.horizontal, 24)
            }

            Spacer()

            // Skip / Continue
            Button {
                savingsRevealTimer?.invalidate()
                withAnimation { phase = .emotionTagging }
            } label: {
                Text(loggedBypassAmount != nil ? "Continue" : "Skip").primaryButtonStyle()
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 40)
        }
        .onAppear {
            loggedBypassAmount = nil
            savingsRevealTimer = Timer.scheduledTimer(withTimeInterval: 6.0, repeats: false) { _ in
                withAnimation { phase = .emotionTagging }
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

    // MARK: - Emotion Tagging Screen
    var emotionTaggingView: some View {
        VStack(spacing: 32) {
            Spacer()

            ZStack {
                Circle().fill(Color.centsauraCoral.opacity(0.12)).frame(width: 100, height: 100)
                Image(systemName: "heart.text.square.fill")
                    .font(.system(size: 52))
                    .foregroundColor(.centsauraCoral)
            }

            VStack(spacing: 8) {
                Text("One last thing.")
                    .font(.system(size: 28, weight: .black, design: .rounded))
                    .foregroundColor(.centsauraTextPrimary)
                Text("How do you feel right now?")
                    .font(.system(size: 16, design: .rounded))
                    .foregroundColor(.centsauraTextSecondary)
            }

            HStack(spacing: 12) {
                ForEach(EmotionTag.allCases, id: \.self) { emotion in
                    Button {
                        withAnimation(.spring(response: 0.3)) { selectedEmotion = emotion }
                    } label: {
                        VStack(spacing: 8) {
                            Text(emotion.emoji).font(.system(size: 32))
                            Text(emotion.label)
                                .font(.system(size: 13, weight: .semibold, design: .rounded))
                                .foregroundColor(selectedEmotion == emotion ? .centsauraCoral : .centsauraTextSecondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(selectedEmotion == emotion ? Color.centsauraCoral.opacity(0.1) : Color.centsauraCardBg)
                        .cornerRadius(14)
                        .overlay(
                            RoundedRectangle(cornerRadius: 14)
                                .stroke(selectedEmotion == emotion ? Color.centsauraCoral.opacity(0.4) : Color.centsauraDivider, lineWidth: 1)
                        )
                    }
                }
            }
            .padding(.horizontal, 32)

            Spacer()

            Button {
                let trimmed = journalResponse.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty {
                    challenge.addBypassJournalEntry(response: trimmed, challengeType: challenge.currentChallengeType)
                }
                challenge.recordPunishment(useGraceDay: usedGraceDay)
                challenge.clearPunishmentDeadline()
                challenge.clearPunishmentNotifications()
                dismiss()
            } label: {
                Text("Done").primaryButtonStyle()
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 40)
        }
    }

    // MARK: - Deadline Banner
    var deadlineBanner: some View {
        HStack(spacing: 8) {
            Image(systemName: "timer")
                .font(.system(size: 13, weight: .semibold))
            Text("Complete within")
                .font(.system(size: 13, weight: .semibold, design: .rounded))
            Text(timeString(deadlineTimeRemaining))
                .font(.system(size: 13, weight: .black, design: .monospaced))
            Text("or your streak resets")
                .font(.system(size: 13, weight: .semibold, design: .rounded))
        }
        .foregroundColor(deadlineTimeRemaining < 1800 ? .red : .orange)
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background((deadlineTimeRemaining < 1800 ? Color.red : Color.orange).opacity(0.12))
        .cornerRadius(10)
        .padding(.top, 16)
        .padding(.horizontal, 20)
    }

    // MARK: - Deadline Expired View
    var deadlineExpiredView: some View {
        VStack(spacing: 28) {
            Spacer()
            ZStack {
                Circle().fill(Color.red.opacity(0.12)).frame(width: 120, height: 120)
                Image(systemName: "timer.slash")
                    .font(.system(size: 64))
                    .foregroundColor(.red)
            }
            VStack(spacing: 12) {
                Text("Time's Up.")
                    .font(.system(size: 32, weight: .black, design: .rounded))
                    .foregroundColor(.centsauraTextPrimary)
                Text("You had 3 hours to complete your punishment. You didn't open the app in time. Your streak has been reset.")
                    .font(.system(size: 16, design: .rounded))
                    .foregroundColor(.centsauraTextSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
            }
            Spacer()
            Button { dismiss() } label: {
                Text("Got It").primaryButtonStyle()
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 40)
        }
    }

    // MARK: - Consequence Mirror (replaces hard block dead-end)
    var hardBlockedView: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 24) {
                Spacer().frame(height: 24)

                // Header
                VStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 40))
                        .foregroundColor(.centsauraCoral)
                    Text("Blocked Today.")
                        .font(.system(size: 28, weight: .black, design: .rounded))
                        .foregroundColor(.centsauraTextPrimary)
                    if challenge.hardBlockTimeRemaining > 0 {
                        Text("Access resumes in \(timeString(challenge.hardBlockTimeRemaining))")
                            .font(.system(size: 14, weight: .semibold, design: .monospaced))
                            .foregroundColor(.centsauraTextSecondary)
                    }
                }

                // This week at a glance
                VStack(alignment: .leading, spacing: 12) {
                    Text("THIS WEEK SO FAR")
                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                        .foregroundColor(.centsauraTextSecondary)
                        .kerning(2)

                    consequenceStat(
                        label: "Bypass attempts",
                        value: "\(challenge.weeklyUnlockCount)",
                        barFill: 1.0,
                        color: .centsauraCoral
                    )
                    consequenceStat(
                        label: "Estimated impulse spend",
                        value: String(format: "$%.0f at risk", challenge.estimatedWeeklyImpulseCost),
                        barFill: min(challenge.estimatedWeeklyImpulseCost / 300.0, 1.0),
                        color: .centsauraGold
                    )
                    consequenceStat(
                        label: "Time in challenges",
                        value: "\(challenge.weeklyUnlockCount * 3) min spent",
                        barFill: min(Double(challenge.weeklyUnlockCount) / 10.0, 1.0),
                        color: .centsauraTextSecondary
                    )
                }
                .centsauraCard()
                .padding(.horizontal, 20)

                // 30-day projection
                VStack(alignment: .leading, spacing: 12) {
                    Text("IF THIS CONTINUES 30 DAYS")
                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                        .foregroundColor(.centsauraTextSecondary)
                        .kerning(2)

                    let projectedBypasses = challenge.weeklyUnlockCount * 4
                    let projectedSpend = challenge.estimatedWeeklyImpulseCost * 4
                    let projectedMinutes = projectedBypasses * 3

                    projectionRow(icon: "arrow.up.circle.fill", color: .red,
                                  text: "\(projectedBypasses) total bypasses")
                    projectionRow(icon: "dollarsign.circle.fill", color: .red,
                                  text: String(format: "$%.0f spent on impulse purchases", projectedSpend))
                    projectionRow(icon: "timer", color: .orange,
                                  text: "\(projectedMinutes / 60)h \(projectedMinutes % 60)m doing punishment challenges")
                    projectionRow(icon: "flame.slash", color: .red,
                                  text: "Streak at risk")
                }
                .centsauraCard()
                .padding(.horizontal, 20)

                // If you hold the line
                VStack(alignment: .leading, spacing: 12) {
                    Text("IF YOU HOLD FROM HERE")
                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                        .foregroundColor(.centsauraTextSecondary)
                        .kerning(2)

                    projectionRow(icon: "dollarsign.circle.fill", color: .centsauraGold,
                                  text: String(format: "$%.0f kept", challenge.estimatedWeeklyImpulseCost * 4))
                    projectionRow(icon: "flame.fill", color: .centsauraCoral,
                                  text: "Streak preserved — day \(challenge.currentDay) of 30")
                    projectionRow(icon: "brain.head.profile", color: .centsauraGold,
                                  text: "Habit loop weakening — day 21 is the turning point")
                }
                .centsauraCard()
                .padding(.horizontal, 20)

                Button {
                    let content = UNMutableNotificationContent()
                    content.title = "Block Lifted"
                    content.body = "Your hard block has expired. You can access Centsaura again."
                    content.sound = .default
                    let trigger = UNTimeIntervalNotificationTrigger(
                        timeInterval: max(challenge.hardBlockTimeRemaining, 60),
                        repeats: false
                    )
                    let request = UNNotificationRequest(
                        identifier: "hard_block_lifted",
                        content: content,
                        trigger: trigger
                    )
                    UNUserNotificationCenter.current().add(request, withCompletionHandler: nil)
                } label: {
                    Text("Remind me when block lifts")
                        .ghostButtonStyle()
                }
                .padding(.horizontal, 24)

                Button { dismiss() } label: {
                    Text("Got It").primaryButtonStyle()
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 40)
            }
        }
    }

    @ViewBuilder
    private func consequenceStat(label: String, value: String, barFill: Double, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(label)
                    .font(.system(size: 13, design: .rounded))
                    .foregroundColor(.centsauraTextSecondary)
                Spacer()
                Text(value)
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundColor(.centsauraTextPrimary)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 3).fill(Color.centsauraDivider).frame(height: 4)
                    RoundedRectangle(cornerRadius: 3).fill(color)
                        .frame(width: geo.size.width * CGFloat(barFill), height: 4)
                }
            }
            .frame(height: 4)
        }
    }

    @ViewBuilder
    private func projectionRow(icon: String, color: Color, text: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 16))
                .foregroundColor(color)
                .frame(width: 22)
            Text(text)
                .font(.system(size: 14, design: .rounded))
                .foregroundColor(.centsauraTextPrimary)
        }
    }

    // MARK: - Helpers

    var challengeDescription: String {
        if challenge.weeklyUnlockCount == 0 {
            return "\(totalBreathCycles) Breathing Cycle\(totalBreathCycles > 1 ? "s" : "") (4-4-4)"
        }
        switch challenge.currentChallengeType {
        case .pushups:    return "\(challenge.repsRequired) Push-Ups"
        case .situps:     return "\(challenge.repsRequired) Sit-Ups"
        case .squats:     return "\(challenge.repsRequired) Squats"
        case .wallSit:    return "60 Second Wall Sit"
        case .typing:     return "Typing Challenge"
        case .unscramble: return "Word Unscramble"
        }
    }

    func beginChallenge() {
        if challenge.weeklyUnlockCount == 0 {
            withAnimation { phase = .breathing }
            return
        }
        switch challenge.currentChallengeType {
        case .pushups, .situps, .squats:
            startCountdown()
        case .wallSit:
            startWallSit()
        case .typing:
            withAnimation { phase = .typing }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { isTypingFocused = true }
        case .unscramble:
            withAnimation { phase = .unscrambling }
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

    func startWallSit() {
        wallSitTimeRemaining = 60
        withAnimation { phase = .wallSitting }
        wallSitTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { timer in
            if wallSitTimeRemaining > 0 {
                wallSitTimeRemaining -= 1
            } else {
                timer.invalidate()
                withAnimation { phase = .punishmentComplete }
            }
        }
    }

    func handleTypingInput(_ newValue: String) {
        let now = Date()
        let elapsed = now.timeIntervalSince(lastKeystroke)
        if newValue.count > typedText.count {
            if elapsed < keystrokeDelay {
                isTypingLocked = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                    typedText = String(newValue.dropLast())
                    isTypingLocked = false
                }
                return
            }
        }
        lastKeystroke = now
        if newValue == targetPhrase {
            withAnimation { phase = .punishmentComplete }
        }
        if newValue.count > targetPhrase.count {
            typedText = String(newValue.prefix(targetPhrase.count))
        }
    }

    func checkUnscramble() {
        if unscrambleInput.uppercased().trimmingCharacters(in: .whitespaces) == currentWord.answer {
            withAnimation { phase = .punishmentComplete }
        } else {
            unscrambleWrong = true
            unscrambleAttempts += 1
            unscrambleInput = ""
            if unscrambleAttempts >= 3 {
                currentWord = MoneyWords.random()
                unscrambleAttempts = 0
                unscrambleWrong = false
            }
        }
    }

    func startDeadlineCountdown() {
        deadlineTimeRemaining = challenge.punishmentTimeRemaining
        guard deadlineTimeRemaining > 0 else { return }
        deadlineTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { _ in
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

    // MARK: - Pose Session

    func startPoseSession() {
        repCount = 0
        repFeedback = "Get in position..."
        repIntensity = 0
        let counter = BodyPoseRepCounter(
            exercise: challenge.currentChallengeType,
            targetReps: challenge.repsRequired,
            onUpdate: { count, feedback, depth in
                self.repCount = count
                self.repFeedback = feedback
                self.repIntensity = depth
            },
            onComplete: {
                withAnimation { self.phase = .punishmentComplete }
            }
        )
        poseCounter = counter
        isCounterReady = true
        counter.start()
    }
}
