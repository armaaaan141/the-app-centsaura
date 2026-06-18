import SwiftUI

// MARK: - ReflectionGateView
//
// The V1 differentiator: shown when the user taps "Tell me why" on the shield.
// Re-presents the Cost Receipt, then offers exactly two paths back into the
// app, both costed: write a real reflection (>=15 chars) and proceed, or skip
// writing and pay in push-ups instead, scaled to how many times the shield
// has already been hit today.
//
// Every exit writes a complete CostEvent (App Group + Supabase) — the training
// flywheel must never miss a path.

struct ReflectionGateView: View {

    @EnvironmentObject var challenge: ChallengeManager
    @EnvironmentObject var blocking: BlockingManager
    @Environment(\.dismiss) private var dismiss

    /// Invoked when the user picks the push-up exchange instead of writing.
    /// The host presents the push-up challenge sheet with the given rep count
    /// and grants the active app's timed unlock on completion.
    var onDoPushups: (Int, Data?) -> Void

    @State private var reflection: String = ""
    @State private var selectedReason: ImpulseReason? = nil
    @FocusState private var fieldFocused: Bool

    private let store = CostReceiptStore()

    // MARK: - Derived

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

    private var receipt: String {
        let counts = store.counts(forKey: tokenKey)
        return store.receiptText(forKey: tokenKey, todayCount: counts.today, weekCount: counts.week)
    }

    private var trimmedReflection: String {
        reflection.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Lightest anti-gaming check, not a wall: >=15 chars and not a single
    /// repeated character ("aaaaaaaaaaaaaaa").
    private var reflectionValid: Bool {
        let t = trimmedReflection
        guard t.count >= 15 else { return false }
        let distinct = Set(t.filter { !$0.isWhitespace })
        return distinct.count > 1
    }

    // MARK: - Body

    var body: some View {
        ZStack {
            Color.centsauraBackground.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    header
                    receiptCard
                    reasonPicker
                    reflectionField
                    choices
                }
                .padding(20)
                .padding(.bottom, 40)
            }
        }
        .preferredColorScheme(.dark)
        .onAppear { fieldFocused = true }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("What happened?")
                .font(.system(size: 26, weight: .bold, design: .rounded))
                .foregroundColor(.centsauraTextPrimary)
            Text("You just tried to open something blocked. Tell yourself why before you decide.")
                .font(.system(size: 15, design: .rounded))
                .foregroundColor(.centsauraTextSecondary)
        }
        .padding(.top, 12)
    }

    private var receiptCard: some View {
        Text(receipt)
            .font(.system(size: 18, weight: .semibold, design: .rounded))
            .foregroundColor(.centsauraTextPrimary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(18)
            .background(Color.centsauraCardElevated)
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(Color.centsauraCoral.opacity(0.4), lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    // Impulse-reason dropdown. Capture happens here (not on the shield — App
    // Review 2.5.1 forbids custom input on the shield). Feeds the weekly report's
    // "top impulse reason." Optional, so the encouraged path stays friction-free.
    private var reasonPicker: some View {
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
                .padding(.horizontal, 14)
                .padding(.vertical, 13)
                .background(Color.centsauraCardBg)
                .overlay(
                    RoundedRectangle(cornerRadius: 14)
                        .stroke(Color.centsauraDivider, lineWidth: 1)
                )
                .clipShape(RoundedRectangle(cornerRadius: 14))
            }
        }
    }

    private var reflectionField: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Why did you do this?")
                .font(.system(size: 16, weight: .semibold, design: .rounded))
                .foregroundColor(.centsauraTextPrimary)
            Text("No judgment, just say it to yourself.")
                .font(.system(size: 13, design: .rounded))
                .foregroundColor(.centsauraTextSecondary)

            ZStack(alignment: .topLeading) {
                if reflection.isEmpty {
                    Text("Be honest. What happened right before this?")
                        .font(.system(size: 15, design: .rounded))
                        .foregroundColor(.centsauraTextSecondary.opacity(0.6))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 14)
                }
                TextEditor(text: $reflection)
                    .focused($fieldFocused)
                    .font(.system(size: 15, design: .rounded))
                    .foregroundColor(.centsauraTextPrimary)
                    .scrollContentBackground(.hidden)
                    .padding(8)
                    .frame(minHeight: 110)
            }
            .background(Color.centsauraCardBg)
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .stroke(Color.centsauraDivider, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 14))

            if !trimmedReflection.isEmpty && !reflectionValid {
                Text("A few more words — be real with yourself.")
                    .font(.system(size: 12, design: .rounded))
                    .foregroundColor(.centsauraCoral.opacity(0.9))
            }
        }
    }

    private var choices: some View {
        VStack(spacing: 12) {
            // Pay with a real reflection.
            Button {
                guard reflectionValid else { return }
                blocking.grantTimedUnlock(tokenData: activeTokenData, minutes: 10)
                resolve(outcome: .proceeded, unlockSeconds: 600)
            } label: {
                Text("Proceed for 10 minutes")
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(reflectionValid ? Color.centsauraCoral : Color.centsauraCoral.opacity(0.4))
                    .clipShape(RoundedRectangle(cornerRadius: 16))
            }
            .disabled(!reflectionValid)

            // Pay with push-ups instead — no writing required, reps scale with
            // how many times the shield has already been hit today.
            Button {
                let reps = challenge.dailyExchangeRepsRequired
                let token = activeTokenData
                resolve(outcome: .didPushups, unlockSeconds: 0)
                onDoPushups(reps, token)
            } label: {
                Text("Do \(challenge.dailyExchangeRepsRequired) push-ups instead, get 10 minutes")
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundColor(.centsauraTextSecondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .overlay(
                        RoundedRectangle(cornerRadius: 16)
                            .stroke(Color.centsauraDivider, lineWidth: 1)
                    )
            }
        }
        .padding(.top, 4)
    }

    // MARK: - Resolve

    private func resolve(outcome: CostOutcome, unlockSeconds: Int) {
        let counts = store.counts(forKey: tokenKey)
        let reflectionText = trimmedReflection.isEmpty ? nil : trimmedReflection
        store.appendEvent(CostEvent(
            id: UUID().uuidString,
            occurredAt: Date(),
            tokenKey: tokenKey,
            shieldShownCount: counts.today,
            reflectionText: reflectionText,
            outcome: outcome.rawValue,
            unlockDurationGranted: unlockSeconds,
            reason: selectedReason?.rawValue,
            source: activeSource
        ))

        // Clear the gate handoff so it doesn't re-present.
        let defaults = UserDefaults(suiteName: CostReceiptKeys.suite)
        defaults?.set(false, forKey: CostReceiptKeys.reflectionPending)
        defaults?.removeObject(forKey: CostReceiptKeys.activeToken)
        defaults?.removeObject(forKey: CostReceiptKeys.activeSource)
        defaults?.synchronize()

        if outcome != .proceeded {
            // Keep the block enforced (proceeded already opened a window).
            blocking.enforceBlockState()
        }

        ShieldEventSync.shared.archivePendingCostEvents()
        dismiss()
    }
}
