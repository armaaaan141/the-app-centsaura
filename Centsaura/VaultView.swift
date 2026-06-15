import SwiftUI

// MARK: - VaultView

struct VaultView: View {
    @EnvironmentObject var challenge: ChallengeManager
    @State private var showAddItem = false
    @State private var selectedItem: VaultItem? = nil
    @State private var now = Date()

    private var pendingDecision: [VaultItem] { challenge.vaultItems.filter { $0.isUnlocked && $0.decision == nil } }
    private var locked: [VaultItem]           { challenge.vaultItems.filter { !$0.isUnlocked } }
    private var decided: [VaultItem]          { challenge.vaultItems.filter { $0.decision != nil } }

    var body: some View {
        ZStack {
            Color.centsauraBackground.ignoresSafeArea()

            // Ambient glow
            Circle()
                .fill(Color.centsauraCoral.opacity(0.06))
                .frame(width: 200, height: 200)
                .blur(radius: 50)
                .offset(x: -80, y: 80)
                .ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 18) {

                    // MARK: Header
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("IMPULSE VAULT")
                                .font(.system(size: 10, weight: .semibold, design: .rounded))
                                .foregroundColor(.centsauraTextSecondary)
                                .kerning(2.5)
                            Text("48-hour pause")
                                .font(.system(size: 26, weight: .black, design: .rounded))
                                .foregroundColor(.centsauraTextPrimary)
                        }
                        Spacer()
                        ZStack {
                            Circle()
                                .fill(Color.centsauraCardBg)
                                .frame(width: 44, height: 44)
                                .overlay(Circle().stroke(Color.centsauraDivider, lineWidth: 1))
                            Image(systemName: "vault.fill")
                                .font(.system(size: 18, weight: .bold))
                                .foregroundColor(.centsauraCoral)
                        }
                        .coralGlow()
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 20)

                    // MARK: Info
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: "info.circle.fill")
                            .font(.system(size: 18))
                            .foregroundColor(.centsauraCoral.opacity(0.65))
                            .padding(.top, 1)
                        Text("When you feel the urge to buy something, add it here. After 48 hours you can decide to buy or dismiss it. Most vault items never get bought.")
                            .font(.system(size: 13, design: .rounded))
                            .foregroundColor(.centsauraTextSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .lineSpacing(2)
                    }
                    .centsauraCard()
                    .padding(.horizontal, 20)

                    // MARK: Stats Row
                    HStack(spacing: 10) {
                        vaultStat(title: "In Vault",  value: "\(challenge.vaultItems.filter { $0.decision == nil }.count)", color: .centsauraCoral)
                        vaultStat(title: "Dismissed", value: "\(decided.filter { $0.decision == .dismissed }.count)",        color: Color(hex: "34C759"))
                        vaultStat(title: "Bought",    value: "\(decided.filter { $0.decision == .bought }.count)",           color: .orange)
                    }
                    .padding(.horizontal, 20)

                    // MARK: Add Button
                    Button { showAddItem = true } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "plus.circle.fill").font(.system(size: 16))
                            Text("Add Impulse Item")
                        }
                        .primaryButtonStyle()
                    }
                    .padding(.horizontal, 20)

                    // MARK: Ready to Decide
                    if !pendingDecision.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            sectionHeader("READY TO DECIDE", count: pendingDecision.count, color: .centsauraGold)
                            ForEach(pendingDecision) { item in
                                UnlockedVaultRow(item: item) { selectedItem = item }
                            }
                        }
                        .padding(.horizontal, 20)
                    }

                    // MARK: Cooling Off
                    if !locked.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            sectionHeader("COOLING OFF", count: locked.count, color: .centsauraCoral)
                            ForEach(locked) { item in
                                LockedVaultRow(item: item, now: now)
                            }
                        }
                        .padding(.horizontal, 20)
                    }

                    // MARK: Past Decisions
                    if !decided.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            sectionHeader("PAST DECISIONS", count: decided.count, color: .centsauraTextSecondary)
                            ForEach(decided) { item in
                                DecidedVaultRow(item: item)
                            }
                        }
                        .padding(.horizontal, 20)
                    }

                    // MARK: Empty State
                    if challenge.vaultItems.isEmpty {
                        VStack(spacing: 16) {
                            ZStack {
                                Circle()
                                    .fill(Color.centsauraCardBg)
                                    .frame(width: 80, height: 80)
                                    .overlay(Circle().stroke(Color.centsauraDivider, lineWidth: 1))
                                Image(systemName: "archivebox")
                                    .font(.system(size: 32))
                                    .foregroundColor(.centsauraTextSecondary.opacity(0.30))
                            }
                            Text("Your vault is empty")
                                .font(.system(size: 16, weight: .semibold, design: .rounded))
                                .foregroundColor(.centsauraTextSecondary.opacity(0.40))
                            Text("Next time you feel the urge to buy something, add it here instead of opening a blocked app.")
                                .font(.system(size: 13, design: .rounded))
                                .foregroundColor(.centsauraTextSecondary.opacity(0.30))
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 32)
                        }
                        .padding(.vertical, 44)
                    }

                    Spacer(minLength: 120)
                }
            }
        }
        .sheet(isPresented: $showAddItem) {
            AddVaultItemView().environmentObject(challenge)
        }
        .sheet(item: $selectedItem) { item in
            VaultDecisionView(item: item).environmentObject(challenge)
        }
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 60_000_000_000)
                now = Date()
            }
        }
    }

    private func vaultStat(title: String, value: String, color: Color) -> some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.system(size: 24, weight: .black, design: .rounded))
                .foregroundColor(color)
            Text(title)
                .font(.system(size: 11, design: .rounded))
                .foregroundColor(.centsauraTextSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .background(Color.centsauraCardBg)
        .cornerRadius(16)
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.centsauraDivider, lineWidth: 1))
    }

    private func sectionHeader(_ title: String, count: Int, color: Color) -> some View {
        HStack(spacing: 8) {
            Text(title)
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .foregroundColor(.centsauraTextSecondary)
                .kerning(2.5)
            Text("\(count)")
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .foregroundColor(color)
                .padding(.horizontal, 6).padding(.vertical, 2)
                .background(color.opacity(0.12))
                .cornerRadius(4)
        }
        .padding(.horizontal, 2)
    }
}

