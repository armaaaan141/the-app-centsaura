import SwiftUI

// MARK: - Streaks View
// Dedicated screen for streak visualization, history, and motivation.

struct StreaksView: View {
    @EnvironmentObject var challenge: ChallengeManager
    @EnvironmentObject var theme: ThemeManager
    @State private var animateRing = false
    @State private var animateFlame = false

    private var streakPercentage: CGFloat {
        CGFloat(challenge.currentStreak) / 30.0
    }

    private var flameSize: CGFloat {
        let base: CGFloat = 60
        let bonus = CGFloat(min(challenge.currentStreak, 30)) * 2
        return base + bonus
    }

    var body: some View {
        ZStack {
            theme.background.ignoresSafeArea()
            AnimatedMeshBackground().environmentObject(theme)

            ScrollView(showsIndicators: false) {
                VStack(spacing: 24) {

                    // MARK: Header
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("STREAKS")
                                .font(.system(size: 10, weight: .semibold, design: .rounded))
                                .foregroundColor(theme.textSecondary)
                                .kerning(2.5)
                            Text("Stay on fire")
                                .font(.system(size: 26, weight: .black, design: .rounded))
                                .foregroundColor(theme.textPrimary)
                        }
                        Spacer()
                        // Animated flame
                        ZStack {
                            Circle()
                                .fill(theme.coral.opacity(0.12))
                                .frame(width: 50, height: 50)
                                .scaleEffect(animateFlame ? 1.15 : 1.0)
                            Image(systemName: "flame.fill")
                                .font(.system(size: 24, weight: .bold))
                                .foregroundStyle(
                                    LinearGradient(
                                        colors: [Color(hex: "FFD166"), theme.coral, theme.coralDeep],
                                        startPoint: .top, endPoint: .bottom
                                    )
                                )
                                .scaleEffect(animateFlame ? 1.1 : 0.95)
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 20)

                    // MARK: Giant Streak Ring
                    ZStack {
                        // Outer glow
                        Circle()
                            .fill(theme.coral.opacity(0.06))
                            .frame(width: 280, height: 280)
                            .blur(radius: 30)

                        // Track
                        Circle()
                            .stroke(theme.divider, lineWidth: 12)
                            .frame(width: 220, height: 220)

                        // Progress
                        Circle()
                            .trim(from: 0, to: animateRing ? streakPercentage : 0)
                            .stroke(
                                AngularGradient(
                                    colors: [theme.coral, Color(hex: "FFD166"), theme.coral],
                                    center: .center
                                ),
                                style: StrokeStyle(lineWidth: 12, lineCap: .round)
                            )
                            .frame(width: 220, height: 220)
                            .rotationEffect(.degrees(-90))

                        // Inner content
                        VStack(spacing: 4) {
                            Text("\(challenge.currentStreak)")
                                .font(.system(size: 72, weight: .black, design: .rounded))
                                .foregroundStyle(theme.coralGradient)
                                .shadow(color: theme.coral.opacity(0.4), radius: 20)

                            Text("day streak")
                                .font(.system(size: 16, weight: .semibold, design: .rounded))
                                .foregroundColor(theme.textSecondary)

                            if challenge.currentStreak > 0 {
                                Text("🔥")
                                    .font(.system(size: 28))
                                    .scaleEffect(animateFlame ? 1.2 : 1.0)
                            }
                        }
                    }
                    .padding(.vertical, 8)

                    // MARK: Streak Stats Row
                    HStack(spacing: 12) {
                        StreakStatPill(
                            icon: "flame.fill",
                            title: "Current",
                            value: "\(challenge.currentStreak)",
                            color: theme.coral
                        )
                        StreakStatPill(
                            icon: "trophy.fill",
                            title: "Best",
                            value: "\(challenge.longestStreak)",
                            color: Color(hex: "FFD166")
                        )
                        StreakStatPill(
                            icon: "calendar",
                            title: "Total",
                            value: "\(challenge.totalDaysCompleted)",
                            color: theme.green
                        )
                    }
                    .padding(.horizontal, 20)

                    // MARK: Motivational Card
                    VStack(spacing: 12) {
                        Text(streakMotivation)
                            .font(.system(size: 18, weight: .black, design: .rounded))
                            .foregroundColor(theme.textPrimary)
                            .multilineTextAlignment(.center)

                        Text(streakSubtext)
                            .font(.system(size: 14, design: .rounded))
                            .foregroundColor(theme.textSecondary)
                            .multilineTextAlignment(.center)
                    }
                    .glassCard()
                    .padding(.horizontal, 20)

                    // MARK: 30-Day Grid
                    VStack(alignment: .leading, spacing: 14) {
                        HStack {
                            Text("30-DAY MAP")
                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                .foregroundColor(theme.textSecondary)
                                .kerning(2.5)
                            Spacer()
                            Text("\(challenge.daysRemaining) days left")
                                .font(.system(size: 12, weight: .semibold, design: .rounded))
                                .foregroundColor(theme.coral)
                        }

                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 7), spacing: 6) {
                            ForEach(1...30, id: \.self) { day in
                                DayCell(day: day, currentDay: challenge.currentDay, theme: theme)
                            }
                        }
                    }
                    .glassCard()
                    .padding(.horizontal, 20)

                    // MARK: Streak Milestones
                    VStack(alignment: .leading, spacing: 14) {
                        Text("MILESTONES")
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .foregroundColor(theme.textSecondary)
                            .kerning(2.5)

                        MilestoneRow(day: 3,  title: "Triple Threat",     current: challenge.longestStreak, theme: theme)
                        MilestoneRow(day: 7,  title: "Week Warrior",      current: challenge.longestStreak, theme: theme)
                        MilestoneRow(day: 14, title: "Fortnight Shield",  current: challenge.longestStreak, theme: theme)
                        MilestoneRow(day: 21, title: "Mind Over Money",   current: challenge.longestStreak, theme: theme)
                        MilestoneRow(day: 30, title: "Discipline King",   current: challenge.longestStreak, theme: theme)
                    }
                    .glassCard()
                    .padding(.horizontal, 20)

                    Spacer(minLength: 120)
                }
            }
        }
        .onAppear {
            withAnimation(.easeOut(duration: 1.2).delay(0.3)) {
                animateRing = true
            }
            withAnimation(.easeInOut(duration: 1.5).repeatForever(autoreverses: true)) {
                animateFlame = true
            }
        }
    }

    // MARK: - Motivation Text
    private var streakMotivation: String {
        let s = challenge.currentStreak
        if s == 0 { return "Start your streak today." }
        if s <= 2 { return "The beginning is always the hardest." }
        if s <= 6 { return "Building momentum. Don't stop." }
        if s <= 13 { return "A week strong. Your wallet thanks you." }
        if s <= 20 { return "Halfway there. The algorithm misses you." }
        if s <= 29 { return "Almost legendary. Don't blow it." }
        return "30 days. You are built different."
    }

    private var streakSubtext: String {
        let s = challenge.currentStreak
        if s == 0 { return "Every journey starts with day one." }
        if s <= 6 { return "Keep going — the first week is the hardest." }
        if s <= 13 { return "Most people quit by now. You didn't." }
        if s <= 20 { return "Your discipline is in the top 10% of users." }
        if s <= 29 { return "The finish line is closer than the start." }
        return "You've proven you can do hard things."
    }
}

