import SwiftUI

// MARK: - Day 31 Transition View
// Shown once after the challenge completion screen is dismissed.
// The user decides what comes next: graduate, maintain, or restart.

struct Day31TransitionView: View {
    @EnvironmentObject var challenge: ChallengeManager
    @EnvironmentObject var blocking: BlockingManager
    @Environment(\.dismiss) private var dismiss

    @State private var selected: Transition? = nil

    enum Transition: String {
        case graduate    = "graduate"
        case maintenance = "maintenance"
        case newChallenge = "newChallenge"
    }

    var body: some View {
        ZStack {
            Color.centsauraBackground.ignoresSafeArea()
            Circle()
                .fill(Color.centsauraCoral.opacity(0.09))
                .frame(width: 220, height: 220)
                .blur(radius: 52)
                .offset(y: -80)
                .ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 28) {

                    // MARK: Header
                    VStack(spacing: 10) {
                        Text("30 Days.")
                            .font(.system(size: 48, weight: .black, design: .rounded))
                            .foregroundColor(.centsauraCoral)
                            .coralGlow()
                            .padding(.top, 60)
                        Text("You actually did it.")
                            .font(.system(size: 22, weight: .bold, design: .rounded))
                            .foregroundColor(.centsauraTextPrimary)
                        Text("Now choose what comes next.")
                            .font(.system(size: 16, design: .rounded))
                            .foregroundColor(.centsauraTextSecondary)
                    }

                    // MARK: Stats Recap
                    VStack(alignment: .leading, spacing: 10) {
                        Text("YOUR 30-DAY RECAP")
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundColor(.centsauraTextSecondary)
                            .kerning(2)
                            .padding(.horizontal, 4)

                        VStack(spacing: 0) {
                            recapRow(label: "Total clean days",      value: "\(challenge.totalDaysCompleted)")
                            Divider().background(Color.centsauraDivider)
                            recapRow(label: "Longest streak",        value: "\(challenge.longestStreak) days")
                            Divider().background(Color.centsauraDivider)
                            recapRow(label: "Bypass attempts",       value: "\(challenge.bypassCount)")
                            Divider().background(Color.centsauraDivider)
                            recapRow(label: "Aura level reached",    value: "Level \(challenge.auraLevel)")
                            Divider().background(Color.centsauraDivider)
                            recapRow(label: "Vault items dismissed", value: "\(challenge.vaultItems.filter { $0.decision == .dismissed }.count)")
                        }
                        .background(Color.centsauraCardBg)
                        .cornerRadius(16)
                        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.centsauraDivider, lineWidth: 1))
                    }
                    .padding(.horizontal, 20)

                    // MARK: Options
                    VStack(alignment: .leading, spacing: 10) {
                        Text("WHAT'S NEXT FOR YOU?")
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundColor(.centsauraTextSecondary)
                            .kerning(2)
                            .padding(.horizontal, 4)

                        transitionCard(
                            option: .graduate,
                            icon: "graduationcap.fill",
                            title: "I've graduated",
                            description: "Remove all blocks. You've proven you can stop. Apps are unblocked — the habit is built.",
                            tag: "Unblocks everything"
                        )
                        transitionCard(
                            option: .maintenance,
                            icon: "shield.lefthalf.filled",
                            title: "Keep apps blocked",
                            description: "Stay in maintenance mode. Blocks remain, punishment friction is reduced. You're protecting progress.",
                            tag: "Keeps blocks active"
                        )
                        transitionCard(
                            option: .newChallenge,
                            icon: "arrow.counterclockwise.circle.fill",
                            title: "New 30-day challenge",
                            description: "Reset all stats and start fresh. Full blocks, full friction. A clean slate.",
                            tag: "Resets everything"
                        )
                    }
                    .padding(.horizontal, 20)

                    // Confirm button
                    Button {
                        applyTransition()
                    } label: {
                        Text(confirmLabel)
                            .primaryButtonStyle()
                            .opacity(selected == nil ? 0.4 : 1.0)
                    }
                    .disabled(selected == nil)
                    .padding(.horizontal, 20)
                    .padding(.bottom, 60)
                }
            }
        }
    }

    // MARK: - Transition Logic

    private func applyTransition() {
        guard let choice = selected else { return }
        switch choice {
        case .graduate:
            blocking.removeBlock()
            challenge.day31Shown = true
            challenge.challengeActive = false
            challenge.saveSettings()
        case .maintenance:
            challenge.day31Shown = true
            challenge.saveSettings()
        case .newChallenge:
            blocking.removeBlock()
            challenge.resetChallenge()
        }
        dismiss()
    }

    private var confirmLabel: String {
        switch selected {
        case .graduate:     return "Remove Blocks & Graduate"
        case .maintenance:  return "Stay in Maintenance Mode"
        case .newChallenge: return "Start a New Challenge"
        case nil:           return "Choose an option above"
        }
    }

    // MARK: - Sub-views

    private func transitionCard(option: Transition, icon: String, title: String, description: String, tag: String) -> some View {
        Button { withAnimation(.spring(response: 0.3)) { selected = option } } label: {
            HStack(alignment: .top, spacing: 14) {
                ZStack {
                    Circle()
                        .fill(selected == option ? Color.centsauraCoral.opacity(0.18) : Color.centsauraDivider.opacity(0.5))
                        .frame(width: 46, height: 46)
                    Image(systemName: icon)
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundColor(selected == option ? .centsauraCoral : .centsauraTextSecondary)
                }
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        Text(title)
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundColor(selected == option ? .centsauraTextPrimary : .centsauraTextSecondary)
                        Text(tag)
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .foregroundColor(selected == option ? .centsauraCoral : .centsauraTextSecondary.opacity(0.5))
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background((selected == option ? Color.centsauraCoral : Color.centsauraTextSecondary).opacity(0.1))
                            .cornerRadius(4)
                    }
                    Text(description)
                        .font(.system(size: 13, design: .rounded))
                        .foregroundColor(.centsauraTextSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                Image(systemName: selected == option ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 22))
                    .foregroundColor(selected == option ? .centsauraCoral : .centsauraDivider)
            }
            .padding(16)
            .background(Color.centsauraCardBg)
            .cornerRadius(16)
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(selected == option ? Color.centsauraCoral.opacity(0.45) : Color.centsauraDivider, lineWidth: 1.5)
            )
            .shadow(color: selected == option ? Color.centsauraCoral.opacity(0.1) : .clear, radius: 8, x: 0, y: 3)
        }
        .buttonStyle(.plain)
    }

    private func recapRow(label: String, value: String) -> some View {
        HStack {
            Text(label)
                .font(.system(size: 14, design: .rounded))
                .foregroundColor(.centsauraTextPrimary)
            Spacer()
            Text(value)
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .foregroundColor(.centsauraCoral)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
    }
}
