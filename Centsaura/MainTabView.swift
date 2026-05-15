import SwiftUI

struct MainTabView: View {
    @EnvironmentObject var challenge: ChallengeManager
    @State private var selectedTab = 0
    @State private var previousTab = 0
    @State private var loadedTabs: Set<Int> = [0]   // lazy: only load on first visit

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.centsauraBackground.ignoresSafeArea()

            // Custom paged content with fade + slide transition
            ZStack {
                tabContent(for: 0)
                tabContent(for: 1)
                tabContent(for: 2)
                tabContent(for: 3)
            }

            FloatingTabBar(selectedTab: $selectedTab, previousTab: $previousTab)
        }
        .ignoresSafeArea(edges: .bottom)
        .onChange(of: selectedTab) { _, newTab in
            loadedTabs.insert(newTab)
        }
    }

    @ViewBuilder
    private func tabContent(for index: Int) -> some View {
        let isActive = selectedTab == index
        Group {
            if loadedTabs.contains(index) {
                switch index {
                case 0: DashboardView().environmentObject(challenge)
                case 1: VaultView().environmentObject(challenge)
                case 2: JournalView().environmentObject(challenge)
                default: SettingsView().environmentObject(challenge)
                }
            }
        }
        .opacity(isActive ? 1 : 0)
        .offset(y: isActive ? 0 : 12)
        .animation(.spring(response: 0.38, dampingFraction: 0.82), value: selectedTab)
        .allowsHitTesting(isActive)
        .zIndex(isActive ? 1 : 0)
    }
}

// MARK: - Floating Tab Bar

private struct TabItem {
    let icon: String
    let label: String
    let index: Int
}

private let tabItems: [TabItem] = [
    .init(icon: "chart.bar.fill",  label: "Dashboard", index: 0),
    .init(icon: "archivebox.fill", label: "Vault",     index: 1),
    .init(icon: "book.fill",       label: "Journal",   index: 2),
    .init(icon: "gearshape.fill",  label: "Settings",  index: 3),
]

private struct FloatingTabBar: View {
    @Binding var selectedTab: Int
    @Binding var previousTab: Int

    var body: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(
                    LinearGradient(
                        colors: [Color.centsauraCoral.opacity(0.35), Color.centsauraDivider.opacity(0.6)],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .frame(height: 0.5)

            HStack(spacing: 0) {
                ForEach(tabItems, id: \.index) { item in
                    TabBarButton(item: item, selectedTab: $selectedTab, previousTab: $previousTab)
                }
            }
            .padding(.top, 10)
            .padding(.bottom, 30)
            .background(Color.centsauraDarkBg.opacity(0.96))
        }
    }
}

// MARK: - Tab Bar Button

private struct TabBarButton: View {
    let item: TabItem
    @Binding var selectedTab: Int
    @Binding var previousTab: Int

    private var isActive: Bool { selectedTab == item.index }

    var body: some View {
        Button {
            guard selectedTab != item.index else { return }
            previousTab = selectedTab
            withAnimation(.spring(response: 0.32, dampingFraction: 0.72)) {
                selectedTab = item.index
            }
        } label: {
            VStack(spacing: 5) {
                ZStack {
                    if isActive {
                        RoundedRectangle(cornerRadius: 10)
                            .fill(Color.centsauraCoral.opacity(0.14))
                            .frame(width: 46, height: 30)
                            .overlay(
                                RoundedRectangle(cornerRadius: 10)
                                    .stroke(Color.centsauraCoral.opacity(0.18), lineWidth: 1)
                            )
                            .transition(.scale.combined(with: .opacity))
                    }

                    Image(systemName: item.icon)
                        .font(.system(size: isActive ? 19 : 18, weight: isActive ? .bold : .regular))
                        .foregroundColor(isActive ? .centsauraCoral : .centsauraTextSecondary.opacity(0.55))
                        .scaleEffect(isActive ? 1.05 : 1.0)
                }
                .frame(width: 46, height: 30)
                .shadow(color: isActive ? Color.centsauraCoral.opacity(0.3) : .clear, radius: 10, x: 0, y: 2)

                Text(item.label)
                    .font(.system(size: 10, weight: isActive ? .semibold : .regular, design: .rounded))
                    .foregroundColor(isActive ? .centsauraCoral : .centsauraTextSecondary.opacity(0.45))
            }
            .frame(maxWidth: .infinity)
        }
        .animation(.spring(response: 0.32, dampingFraction: 0.72), value: isActive)
    }
}
