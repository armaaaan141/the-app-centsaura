import SwiftUI

// MARK: - Analytics View
// Shows stats users obsess over: money resisted, impulses defeated, pushups completed, graphs.

struct AnalyticsView: View {
    @EnvironmentObject var challenge: ChallengeManager
    @EnvironmentObject var theme: ThemeManager

    @State private var selectedPeriod: StatPeriod = .allTime
    @State private var animateIn = false

    enum StatPeriod: String, CaseIterable {
        case week = "7D"
        case month = "30D"
        case allTime = "All"
    }

    private var moneyResisted: Double {
        challenge.vaultItems
            .filter { $0.decision == .dismissed }
            .reduce(0) { $0 + $1.estimatedCost }
    }

    private var impulsesBeatCount: Int {
        challenge.vaultItems.filter { $0.decision == .dismissed }.count
    }

    private var totalPushups: Int {
        challenge.bypassCount * challenge.baseRepCount
    }

    private var averageTemptation: Double {
        guard !challenge.journalEntries.isEmpty else { return 0 }
        let total = challenge.journalEntries.reduce(0) { $0 + $1.temptationLevel }
        return Double(total) / Double(challenge.journalEntries.count)
    }

    private var disciplineScore: Int {
        let base = challenge.totalDaysCompleted * 10
        let streakBonus = challenge.currentStreak * 5
        let bypassPenalty = challenge.bypassCount * 3
        let vaultBonus = impulsesBeatCount * 15
        return max(0, base + streakBonus - bypassPenalty + vaultBonus)
    }