// MARK: - Streak Stat Pill
private struct StreakStatPill: View {
    let icon: String
    let title: String
    let value: String
    let color: Color
    @EnvironmentObject var theme: ThemeManager

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(color)
            Text(value)
                .font(.system(size: 24, weight: .black, design: .rounded))
                .foregroundColor(theme.textPrimary)
            Text(title)
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .foregroundColor(theme.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
        .background(theme.cardBg)
        .cornerRadius(16)
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(theme.divider, lineWidth: 1)
        )
    }
}

// MARK: - Day Cell
private struct DayCell: View {
    let day: Int
    let currentDay: Int
    let theme: ThemeManager

    private var isPast: Bool { day < currentDay }
    private var isToday: Bool { day == currentDay }
    private var isFuture: Bool { day > currentDay }

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8)
                .fill(cellBackground)
                .frame(height: 38)
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(cellBorder, lineWidth: isToday ? 1.5 : 1)
                )

            if isPast {
                Image(systemName: "checkmark")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(theme.coral.opacity(0.7))
            } else {
                Text("\(day)")
                    .font(.system(size: 12, weight: isToday ? .black : .regular, design: .rounded))
                    .foregroundColor(isToday ? theme.coral : theme.textSecondary.opacity(0.4))
            }
        }
    }

    private var cellBackground: Color {
        if isPast { return theme.coral.opacity(0.12) }
        if isToday { return theme.coral.opacity(0.08) }
        return theme.cardBg.opacity(0.5)
    }

    private var cellBorder: Color {
        if isPast { return theme.coral.opacity(0.1) }
        if isToday { return theme.coral.opacity(0.6) }
        return theme.divider.opacity(0.5)
    }
}

// MARK: - Milestone Row
private struct MilestoneRow: View {
    let day: Int
    let title: String
    let current: Int
    let theme: ThemeManager

    private var reached: Bool { current >= day }

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(reached ? theme.coral.opacity(0.15) : theme.divider.opacity(0.3))
                    .frame(width: 36, height: 36)
                if reached {
                    Image(systemName: "checkmark")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(theme.coral)
                } else {
                    Text("\(day)")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundColor(theme.textSecondary.opacity(0.4))
                }
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundColor(reached ? theme.textPrimary : theme.textSecondary.opacity(0.4))
                Text("Day \(day)")
                    .font(.system(size: 11, design: .rounded))
                    .foregroundColor(reached ? theme.textSecondary : theme.textSecondary.opacity(0.3))
            }

            Spacer()

            if reached {
                Text("✓")
                    .font(.system(size: 14, weight: .black))
                    .foregroundColor(theme.green)
            } else {
                // Progress to this milestone
                let progress = min(1.0, CGFloat(current) / CGFloat(day))
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 999)
                        .fill(theme.divider)
                        .frame(width: 60, height: 4)
                    RoundedRectangle(cornerRadius: 999)
                        .fill(theme.coral.opacity(0.6))
                        .frame(width: 60 * progress, height: 4)
                }
            }
        }
        .padding(.vertical, 4)
    }
}