// MARK: - Unlocked Vault Row

private struct UnlockedVaultRow: View {
    let item: VaultItem
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill(Color.centsauraGold.opacity(0.14))
                        .frame(width: 46, height: 46)
                        .overlay(Circle().stroke(Color.centsauraGold.opacity(0.22), lineWidth: 1))
                    Image(systemName: "lock.open.fill")
                        .font(.system(size: 18))
                        .foregroundColor(.centsauraGold)
                }
                .goldGlow()

                VStack(alignment: .leading, spacing: 3) {
                    Text(item.name)
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundColor(.centsauraTextPrimary)
                    if item.estimatedCost > 0 {
                        Text("~$\(String(format: "%.2f", item.estimatedCost))")
                            .font(.system(size: 12, design: .rounded))
                            .foregroundColor(.centsauraTextSecondary)
                    }
                    Text("48hrs passed — ready to decide")
                        .font(.system(size: 12, design: .rounded))
                        .foregroundColor(.centsauraGold)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.centsauraGold.opacity(0.6))
            }
            .padding(14)
            .background(Color.centsauraGold.opacity(0.04))
            .cornerRadius(16)
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(Color.centsauraGold.opacity(0.22), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Locked Vault Row

private struct LockedVaultRow: View {
    let item: VaultItem
    let now: Date

    private func formatted(_ ti: TimeInterval) -> String {
        let h = Int(ti) / 3600
        let m = (Int(ti) % 3600) / 60
        if h > 0 { return "\(h)h \(m)m left" }
        return "\(m)m left"
    }

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(Color.centsauraCardElevated)
                    .frame(width: 46, height: 46)
                    .overlay(Circle().stroke(Color.centsauraDivider, lineWidth: 1))
                Image(systemName: "lock.fill")
                    .font(.system(size: 18))
                    .foregroundColor(.centsauraTextSecondary.opacity(0.55))
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(item.name)
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundColor(.centsauraTextPrimary)
                if item.estimatedCost > 0 {
                    Text("~$\(String(format: "%.2f", item.estimatedCost))")
                        .font(.system(size: 12, design: .rounded))
                        .foregroundColor(.centsauraTextSecondary)
                }
                Text(formatted(item.timeUntilUnlock))
                    .font(.system(size: 12, design: .rounded))
                    .foregroundColor(.centsauraTextSecondary.opacity(0.55))
            }
            Spacer()

            // Countdown ring
            ZStack {
                Circle()
                    .stroke(Color.centsauraDivider, lineWidth: 3)
                Circle()
                    .trim(from: 0, to: CGFloat(1.0 - item.timeUntilUnlock / (48 * 3600)))
                    .stroke(Color.centsauraCoral.opacity(0.55), style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            .frame(width: 30, height: 30)
        }
        .padding(14)
        .background(Color.centsauraCardBg)
        .cornerRadius(16)
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.centsauraDivider, lineWidth: 1))
    }
}

