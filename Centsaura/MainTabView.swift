import SwiftUI

struct MainTabView: View {
    @EnvironmentObject var challenge: ChallengeManager
    @EnvironmentObject var theme: ThemeManager
    @State private var selectedTab = 0

    var body: some View {
        ZStack(alignment: .bottom) {
            theme.background.ignoresSafeArea()

            TabView(selection: $selectedTab) {
                DashboardView()
                    .environmentObject(challenge)
                    .environmentObject(theme)
                    .tag(0)

                VaultView()
                    .environmentObject(challenge)
                    .environmentObject(theme)
                    .tag(1)

                StreaksView()
                    .environmentObject(challenge)
                    .environmentObject(theme)
                    .tag(2)

                AnalyticsView()
                    .environmentObject(challenge)
                    .environmentObject(theme)
                    .tag(3)

                RewardsView()
                    .environmentObject(challenge)
                    .environmentObject(theme)
                    .tag(4)

                SettingsView()
                    .environmentObject(challenge)
                    .environmentObject(theme)
                    .tag(5)
            }
            .tabViewStyle(.page(indexDisplayMode: .never))

            // Custom floating tab bar
            FloatingTabBar(selectedTab: $selectedTab)
                .environmentObject(theme)
        }
        .ignoresSafeArea(edges: .bottom)
    }
}

// MARK: - Floating Tab Bar

private struct TabItem {
    let icon: String
    let label: String
    let index: Int
}

private let tabItems: [TabItem] = [
    .init(icon: "house.fill",                  label: "Home",      index: 0),
    .init(icon: "archivebox.fill",             label: "Vault",     index: 1),
    .init(icon: "flame.fill",                  label: "Streaks",   index: 2),
    .init(icon: "chart.bar.fill",              label: "Analytics", index: 3),
    .init(icon: "trophy.fill",                 label: "Rewards",   index: 4),
    .init(icon: "gearshape.fill",              label: "Settings",  index: 5),
]

private struct FloatingTabBar: View {
    @Binding var selectedTab: Int
    @EnvironmentObject var theme: ThemeManager

    var body: some View {
        HStack(spacing: 0) {
            ForEach(tabItems, id: \.index) { item in
                TabBarButton(item: item, selectedTab: $selectedTab)
                    .environmentObject(theme)
            }
        }
        .padding(.top, 12)
        .padding(.bottom, 28)
        .padding(.horizontal, 4)
        .background(
            ZStack {
                // Glassmorphism tab bar
                RoundedRectangle(cornerRadius: 0)
                    .fill(
                        theme.currentTheme == .dark
                            ? Color(hex: "070707").opacity(0.92)
                            : Color.white.opacity(0.92)
                    )
                RoundedRectangle(cornerRadius: 0)
                    .fill(.ultraThinMaterial)
            }
        )
        .overlay(alignment: .top) {
            // Gradient separator
            Rectangle()
                .fill(
                    LinearGradient(
                        colors: [theme.coral.opacity(0.4), theme.divider.opacity(0.3), theme.coral.opacity(0.4)],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .frame(height: 0.5)
        }
    }
}

// MARK: - Tab Bar Button

private struct TabBarButton: View {
    let item: TabItem
    @Binding var selectedTab: Int
    @EnvironmentObject var theme: ThemeManager

    private var isActive: Bool { selectedTab == item.index }

    var body: some View {
        Button {
            SoundManager.shared.tabSwitch()
            withAnimation(.spring(response: 0.32, dampingFraction: 0.72)) {
                selectedTab = item.index
            }
        } label: {
            VStack(spacing: 5) {
                ZStack {
                    // Active pill indicator
                    if isActive {
                        RoundedRectangle(cornerRadius: 10)
                            .fill(theme.coral.opacity(0.14))
                            .frame(width: 40, height: 28)
                            .overlay(
                                RoundedRectangle(cornerRadius: 10)
                                    .stroke(theme.coral.opacity(0.2), lineWidth: 1)
                            )
                            .transition(.scale.combined(with: .opacity))
                    }

                    Image(systemName: item.icon)
                        .font(.system(size: isActive ? 17 : 16, weight: isActive ? .bold : .regular))
                        .foregroundColor(isActive ? theme.coral : theme.textSecondary.opacity(0.5))
                        .scaleEffect(isActive ? 1.05 : 1.0)
                }
                .frame(width: 40, height: 28)
                .shadow(color: isActive ? theme.coral.opacity(0.3) : .clear, radius: 10, x: 0, y: 2)

                Text(item.label)
                    .font(.system(size: 9, weight: isActive ? .semibold : .regular, design: .rounded))
                    .foregroundColor(isActive ? theme.coral : theme.textSecondary.opacity(0.4))
            }
            .frame(maxWidth: .infinity)
        }
        .animation(.spring(response: 0.32, dampingFraction: 0.72), value: isActive)
    }
}
