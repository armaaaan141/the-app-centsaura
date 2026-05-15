import SwiftUI

// MARK: - Rewards & Achievements View

struct Achievement: Identifiable {
    let id: String
    let icon: String
    let title: String
    let description: String
    let requirement: String
    let xpReward: Int
    var isUnlocked: Bool
}

struct RewardsView: View {
    @EnvironmentObject var challenge: ChallengeManager
    @EnvironmentObject var theme: ThemeManager
    @State private var showAchievementDetail: Achievement? = nil

    private var achievements: [Achievement] {
        [
            Achievement(
                id: "first_day", icon: "sunrise.fill", title: "First Dawn",
                description: "Complete your first clean day.",
                requirement: "1 clean day", xpReward: 50,
                isUnlocked: challenge.totalDaysCompleted >= 1
            ),
            Achievement(
                id: "three_day", icon: "3.circle.fill", title: "Triple Threat",
                description: "Survive 3 consecutive days without impulse buying.",
                requirement: "3-day streak", xpReward: 100,
                isUnlocked: challenge.longestStreak >= 3
            ),
            Achievement(
                id: "week_warrior", icon: "7.circle.fill", title: "Week Warrior",
                description: "One full week of discipline. That's real.",
                requirement: "7-day streak", xpReward: 250,
                isUnlocked: challenge.longestStreak >= 7
            ),
            Achievement(
                id: "two_weeks", icon: "shield.checkered", title: "Fortnight Shield",
                description: "14 days clean. Most people don't make it here.",
                requirement: "14-day streak", xpReward: 400,
                isUnlocked: challenge.longestStreak >= 14
            ),
            Achievement(
                id: "three_weeks", icon: "brain.head.profile", title: "Mind Over Money",
                description: "21 days. Research says habits form here.",
                requirement: "21-day streak", xpReward: 600,
                isUnlocked: challenge.longestStreak >= 21
            ),
            Achievement(
                id: "thirty_days", icon: "crown.fill", title: "Discipline King",
                description: "30 days. You are genuinely built different.",
                requirement: "30-day streak", xpReward: 1000,
                isUnlocked: challenge.longestStreak >= 30
            ),
            Achievement(
                id: "first_vault", icon: "lock.shield.fill", title: "Vault Novice",
                description: "Add your first item to the impulse vault.",
                requirement: "1 vault item", xpReward: 50,
                isUnlocked: challenge.vaultItems.count >= 1
            ),
            Achievement(
                id: "vault_master", icon: "vault.fill", title: "Vault Master",
                description: "Dismiss 5 vault items. Your willpower is unmatched.",
                requirement: "5 dismissed items", xpReward: 300,
                isUnlocked: challenge.vaultItems.filter { $0.decision == .dismissed }.count >= 5
            ),
            Achievement(
                id: "journal_start", icon: "book.fill", title: "Self Aware",
                description: "Write your first journal entry.",
                requirement: "1 journal entry", xpReward: 50,
                isUnlocked: challenge.journalEntries.count >= 1
            ),
            Achievement(
                id: "journal_10", icon: "book.closed.fill", title: "Deep Thinker",
                description: "10 journal entries. You know yourself.",
                requirement: "10 journal entries", xpReward: 200,
                isUnlocked: challenge.journalEntries.count >= 10
            ),
            Achievement(
                id: "money_100", icon: "dollarsign.circle.fill", title: "Benjamin Saver",
                description: "Resist $100+ in impulse purchases.",
                requirement: "$100 resisted", xpReward: 250,
                isUnlocked: challenge.vaultItems.filter { $0.decision == .dismissed }.reduce(0) { $0 + $1.estimatedCost } >= 100
            ),
            Achievement(
                id: "money_500", icon: "banknote.fill", title: "Half Grand Guard",
                description: "Resist $500 in impulse purchases. Legendary.",
                requirement: "$500 resisted", xpReward: 500,
                isUnlocked: challenge.vaultItems.filter { $0.decision == .dismissed }.reduce(0) { $0 + $1.estimatedCost } >= 500
            ),
            Achievement(
                id: "no_bypass", icon: "hand.raised.fill", title: "Iron Will",
                description: "Complete 7 days with zero bypass attempts.",
                requirement: "7 days, 0 bypasses", xpReward: 500,
                isUnlocked: challenge.longestStreak >= 7 && challenge.bypassCount == 0
            ),
            Achievement(
                id: "level_5", icon: "star.fill", title: "Rising Star",
                description: "Reach Aura Level 5.",
                requirement: "Level 5", xpReward: 300,
                isUnlocked: challenge.auraLevel >= 5
            ),
        ]
    }

    private var unlockedCount: Int {
        achievements.filter { $0.isUnlocked }.count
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
                            Text("REWARDS")
                                .font(.system(size: 10, weight: .semibold, design: .rounded))
                                .foregroundColor(theme.textSecondary)
                                .kerning(2.5)
                            Text("Achievements")
                                .font(.system(size: 26, weight: .black, design: .rounded))
                                .foregroundColor(theme.textPrimary)
                        }
                        Spacer()
                        VStack(spacing: 2) {
                            Text("\(unlockedCount)/\(achievements.count)")
                                .font(.system(size: 18, weight: .black, design: .rounded))
                                .foregroundColor(theme.coral)
                            Text("unlocked")
                                .font(.system(size: 10, design: .rounded))
                                .foregroundColor(theme.textSecondary)
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 20)

