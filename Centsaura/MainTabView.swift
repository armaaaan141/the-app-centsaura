import SwiftUI

struct MainTabView: View {
    @EnvironmentObject var challenge: ChallengeManager
    @State private var selectedTab = 0

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.centsauraBackground.ignoresSafeArea()

            TabView(selection: $selectedTab) {
                DashboardView()
                    .environmentObject(challenge)
                    .tag(0)

                VaultView()
                    .environmentObject(challenge)
                    .tag(1)

                JournalView()
                    .environmentObject(challenge)
                    .tag(2)

                SettingsView()
                    .environmentObject(challenge)
                    .tag(3)
            }
            .tabViewStyle(.page(indexDisplayMode: .never))

            // Custom tab bar
            FloatingTabBar(selectedTab: $selectedTab)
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
    .init(icon: "chart.bar.fill",  label: "Dashboard", index: 0),
    .init(icon: "archivebox.fill", label: "Vault",     index: 1),
    .init(icon: "book.fill",       label: "Journal",   index: 2),
    .init(icon: "gearshape.fill",  label: "Settings",  index: 3),
]

private struct FloatingTabBar: View {
    @Binding var selectedTab: Int

    var body: some View {
        VStack(spacing: 0) {
            // Hairline separator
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
                    TabBarButton(item: item, selectedTab: $selectedTab)
                }
            }
            .padding(.top, 10)
            .padding(.bottom, 30)
            .background(Color(hex: "070707").opacity(0.96))
        }
    }
}

// MARK: - Tab Bar Button

private struct TabBarButton: View {
    let item: TabItem
    @Binding var selectedTab: Int

    private var isActive: Bool { selectedTab == item.index }

    var body: some View {
        Button {
            withAnimation(.spring(response: 0.32, dampingFraction: 0.72)) {
                selectedTab = item.index
            }
        } label: {
            VStack(spacing: 5) {
                ZStack {
                    // Active pill indicator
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
                        .foregroundColor(isActive ? .centsauraCoral : Color(hex: "4A4542"))
                        .scaleEffect(isActive ? 1.05 : 1.0)
                }
                .frame(width: 46, height: 30)
                .shadow(color: isActive ? Color.centsauraCoral.opacity(0.3) : .clear, radius: 10, x: 0, y: 2)

                Text(item.label)
                    .font(.system(size: 10, weight: isActive ? .semibold : .regular, design: .rounded))
                    .foregroundColor(isActive ? .centsauraCoral : Color(hex: "3E3A38"))
            }
            .frame(maxWidth: .infinity)
        }
        .animation(.spring(response: 0.32, dampingFraction: 0.72), value: isActive)
    }
}