    var body: some View {
        ZStack {
            theme.background.ignoresSafeArea()
            AnimatedMeshBackground().environmentObject(theme)

            ScrollView(showsIndicators: false) {
                VStack(spacing: 20) {

                    // MARK: Header
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("ANALYTICS")
                                .font(.system(size: 10, weight: .semibold, design: .rounded))
                                .foregroundColor(theme.textSecondary)
                                .kerning(2.5)
                            Text("Your stats")
                                .font(.system(size: 26, weight: .black, design: .rounded))
                                .foregroundColor(theme.textPrimary)
                        }
                        Spacer()
                        ZStack {
                            Circle()
                                .fill(theme.cardBg)
                                .frame(width: 44, height: 44)
                                .overlay(Circle().stroke(theme.divider, lineWidth: 1))
                            Image(systemName: "chart.bar.fill")
                                .font(.system(size: 18, weight: .bold))
                                .foregroundColor(theme.coral)
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 20)

                    // MARK: Discipline Score Hero
                    VStack(spacing: 16) {
                        Text("DISCIPLINE SCORE")
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .foregroundColor(theme.textSecondary)
                            .kerning(2.5)

                        Text("\(disciplineScore)")
                            .font(.system(size: 72, weight: .black, design: .rounded))
                            .foregroundStyle(theme.coralGradient)
                            .shadow(color: theme.coral.opacity(0.4), radius: 30)
                            .scaleEffect(animateIn ? 1.0 : 0.3)
                            .opacity(animateIn ? 1 : 0)

                        // Mini bar showing score breakdown
                        HStack(spacing: 4) {
                            ScoreSegment(label: "Days", value: challenge.totalDaysCompleted * 10, color: theme.green)
                            ScoreSegment(label: "Streak", value: challenge.currentStreak * 5, color: theme.coral)
                            ScoreSegment(label: "Vault", value: impulsesBeatCount * 15, color: Color(hex: "FFD166"))
                            ScoreSegment(label: "Bypass", value: -(challenge.bypassCount * 3), color: theme.red)
                        }
                        .padding(.horizontal, 20)
                    }
                    .glassCard()
                    .padding(.horizontal, 20)

                    // MARK: Big Stats Grid
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                        BigStatCard(
                            icon: "dollarsign.circle.fill",
                            title: "Money Resisted",
                            value: "$\(Int(moneyResisted))",
                            subtitle: "from vault dismissals",
                            color: theme.green
                        )
                        BigStatCard(
                            icon: "shield.checkered",
                            title: "Impulses Beaten",
                            value: "\(impulsesBeatCount)",
                            subtitle: "vault items dismissed",
                            color: theme.coral
                        )
                        BigStatCard(
                            icon: "figure.strengthtraining.traditional",
                            title: "Total Reps",
                            value: "\(totalPushups)",
                            subtitle: "punishment exercises",
                            color: theme.orange
                        )
                        BigStatCard(
                            icon: "flame.fill",
                            title: "Longest Streak",
                            value: "\(challenge.longestStreak)d",
                            subtitle: "personal best",
                            color: Color(hex: "FFD166")
                        )
                    }
                    .padding(.horizontal, 20)

                    // MARK: Temptation Tracker
                    VStack(alignment: .leading, spacing: 14) {
                        HStack {
                            Text("TEMPTATION TREND")
                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                .foregroundColor(theme.textSecondary)
                                .kerning(2.5)
                            Spacer()
                            Text("Avg: \(String(format: "%.1f", averageTemptation))/5")
                                .font(.system(size: 12, weight: .bold, design: .rounded))
                                .foregroundColor(theme.coral)
                        }

                        // Mini bar chart from journal entries
                        if challenge.journalEntries.isEmpty {
                            Text("No journal entries yet. Start logging to see your trend.")
                                .font(.system(size: 13, design: .rounded))
                                .foregroundColor(theme.textSecondary)
                                .padding(.vertical, 20)
                        } else {
                            HStack(alignment: .bottom, spacing: 4) {
                                ForEach(Array(challenge.journalEntries.prefix(14).reversed().enumerated()), id: \.offset) { idx, entry in
                                    VStack(spacing: 4) {
                                        RoundedRectangle(cornerRadius: 4)
                                            .fill(barColor(for: entry.temptationLevel))
                                            .frame(width: 18, height: CGFloat(entry.temptationLevel) * 14)
                                        Text("\(entry.temptationLevel)")
                                            .font(.system(size: 8, weight: .bold, design: .rounded))
                                            .foregroundColor(theme.textSecondary)
                                    }
                                }
                                Spacer()
                            }
                            .frame(height: 80)
                        }
                    }
                    .glassCard()
                    .padding(.horizontal, 20)

                    // MARK: Challenge Breakdown
                    VStack(alignment: .leading, spacing: 14) {
                        Text("CHALLENGE BREAKDOWN")
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .foregroundColor(theme.textSecondary)
                            .kerning(2.5)

                        statRow(label: "Total clean days", value: "\(challenge.totalDaysCompleted)")
                        statRow(label: "Current streak", value: "\(challenge.currentStreak) days")
                        statRow(label: "Bypass attempts", value: "\(challenge.bypassCount)")
                        statRow(label: "Saved amount", value: "$\(String(format: "%.2f", challenge.savedAmount))")
                        statRow(label: "Vault items total", value: "\(challenge.vaultItems.count)")
                        statRow(label: "Journal entries", value: "\(challenge.journalEntries.count)")
                        statRow(label: "Aura level", value: "Level \(challenge.auraLevel)")
                        statRow(label: "Total XP", value: "\(challenge.auraXP)")
                        statRow(label: "Grace days left", value: "\(challenge.graceDaysRemaining)")
                    }
                    .glassCard()
                    .padding(.horizontal, 20)

                    Spacer(minLength: 120)
                }
            }
        }
        .onAppear {
            withAnimation(.spring(response: 0.6, dampingFraction: 0.6).delay(0.2)) {
                animateIn = true
            }
        }
    }

    // MARK: - Helpers

    private func barColor(for level: Int) -> Color {
        switch level {
        case 1:    return theme.green
        case 2:    return theme.green.opacity(0.7)
        case 3:    return theme.orange
        case 4:    return theme.orange.opacity(0.8)
        default:   return theme.red
        }
    }

    private func statRow(label: String, value: String) -> some View {
        HStack {
            Text(label)
                .font(.system(size: 14, design: .rounded))
                .foregroundColor(theme.textPrimary)
            Spacer()
            Text(value)
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .foregroundColor(theme.coral)
        }
        .padding(.vertical, 6)
    }
}

// MARK: - Score Segment
private struct ScoreSegment: View {
    let label: String
    let value: Int
    let color: Color

    var body: some View {
        VStack(spacing: 4) {
            Text(value >= 0 ? "+\(value)" : "\(value)")
                .font(.system(size: 11, weight: .black, design: .rounded))
                .foregroundColor(color)
            Text(label)
                .font(.system(size: 9, design: .rounded))
                .foregroundColor(color.opacity(0.6))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(color.opacity(0.08))
        .cornerRadius(10)
    }
}

// MARK: - Big Stat Card
private struct BigStatCard: View {
    let icon: String
    let title: String
    let value: String
    let subtitle: String
    let color: Color

    @EnvironmentObject var theme: ThemeManager

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ZStack {
                Circle()
                    .fill(color.opacity(0.12))
                    .frame(width: 40, height: 40)
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(color)
            }

            Text(value)
                .font(.system(size: 28, weight: .black, design: .rounded))
                .foregroundColor(theme.textPrimary)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundColor(theme.textPrimary)
                Text(subtitle)
                    .font(.system(size: 10, design: .rounded))
                    .foregroundColor(theme.textSecondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard()
    }
}