                    // MARK: Progress Ring
                    ZStack {
                        Circle()
                            .stroke(theme.divider, lineWidth: 8)
                            .frame(width: 100, height: 100)
                        Circle()
                            .trim(from: 0, to: CGFloat(unlockedCount) / CGFloat(achievements.count))
                            .stroke(theme.coral, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                            .frame(width: 100, height: 100)
                            .rotationEffect(.degrees(-90))
                        VStack(spacing: 2) {
                            Text("\(Int(Double(unlockedCount) / Double(achievements.count) * 100))%")
                                .font(.system(size: 22, weight: .black, design: .rounded))
                                .foregroundColor(theme.coral)
                            Text("complete")
                                .font(.system(size: 9, design: .rounded))
                                .foregroundColor(theme.textSecondary)
                        }
                    }
                    .padding(.vertical, 8)

                    // MARK: Achievement Cards
                    VStack(spacing: 10) {
                        ForEach(achievements) { achievement in
                            AchievementCard(achievement: achievement)
                                .onTapGesture {
                                    if achievement.isUnlocked {
                                        SoundManager.shared.tap()
                                        showAchievementDetail = achievement
                                    }
                                }
                        }
                    }
                    .padding(.horizontal, 20)

                    Spacer(minLength: 120)
                }
            }
        }
        .sheet(item: $showAchievementDetail) { achievement in
            AchievementDetailSheet(achievement: achievement)
                .environmentObject(theme)
        }
    }
}

// MARK: - Achievement Card
private struct AchievementCard: View {
    let achievement: Achievement
    @EnvironmentObject var theme: ThemeManager

    var body: some View {
        HStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(achievement.isUnlocked ? theme.coral.opacity(0.15) : theme.divider.opacity(0.3))
                    .frame(width: 52, height: 52)
                Image(systemName: achievement.icon)
                    .font(.system(size: 22, weight: .bold))
                    .foregroundColor(achievement.isUnlocked ? theme.coral : theme.textSecondary.opacity(0.3))
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text(achievement.title)
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundColor(achievement.isUnlocked ? theme.textPrimary : theme.textSecondary.opacity(0.4))

                    if achievement.isUnlocked {
                        Text("✓")
                            .font(.system(size: 10, weight: .black))
                            .foregroundColor(theme.green)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(theme.green.opacity(0.15))
                            .cornerRadius(4)
                    }
                }

                Text(achievement.description)
                    .font(.system(size: 12, design: .rounded))
                    .foregroundColor(achievement.isUnlocked ? theme.textSecondary : theme.textSecondary.opacity(0.3))
                    .lineLimit(2)
            }

            Spacer()

            VStack(spacing: 2) {
                Text("+\(achievement.xpReward)")
                    .font(.system(size: 13, weight: .black, design: .rounded))
                    .foregroundColor(achievement.isUnlocked ? theme.coral : theme.textSecondary.opacity(0.3))
                Text("XP")
                    .font(.system(size: 9, weight: .bold, design: .rounded))
                    .foregroundColor(achievement.isUnlocked ? theme.coral.opacity(0.6) : theme.textSecondary.opacity(0.2))
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(achievement.isUnlocked ? theme.cardBg : theme.cardBg.opacity(0.5))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20)
                .stroke(achievement.isUnlocked ? theme.coral.opacity(0.2) : theme.divider.opacity(0.5), lineWidth: 1)
        )
        .shadow(color: achievement.isUnlocked ? theme.coral.opacity(0.08) : .clear, radius: 12, x: 0, y: 4)
    }
}

// MARK: - Achievement Detail Sheet
private struct AchievementDetailSheet: View {
    let achievement: Achievement
    @EnvironmentObject var theme: ThemeManager
    @Environment(\.dismiss) var dismiss

    var body: some View {
        ZStack {
            theme.background.ignoresSafeArea()

            VStack(spacing: 28) {
                Spacer()

                ZStack {
                    Circle()
                        .fill(theme.coral.opacity(0.15))
                        .frame(width: 120, height: 120)
                    Circle()
                        .fill(theme.coral.opacity(0.08))
                        .frame(width: 160, height: 160)
                        .blur(radius: 20)
                    Image(systemName: achievement.icon)
                        .font(.system(size: 52, weight: .bold))
                        .foregroundColor(theme.coral)
                }

                VStack(spacing: 8) {
                    Text(achievement.title)
                        .font(.system(size: 28, weight: .black, design: .rounded))
                        .foregroundColor(theme.textPrimary)
                    Text(achievement.description)
                        .font(.system(size: 16, design: .rounded))
                        .foregroundColor(theme.textSecondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 32)
                }

                HStack(spacing: 32) {
                    VStack(spacing: 4) {
                        Text("+\(achievement.xpReward)")
                            .font(.system(size: 24, weight: .black, design: .rounded))
                            .foregroundColor(theme.coral)
                        Text("XP Earned")
                            .font(.system(size: 11, design: .rounded))
                            .foregroundColor(theme.textSecondary)
                    }
                    VStack(spacing: 4) {
                        Text(achievement.requirement)
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundColor(theme.textPrimary)
                        Text("Requirement")
                            .font(.system(size: 11, design: .rounded))
                            .foregroundColor(theme.textSecondary)
                    }
                }

                Spacer()

                Button { dismiss() } label: {
                    Text("Nice")
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                        .frame(maxWidth: .infinity)
                        .frame(height: 56)
                        .background(theme.coralGradient)
                        .foregroundColor(theme.textInverted)
                        .cornerRadius(16)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 40)
            }
        }
    }
}