// MARK: - Decided Vault Row

private struct DecidedVaultRow: View {
    let item: VaultItem

    var body: some View {
        HStack(spacing: 14) {
            let dismissed = item.decision == .dismissed
            ZStack {
                Circle()
                    .fill((dismissed ? Color(hex: "34C759") : Color.orange).opacity(0.10))
                    .frame(width: 46, height: 46)
                Image(systemName: dismissed ? "checkmark.circle.fill" : "cart.fill")
                    .font(.system(size: 18))
                    .foregroundColor(dismissed ? Color(hex: "34C759") : .orange)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(item.name)
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundColor(.centsauraTextSecondary.opacity(0.55))
                HStack(spacing: 6) {
                    Text(dismissed ? "Dismissed" : "Bought")
                        .font(.system(size: 12, design: .rounded))
                        .foregroundColor(dismissed ? Color(hex: "34C759") : .orange)
                    if let emotion = item.emotionTag {
                        Text(emotion.emoji)
                            .font(.system(size: 12))
                    }
                }
            }
            Spacer()
            if item.estimatedCost > 0 {
                Text("$\(String(format: "%.0f", item.estimatedCost))")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundColor(.centsauraTextSecondary.opacity(0.4))
                    .strikethrough(dismissed, color: Color(hex: "34C759").opacity(0.6))
            }
        }
        .padding(14)
        .background(Color.centsauraCardBg)
        .cornerRadius(16)
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.centsauraDivider, lineWidth: 1))
    }
}

// MARK: - Add Vault Item Sheet

struct AddVaultItemView: View {
    @EnvironmentObject var challenge: ChallengeManager
    @Environment(\.dismiss) var dismiss
    @State private var itemName = ""
    @State private var costText = ""
    @FocusState private var nameFocused: Bool

    var body: some View {
        ZStack {
            Color.centsauraBackground.ignoresSafeArea()
            VStack(spacing: 24) {
                HStack {
                    Text("Add to Vault")
                        .font(.system(size: 22, weight: .black, design: .rounded))
                        .foregroundColor(.centsauraTextPrimary)
                    Spacer()
                    Button { dismiss() } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 24))
                            .foregroundColor(Color.centsauraTextSecondary.opacity(0.45))
                    }
                }
                .padding(.top, 28)

                Text("Instead of buying it now, lock it in the vault for 48 hours. Then decide with a clearer head.")
                    .font(.system(size: 14, design: .rounded))
                    .foregroundColor(.centsauraTextSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .lineSpacing(2)

                VStack(alignment: .leading, spacing: 8) {
                    Text("What did you want to buy?")
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundColor(.centsauraTextSecondary)
                    TextField("e.g. Wireless headphones", text: $itemName)
                        .font(.system(size: 16, design: .rounded))
                        .foregroundColor(.centsauraTextPrimary)
                        .padding(14)
                        .background(Color.centsauraCardBg)
                        .cornerRadius(14)
                        .overlay(
                            RoundedRectangle(cornerRadius: 14)
                                .stroke(itemName.isEmpty ? Color.centsauraDivider : Color.centsauraCoral.opacity(0.4), lineWidth: 1.5)
                        )
                        .focused($nameFocused)
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("Estimated cost (optional)")
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundColor(.centsauraTextSecondary)
                    HStack {
                        Text("$")
                            .font(.system(size: 16, weight: .semibold, design: .rounded))
                            .foregroundColor(.centsauraTextSecondary)
                        TextField("0.00", text: $costText)
                            .keyboardType(.decimalPad)
                            .font(.system(size: 16, design: .rounded))
                            .foregroundColor(.centsauraTextPrimary)
                    }
                    .padding(14)
                    .background(Color.centsauraCardBg)
                    .cornerRadius(14)
                    .overlay(
                        RoundedRectangle(cornerRadius: 14)
                            .stroke(Color.centsauraDivider, lineWidth: 1)
                    )
                }

                Button {
                    let cost = Double(costText) ?? 0
                    challenge.addVaultItem(name: itemName.trimmingCharacters(in: .whitespaces), estimatedCost: cost)
                    dismiss()
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "lock.fill").font(.system(size: 16))
                        Text("Lock in Vault — 48 Hours")
                    }
                    .primaryButtonStyle()
                    .opacity(itemName.trimmingCharacters(in: .whitespaces).isEmpty ? 0.38 : 1.0)
                }
                .disabled(itemName.trimmingCharacters(in: .whitespaces).isEmpty)

                Spacer()
            }
            .padding(.horizontal, 24)
        }
        .onAppear { nameFocused = true }
    }
}

