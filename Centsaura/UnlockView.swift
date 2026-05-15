import SwiftUI
import CoreMotion
import AVFoundation
import Vision

// MARK: - Unlock View (Boss Battle Mode)
// Random challenge assigned each attempt — dramatic punishment, not a reward

struct UnlockView: View {
    @EnvironmentObject var challenge: ChallengeManager
    @Environment(\.dismiss) var dismiss
    @State private var bossEntryPulse = false
    @State private var bossGlowPhase: CGFloat = 0

    @State private var repCounter = RepCounterViewModel()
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
    let targetPhrase = "I don't need this. I already have enough. This happens over and over again"

    // Unscramble
    @State private var currentWord = MoneyWords.random()
    @State private var unscrambleInput: String = ""
    @State private var unscrambleWrong = false
    @State private var unscrambleAttempts = 0

    // Journal prompt
    @State private var journalResponse: String = ""

    // Grace day + emotion tag
    @State private var usedGraceDay = false
    @State private var selectedEmotion: EmotionTag? = nil

    // Anti-cheat
    @State private var antiCheatAlert: String? = nil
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
        case instructions
        case countdown
        case exercising
        case wallSitting
        case typing
        case unscrambling
        case breathing
        case punishmentComplete
        case emotionTagging
        case hardBlocked
        case deadlineExpired
    }

    var body: some View {
        ZStack {
            // Boss battle dark background with moving gradient
            Color(hex: "050505").ignoresSafeArea()

            // Animated orange menacing glow
            Circle()
                .fill(Color(hex: "FF7A00").opacity(bossEntryPulse ? 0.08 : 0.03))
                .frame(width: 400, height: 400)
                .blur(radius: 80)
                .offset(y: -100)
                .ignoresSafeArea()

            // Bottom danger glow
            Circle()
                .fill(Color(hex: "CC5500").opacity(bossEntryPulse ? 0.06 : 0.02))
                .frame(width: 300, height: 300)
                .blur(radius: 60)
                .offset(x: -50, y: 200)
                .ignoresSafeArea()

            if challenge.isHardBlocked {
                hardBlockedView
            } else {
                switch phase {
                case .goalReminder:        goalReminderView
                case .goalConfirmation:    goalConfirmationView
                case .mandatoryReflection: mandatoryReflectionView
                case .journalPrompt:       journalPromptView
                case .instructions:        instructionsView
                case .countdown:           countdownView
                case .exercising:          exercisingView
                case .wallSitting:         wallSitView
                case .typing:              typingView
                case .unscrambling:        unscrambleView
                case .breathing:           breathingView
                case .punishmentComplete:  punishmentCompleteView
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
            SoundManager.shared.heavyImpact()
            withAnimation(.easeInOut(duration: 2.0).repeatForever(autoreverses: true)) {
                bossEntryPulse = true
            }
            challenge.recordBypassAttempt()
            let daily = challenge.dailyBypassCount
            repCounter.exerciseType = challenge.currentChallengeType
            repCounter.targetReps = challenge.repsRequired
            repCounter.onUpdate = { count, feedback, intensity in
                repCount = count
                repFeedback = feedback
                repIntensity = intensity
                SoundManager.shared.repCounted()
            }
            repCounter.onFaceAlert = { message in
                antiCheatAlert = message
            }
            repCounter.onComplete = {
                SoundManager.shared.successChime()
                withAnimation { phase = .punishmentComplete }
            }
            currentWord = MoneyWords.random()
            startDeadlineCountdown()
            if daily == 2 {
                withAnimation { phase = .goalConfirmation }
            } else if daily >= 3 {
                withAnimation { phase = .mandatoryReflection }
            }
        }
        .onDisappear {
            repCounter.stopSession()
            countdownTimer?.invalidate()
            wallSitTimer?.invalidate()
            breathTimer?.invalidate()
            deadlineTimer?.invalidate()
        }
    }

    // MARK: - Goal Reminder Screen (Boss Battle Entrance)
    var goalReminderView: some View {
        VStack(spacing: 32) {
            Spacer()

            // Boss icon
            ZStack {
                Circle()
                    .fill(Color.centsauraCoral.opacity(0.12))
                    .frame(width: 100, height: 100)
                    .scaleEffect(bossEntryPulse ? 1.15 : 1.0)
                Circle()
                    .fill(Color.centsauraCoral.opacity(0.06))
                    .frame(width: 140, height: 140)
                    .blur(radius: 15)
                    .scaleEffect(bossEntryPulse ? 1.2 : 0.9)
                Image(systemName: "exclamationmark.shield.fill")
                    .font(.system(size: 44, weight: .bold))
                    .foregroundColor(.centsauraCoral)
            }

            VStack(spacing: 8) {
                Text("BOSS BATTLE")
                    .font(.system(size: 11, weight: .black, design: .rounded))
                    .foregroundColor(.centsauraCoral)
                    .kerning(4)
                Text("Your goal.")
                    .font(.system(size: 22, weight: .black, design: .rounded))
                    .foregroundColor(.centsauraTextSecondary)
            }

            VStack(spacing: 12) {
                if challenge.userGoal.isEmpty {
                    Text("No goal set. Go back and set one.")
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
            .padding(.vertical, 28)
            .background(
                RoundedRectangle(cornerRadius: 24)
                    .fill(Color.centsauraCoral.opacity(0.06))
                    .overlay(
                        RoundedRectangle(cornerRadius: 24)
                            .stroke(Color.centsauraCoral.opacity(0.2), lineWidth: 1)
                    )
            )
            .padding(.horizontal, 24)

            Text("Remember why you started.")
                .font(.system(size: 16, weight: .medium, design: .rounded))
                .foregroundColor(.centsauraTextSecondary)

            Spacer()

            Button {
                SoundManager.shared.impact()
                withAnimation(.spring()) { phase = .journalPrompt }
            } label: {
                Text("Face the Challenge").primaryButtonStyle()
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
                withAnimation { phase = .instructions }
            } label: {
                Text(journalResponse.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Skip" : "Continue")
                    .primaryButtonStyle()
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 40)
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

            CentsauraSphere(size: 70)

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



            // Motion sensor instruction if needed
            if challenge.weeklyUnlockCount > 0 && challenge.currentChallengeType.usesMotion {
                VStack(spacing: 8) {
                    HStack(spacing: 8) {
                        Image(systemName: "waveform.path").foregroundColor(.centsauraCoral)
                        Text("Phone Placement")
                            .font(.system(size: 14, weight: .semibold, design: .rounded))
                            .foregroundColor(.centsauraTextPrimary)
                    }
                    Text(challenge.currentChallengeType.setupInstruction)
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

    // MARK: - Breathing Challenge bro eion echavez is so gay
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

    // MARK: - Exercising (motion-sensor reps)
    var exercisingView: some View {
        VStack(spacing: 28) {
            Spacer()

            ZStack {
                // Background ring
                Circle()
                    .stroke(Color.centsauraCoral.opacity(0.15), lineWidth: 14)
                    .frame(width: 220, height: 220)

                // Progress ring
                Circle()
                    .trim(from: 0, to: CGFloat(repCount) / CGFloat(max(challenge.repsRequired, 1)))
                    .stroke(Color.centsauraCoral, style: StrokeStyle(lineWidth: 14, lineCap: .round))
                    .frame(width: 220, height: 220)
                    .rotationEffect(.degrees(-90))
                    .animation(.easeOut(duration: 0.3), value: repCount)

                // Pulsing inner fill — reacts to motion intensity
                Circle()
                    .fill(Color.centsauraCoral.opacity(0.06 + repIntensity * 0.18))
                    .frame(width: 178, height: 178)
                    .scaleEffect(0.88 + repIntensity * 0.18)
                    .animation(.easeOut(duration: 0.08), value: repIntensity)

                VStack(spacing: 4) {
                    Text("\(repCount)")
                        .font(.system(size: 72, weight: .black, design: .rounded))
                        .foregroundColor(.centsauraCoral)
                        .coralGlow()
                    Text("of \(challenge.repsRequired)")
                        .font(.system(size: 14, design: .rounded))
                        .foregroundColor(.centsauraTextSecondary)
                }
            }

            Text(challenge.currentChallengeType.displayName.uppercased())
                .font(.system(size: 15, weight: .black, design: .rounded))
                .foregroundColor(.centsauraTextPrimary)
                .kerning(5)

            Text(antiCheatAlert ?? repFeedback)
                .font(.system(size: 16, weight: .medium, design: .rounded))
                .foregroundColor(antiCheatAlert != nil ? .red : .centsauraTextSecondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
                .animation(.easeInOut(duration: 0.2), value: repFeedback)

            Spacer()
        }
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
                .onChange(of: typedText) { newValue in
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
                    withAnimation { phase = .emotionTagging }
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
                withAnimation { phase = .emotionTagging }
            } label: {
                Text("I Accept This").primaryButtonStyle()
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 40)
        }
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

    // MARK: - Hard Blocked
    var hardBlockedView: some View {
        VStack(spacing: 28) {
            Spacer()
            ZStack {
                Circle().fill(Color.red.opacity(0.12)).frame(width: 120, height: 120)
                Image(systemName: "xmark.shield.fill").font(.system(size: 64)).foregroundColor(.red)
            }
            VStack(spacing: 12) {
                Text("Blocked for Today.")
                    .font(.system(size: 28, weight: .black, design: .rounded))
                    .foregroundColor(.centsauraTextPrimary)
                Text("You've reached your bypass limit for this week. Access will resume tomorrow.")
                    .font(.system(size: 16, design: .rounded))
                    .foregroundColor(.centsauraTextSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
                if challenge.hardBlockTimeRemaining > 0 {
                    Text(timeString(challenge.hardBlockTimeRemaining))
                        .font(.system(size: 48, weight: .black, design: .rounded))
                        .foregroundColor(.red)
                        .padding(.top, 8)
                    Text("remaining")
                        .font(.system(size: 14, design: .rounded))
                        .foregroundColor(.centsauraTextSecondary)
                }
            }
            Spacer()
            Button { dismiss() } label: {
                Text("Go Back").primaryButtonStyle()
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 40)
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
        SoundManager.shared.countdownTick()
        countdownTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { timer in
            if countdown > 0 {
                countdown -= 1
                SoundManager.shared.countdownTick()
            } else {
                timer.invalidate()
                SoundManager.shared.challengeAccepted()
                repCounter.exerciseType = challenge.currentChallengeType
                repCounter.startSession()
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
}

// MARK: - Rep Counter ViewModel (CoreMotion)
// Plain NSObject — no Combine/Observable needed.
// Fires onUpdate(repCount, feedback, intensity) on every state change so the view
// can keep its @State vars in sync.
class RepCounterViewModel: NSObject {
    var exerciseType: ChallengeType = .pushups
    var targetReps: Int = 10
    var onComplete: (() -> Void)?
    var onUpdate: ((Int, String, Double) -> Void)?
    var onFaceAlert: ((String?) -> Void)?

    private var repCount: Int = 0
    private var formFeedback: String = "Get ready..."
    private var motionIntensity: Double = 0

    private let motionManager = CMMotionManager()
    private var isInDownPosition = false
    private var lastRepTime: Date = .distantPast
    private let repCooldown: TimeInterval = 1.8

    private var captureSession: AVCaptureSession?
    private let visionQueue = DispatchQueue(label: "vision.queue")
    private var faceAbsent = false
    private var lastFaceTime: Date = Date()
    private var poseConfident = true

    private func notify(feedback: String? = nil, intensity: Double? = nil) {
        if let feedback { formFeedback = feedback }
        if let intensity { motionIntensity = intensity }
        onUpdate?(repCount, formFeedback, motionIntensity)
    }

    func startSession() {
        repCount = 0
        isInDownPosition = false
        faceAbsent = false
        lastFaceTime = Date()
        poseConfident = true
        guard motionManager.isDeviceMotionAvailable else {
            notify(feedback: "Motion sensor unavailable")
            return
        }
        motionManager.deviceMotionUpdateInterval = 1.0 / 30.0
        motionManager.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
            guard let self, let motion else { return }
            self.process(motion)
        }
        notify(feedback: phoneSetupHint)
        startCamera()
    }

    func stopSession() {
        motionManager.stopDeviceMotionUpdates()
        captureSession?.stopRunning()
        captureSession = nil
    }

    private func startCamera() {
        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front) else { return }
        guard let input = try? AVCaptureDeviceInput(device: device) else { return }
        let session = AVCaptureSession()
        session.sessionPreset = .low
        guard session.canAddInput(input) else { return }
        session.addInput(input)
        let output = AVCaptureVideoDataOutput()
        output.setSampleBufferDelegate(self, queue: visionQueue)
        guard session.canAddOutput(output) else { return }
        session.addOutput(output)
        captureSession = session
        DispatchQueue.global(qos: .userInitiated).async { session.startRunning() }
    }

    private var phoneSetupHint: String {
        switch exerciseType {
        case .pushups: return "Place phone flat on your lower back"
        case .situps:  return "Lay flat — phone resting on your chest"
        case .squats:  return "Hold phone at chest or in a pocket"
        default:       return "Begin..."
        }
    }

    private func process(_ motion: CMDeviceMotion) {
        switch exerciseType {
        case .pushups: processByAccel(motion, downMax: 0.12, upMin: 0.55)
        case .situps:  processSitup(motion)
        case .squats:  processByAccel(motion, downMax: 0.15, upMin: 0.65)
        default:       break
        }
    }

    // Acceleration-peak rep counting (push-ups & squats).
    // Down = stable at the bottom; Up = the push/stand creates a magnitude spike.
    private func processByAccel(_ motion: CMDeviceMotion, downMax: Double, upMin: Double) {
        let a = motion.userAcceleration
        let mag = sqrt(a.x*a.x + a.y*a.y + a.z*a.z)
        let newIntensity = min(mag / upMin, 1.0)

        if !isInDownPosition, mag < downMax {
            isInDownPosition = true
            notify(feedback: "Down ↓", intensity: newIntensity)
        } else if isInDownPosition, mag > upMin {
            guard Date().timeIntervalSince(lastRepTime) > repCooldown else {
                notify(feedback: "Too fast — controlled reps only")
                return
            }
            isInDownPosition = false
            lastRepTime = Date()
            notify(intensity: newIntensity)
            countRep()
        } else {
            notify(intensity: newIntensity)
        }
    }

    // Gravity-tilt rep counting for sit-ups.
    // Phone on chest face-up: gravity.z ≈ -1 lying flat, ≈ 0 when sitting upright.
    private func processSitup(_ motion: CMDeviceMotion) {
        let gz = motion.gravity.z
        let newIntensity = max(0, min(1, 1.0 + gz))

        if !isInDownPosition, gz < -0.65 {
            isInDownPosition = true
            notify(feedback: "Down ↓", intensity: newIntensity)
        } else if isInDownPosition, gz > -0.20 {
            guard Date().timeIntervalSince(lastRepTime) > repCooldown else {
                notify(feedback: "Too fast — controlled reps only")
                return
            }
            isInDownPosition = false
            lastRepTime = Date()
            notify(intensity: newIntensity)
            countRep()
        } else {
            notify(intensity: newIntensity)
        }
    }

    private func countRep() {
        if faceAbsent {
            onFaceAlert?("Face not detected — stay in frame")
            return
        }
        if !poseConfident {
            notify(feedback: "Keep phone in view — checking form")
            return
        }
        repCount += 1
        if repCount >= targetReps {
            notify(feedback: "Done!")
            stopSession()
            onComplete?()
        } else {
            notify(feedback: "\(repCount) / \(targetReps) — keep going")
        }
    }
}

// MARK: - Camera delegate for face + pose anti-cheat
extension RepCounterViewModel: AVCaptureVideoDataOutputSampleBufferDelegate {
    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }

        let faceRequest = VNDetectFaceRectanglesRequest { [weak self] req, _ in
            guard let self else { return }
            let faceFound = !(req.results as? [VNFaceObservation] ?? []).isEmpty
            DispatchQueue.main.async {
                if faceFound {
                    self.lastFaceTime = Date()
                    if self.faceAbsent {
                        self.faceAbsent = false
                        self.onFaceAlert?(nil)
                    }
                } else if Date().timeIntervalSince(self.lastFaceTime) > 1.0 {
                    if !self.faceAbsent {
                        self.faceAbsent = true
                        self.onFaceAlert?("Face not detected — stay in frame")
                    }
                }
            }
        }

        let poseRequest = VNDetectHumanBodyPoseRequest { [weak self] req, _ in
            guard let self else { return }
            guard let obs = (req.results as? [VNHumanBodyPoseObservation])?.first else {
                DispatchQueue.main.async { self.poseConfident = false }
                return
            }
            let joints: [VNHumanBodyPoseObservation.JointName] = [
                .leftShoulder, .rightShoulder, .leftElbow, .rightElbow, .leftWrist, .rightWrist
            ]
            let allConfident = joints.allSatisfy { joint in
                (try? obs.recognizedPoint(joint))?.confidence ?? 0 >= 0.6
            }
            DispatchQueue.main.async { self.poseConfident = allConfident }
        }

        let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, options: [:])
        try? handler.perform([faceRequest, poseRequest])
    }
}