// MARK: - Vault Decision Sheet

struct VaultDecisionView: View {
    let item: VaultItem
    @EnvironmentObject var challenge: ChallengeManager
    @Environment(\.dismiss) var dismiss
    @State private var selectedEmotion: EmotionTag? = nil
    @State private var pendingDecision: VaultItem.VaultDecision? = nil

    var body: some View {
        ZStack {
            Color.centsauraBackground.ignoresSafeArea()
            VStack(spacing: 24) {
                HStack {
                    Text("Vault Decision")
                        .font(.system(size: 22, weight: .black, design: .rounded))
                        .foregroundColor(.centsauraTextPrimary)
                    Spacer()
                    Button { dismiss() } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 24))
                            .foregroundColor(Color.centsauraTextSecondary.opacity(0.45))
                    }
                }
                .padding(.top, 28)

                // Item summary
                VStack(spacing: 8) {
                    Text(item.name)
                        .font(.system(size: 22, weight: .black, design: .rounded))
                        .foregroundColor(.centsauraTextPrimary)
                    if item.estimatedCost > 0 {
                        Text("~$\(String(format: "%.2f", item.estimatedCost))")
                            .font(.system(size: 16, design: .rounded))
                            .foregroundColor(.centsauraTextSecondary)
                    }
                    Text("48 hours have passed. How do you feel about this now?")
                        .font(.system(size: 14, design: .rounded))
                        .foregroundColor(.centsauraTextSecondary)
                        .multilineTextAlignment(.center)
                }
                .padding(20)
                .frame(maxWidth: .infinity)
                .background(Color.centsauraCardBg)
                .cornerRadius(18)
                .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.centsauraDivider, lineWidth: 1))

                if pendingDecision == nil {
                    VStack(spacing: 12) {
                        Button { withAnimation { pendingDecision = .dismissed } } label: {
                            HStack(spacing: 10) {
                                Image(systemName: "checkmark.circle.fill").font(.system(size: 18))
                                Text("I don't need it — Dismiss")
                                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                            }
                            .foregroundColor(.centsauraTextInverted)
                            .frame(maxWidth: .infinity)
                            .frame(height: 56)
                            .background(Color(hex: "34C759"))
                            .cornerRadius(16)
                        }

                        Button { withAnimation { pendingDecision = .bought } } label: {
                            HStack(spacing: 10) {
                                Image(systemName: "cart.fill").font(.system(size: 18))
                                Text("I still want it — Buy")
                            }
                            .ghostButtonStyle()
                        }
                    }
                } else {
                    VStack(spacing: 16) {
                        Text("How do you feel about this choice?")
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                            .foregroundColor(.centsauraTextPrimary)

                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                            ForEach(EmotionTag.allCases, id: \.self) { emotion in
                                Button { selectedEmotion = emotion } label: {
                                    VStack(spacing: 6) {
                                        Text(emotion.emoji).font(.system(size: 28))
                                        Text(emotion.label)
                                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                                            .foregroundColor(selectedEmotion == emotion ? .centsauraCoral : .centsauraTextSecondary)
                                    }
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 14)
                                    .background(selectedEmotion == emotion ? Color.centsauraCoral.opacity(0.10) : Color.centsauraCardBg)
                                    .cornerRadius(14)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 14)
                                            .stroke(selectedEmotion == emotion ? Color.centsauraCoral.opacity(0.4) : Color.centsauraDivider, lineWidth: 1)
                                    )
                                }
                            }
                        }

                        Button {
                            if let decision = pendingDecision {
                                challenge.recordVaultDecision(id: item.id, decision: decision, emotion: selectedEmotion)
                                dismiss()
                            }
                        } label: {
                            Text("Confirm")
                                .primaryButtonStyle()
                                .opacity(selectedEmotion == nil ? 0.38 : 1.0)
                        }
                        .disabled(selectedEmotion == nil)
                    }
                }

                Spacer()
            }
            .padding(.horizontal, 24)
        }
    }
}
