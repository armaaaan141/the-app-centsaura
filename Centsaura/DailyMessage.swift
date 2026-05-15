import SwiftUI

// MARK: - Daily Messages

private struct DailyMessage {
    let heading: String
    let body: String
}

private func dailyMessage(for day: Int) -> DailyMessage {
    switch day {
    case 1:  return DailyMessage(heading: "Day 1. You started.",        body: "Most people never do. The fact that you're here means something. Keep that energy.")
    case 2:  return DailyMessage(heading: "Day 2. Hold the line.",      body: "The first few days are the hardest. Every hour you hold is a small win. Stack them up.")
    case 3:  return DailyMessage(heading: "Day 3. Stay the course.",    body: "Urges peak early. What you're feeling right now is normal — and it passes. Stay with it.")
    case 4:  return DailyMessage(heading: "Day 4. Building momentum.",  body: "Four days of intentional choices. Your habits are starting to shift. Don't stop now.")
    case 5:  return DailyMessage(heading: "Day 5. Almost a week.",      body: "Five days of putting your future self first. That's real discipline.")
    case 6:  return DailyMessage(heading: "Day 6. One more day.",       body: "One more day and you've completed a full week. You're closer than you think.")
    case 7:  return DailyMessage(heading: "One full week.",             body: "Seven days. You proved to yourself that you can do hard things. Now prove you can keep going.")
    case 8:  return DailyMessage(heading: "Week two begins.",           body: "The first week was about surviving. Now it's about building.")
    case 9:  return DailyMessage(heading: "Day 9. Stay focused.",       body: "You've made it further than most. Don't let your guard down.")
    case 10: return DailyMessage(heading: "Ten days strong.",           body: "Double digits. One third of the challenge complete.")
    case 11: return DailyMessage(heading: "Day 11. Keep pushing.",      body: "You're too far in to stop now. Break this habit for good.")
    case 12: return DailyMessage(heading: "Day 12. Stay intentional.",  body: "Twelve days of choosing discipline over impulse. You're already building habits.")
    case 13: return DailyMessage(heading: "Day 13. Don't slow down.",   body: "You're in a rhythm now. Protect it. One good decision leads to the next.")
    case 14: return DailyMessage(heading: "Two weeks.",                 body: "Fourteen days. Most people don't make it this far. Seriously.")
    case 15: return DailyMessage(heading: "Halfway there.",             body: "Day 15. The exact midpoint. Everything you've built in the first half — protect it.")
    case 16: return DailyMessage(heading: "Day 16. More than half.",    body: "The finish line is closer than the starting line. Keep your eyes forward.")
    case 17: return DailyMessage(heading: "Day 17. Stay sharp.",        body: "This is the part where people get comfortable and slip. Stay as sharp as day one.")
    case 18: return DailyMessage(heading: "Day 18. The long stretch.",  body: "You've built something real. Don't throw it away for a moment of impulse.")
    case 19: return DailyMessage(heading: "Day 19. Almost twenty.",     body: "Nineteen days of protecting your future. One more and you hit the final stretch.")
    case 20: return DailyMessage(heading: "Twenty days.",               body: "Two thirds done. At this point, why even go back?")
    case 21: return DailyMessage(heading: "Three weeks.",               body: "Twenty-one days. Research says this is when new patterns start to stick. Keep going.")
    case 22: return DailyMessage(heading: "Day 22. Eight left.",        body: "Eight days to go. Walk toward the finish with the same discipline you started with.")
    case 23: return DailyMessage(heading: "Day 23. One week left.",     body: "Seven days. You've earned every one of them. Finish what you started.")
    case 24: return DailyMessage(heading: "Day 24. Six days.",          body: "Six days. Every decision you make right now is the final chapter of this challenge.")
    case 25: return DailyMessage(heading: "Day 25. Five days.",         body: "You are finishing this. Don't let a weak moment undo 25 days of strength.")
    case 26: return DailyMessage(heading: "Day 26. Four days.",         body: "Four days left. Each one is proof of who you're becoming.")
    case 27: return DailyMessage(heading: "Day 27. Three days.",        body: "Three days. You've done the hard work. Now protect it with everything you have.")
    case 28: return DailyMessage(heading: "Day 28. Two days.",          body: "You've earned the right to be proud of yourself. Don't stop before the finish line.")
    case 29: return DailyMessage(heading: "Day 29. One more day.",      body: "One day left. Everything you've built over the last 29 days is on the line. Guard it.")
    case 30: return DailyMessage(heading: "Day 30. You did it.",        body: "30 days. You actually made it. Take a moment — this is real discipline.")
    default:
        return day > 30
            ? DailyMessage(heading: "Beyond the challenge.", body: "You finished and kept going. That's not a challenge anymore — that's a lifestyle.")
            : DailyMessage(heading: "Day \(day).",           body: "Stay focused. Every day you hold is a day that compounds.")
    }
}

// MARK: - DashboardView (Revamped — alive, animated, glassmorphism)

struct DashboardView: View {
    @EnvironmentObject var challenge: ChallengeManager
    @EnvironmentObject var theme: ThemeManager
    @State private var spherePulse     = false
    @State private var showUnlockView  = false
    @State private var messageVisible  = false
    @State private var showInbox       = false
    @State private var animateRing     = false
    @State private var animateStreak   = false
    @State private var showAchievement = false
    @State private var achievementText = ""

    private var todaysMessage: DailyMessage { dailyMessage(for: challenge.currentDay) }

    private var disciplineScore: Int {
        let base = challenge.totalDaysCompleted * 10
        let streakBonus = challenge.currentStreak * 5
        let bypassPenalty = challenge.bypassCount * 3
        let vaultBonus = challenge.vaultItems.filter { $0.decision == .dismissed }.count * 15
        return max(0, base + streakBonus - bypassPenalty + vaultBonus)
    }

    var body: some View {
        ZStack {
            theme.background.ignoresSafeArea()
            AnimatedMeshBackground().environmentObject(theme)

            ScrollView(showsIndicators: false) {
                VStack(spacing: 20) {

                    // MARK: Header
                    HStack(alignment: .center) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("YOUR AURA")
                                .font(.system(size: 10, weight: .semibold, design: .rounded))
                                .foregroundColor(theme.textSecondary)
                                .kerning(2.5)
                            Text("Centsaura")
                                .font(.system(size: 30, weight: .black, design: .rounded))
                                .foregroundColor(theme.textPrimary)
                        }
                        Spacer()
                        HStack(spacing: 12) {
                            // Notification bell
                            Button {
                                SoundManager.shared.tap()
                                showInbox = true
                            } label: {
                                ZStack(alignment: .topTrailing) {
                                    ZStack {
                                        Circle()
                                            .fill(theme.cardBg)
                                            .frame(width: 40, height: 40)
                                            .overlay(Circle().stroke(theme.divider, lineWidth: 1))
                                        Image(systemName: "bell.fill")
                                            .font(.system(size: 17))
                                            .foregroundColor(
                                                challenge.unreadNotificationCount > 0
                                                    ? theme.coral
                                                    : theme.textSecondary
                                            )
                                    }
                                    if challenge.unreadNotificationCount > 0 {
                                        ZStack {
                                            Circle().fill(theme.red).frame(width: 16, height: 16)
                                            Text(challenge.unreadNotificationCount > 9 ? "9+" : "\(challenge.unreadNotificationCount)")
                                                .font(.system(size: 8, weight: .black, design: .rounded))
                                                .foregroundColor(.white)
                                        }
                                        .offset(x: 6, y: -6)
                                    }
                                }
                            }
                            .sheet(isPresented: $showInbox) {
                                NotificationInboxView().environmentObject(challenge)
                            }

                            CentsauraSphere(size: 52)
                                .scaleEffect(spherePulse ? 1.05 : 1.0)
                                .animation(.easeInOut(duration: 2.8).repeatForever(autoreverses: true), value: spherePulse)
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 20)

                    // MARK: Discipline Score Hero
                    VStack(spacing: 6) {
                        Text("DISCIPLINE SCORE")
                            .font(.system(size: 9, weight: .bold, design: .rounded))
                            .foregroundColor(theme.textSecondary)
                            .kerning(2.5)

                        Text("\(disciplineScore)")
                            .font(.system(size: 56, weight: .black, design: .rounded))
                            .foregroundStyle(theme.coralGradient)
                            .shadow(color: theme.coral.opacity(0.4), radius: 24)
                            .scaleEffect(animateStreak ? 1.0 : 0.5)
                            .opacity(animateStreak ? 1 : 0)

                        if challenge.currentStreak > 0 {
                            HStack(spacing: 6) {
                                Image(systemName: "flame.fill")
                                    .font(.system(size: 11))
                                    .foregroundColor(Color(hex: "FFD166"))
                                Text("\(challenge.currentStreak) day streak")
                                    .font(.system(size: 12, weight: .bold, design: .rounded))
                                    .foregroundColor(theme.textSecondary)
                                Text("·")
                                    .foregroundColor(theme.divider)
                                Text("+\(challenge.currentStreak * 5) XP")
                                    .font(.system(size: 12, weight: .bold, design: .rounded))
                                    .foregroundColor(theme.coral)
                            }
                        }
                    }
                    .glassCard()
                    .padding(.horizontal, 20)

                    // MARK: Daily Message Card
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 5) {
                            Image(systemName: "flame.fill")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundColor(theme.coral)
                            Text("TODAY")
                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                .foregroundColor(theme.textSecondary)
                                .kerning(2.5)
                        }
                        Text(todaysMessage.heading)
                            .font(.system(size: 18, weight: .black, design: .rounded))
                            .foregroundColor(theme.coral)
                        Text(todaysMessage.body)
                            .font(.system(size: 15, design: .rounded))
                            .foregroundColor(theme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .lineSpacing(4)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .glassCard()
                    .overlay(alignment: .leading) {
                        RoundedRectangle(cornerRadius: 3)
                            .fill(theme.coralGradient)
                            .frame(width: 3)
                            .padding(.vertical, 24)
                    }
                    .padding(.horizontal, 20)
                    .opacity(messageVisible ? 1 : 0)
                    .offset(y: messageVisible ? 0 : 10)

                    // MARK: Challenge Progress Ring Card
                    HStack(spacing: 20) {
                        // Big progress ring
                        ZStack {
                            // Glow
                            Circle()
                                .fill(theme.coral.opacity(0.06))
                                .frame(width: 140, height: 140)
                                .blur(radius: 20)

                            Circle()
                                .stroke(theme.divider, lineWidth: 8)
                                .frame(width: 110, height: 110)

                            Circle()
                                .trim(from: 0, to: animateRing ? CGFloat(challenge.progress) : 0)
                                .stroke(
                                    AngularGradient(
                                        colors: [theme.coral, Color(hex: "FFD166"), theme.coral],
                                        center: .center
                                    ),
                                    style: StrokeStyle(lineWidth: 8, lineCap: .round)
                                )
                                .frame(width: 110, height: 110)
                                .rotationEffect(.degrees(-90))

                            VStack(spacing: 2) {
                                Text("\(Int(challenge.progress * 100))%")
                                    .font(.system(size: 26, weight: .black, design: .rounded))
                                    .foregroundColor(theme.coral)
                                Text("complete")
                                    .font(.system(size: 9, design: .rounded))
                                    .foregroundColor(theme.textSecondary)
                            }
                        }

                        VStack(alignment: .leading, spacing: 12) {
                            Text("30-DAY CHALLENGE")
                                .font(.system(size: 9, weight: .bold, design: .rounded))
                                .foregroundColor(theme.textSecondary)
                                .kerning(2)

                            HStack(alignment: .bottom, spacing: 4) {
                                Text("\(challenge.currentStreak)")
                                    .font(.system(size: 48, weight: .black, design: .rounded))
                                    .foregroundStyle(theme.coralGradient)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text("days")
                                    Text("clean")
                                }
                                .font(.system(size: 14, weight: .medium, design: .rounded))
                                .foregroundColor(theme.textSecondary)
                                .padding(.bottom, 8)
                            }

                            Text("Day \(challenge.currentDay) of 30 · \(challenge.daysRemaining) left")
                                .font(.system(size: 12, design: .rounded))
                                .foregroundColor(theme.textSecondary)

                            // Progress bar
                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    RoundedRectangle(cornerRadius: 999)
                                        .fill(theme.divider)
                                        .frame(height: 5)
                                    RoundedRectangle(cornerRadius: 999)
                                        .fill(theme.coralGradient)
                                        .frame(width: max(5, geo.size.width * CGFloat(challenge.currentStreak) / 30.0), height: 5)
                                }
                            }
                            .frame(height: 5)
                        }
                    }
                    .glassCard()
                    .padding(.horizontal, 20)

                    // MARK: Stats Row
                    HStack(spacing: 10) {
                        DashStatCard(icon: "calendar", title: "Clean Days", value: "\(challenge.totalDaysCompleted)", color: theme.green)
                        DashStatCard(icon: "bolt.shield", title: "Bypasses", value: "\(challenge.bypassCount)", color: theme.orange)
                        DashStatCard(icon: "star.fill", title: "Aura XP", value: "\(challenge.auraXP)", color: theme.coral)
                    }
                    .padding(.horizontal, 20)

                    // MARK: Aura Level Card
                    HStack(spacing: 16) {
                        ZStack {
                            Circle()
                                .fill(theme.coralGradient)
                                .frame(width: 50, height: 50)
                                .shadow(color: theme.coral.opacity(0.4), radius: 12)
                            Text("\(challenge.auraLevel)")
                                .font(.system(size: 20, weight: .black, design: .rounded))
                                .foregroundColor(theme.textInverted)
                        }

                        VStack(alignment: .leading, spacing: 5) {
                            Text(challenge.auraTitle)
                                .font(.system(size: 16, weight: .bold, design: .rounded))
                                .foregroundColor(theme.textPrimary)
                            Text("Level \(challenge.auraLevel)  ·  \(challenge.xpToNextLevel) XP to next")
                                .font(.system(size: 12, design: .rounded))
                                .foregroundColor(theme.textSecondary)
                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    RoundedRectangle(cornerRadius: 999).fill(theme.divider).frame(height: 4)
                                    RoundedRectangle(cornerRadius: 999)
                                        .fill(theme.coral)
                                        .frame(width: geo.size.width * min(CGFloat(challenge.auraXP % 100) / 100.0, 1.0), height: 4)
                                }
                            }
                            .frame(height: 4)
                        }
                        Spacer()
                    }
                    .glassCard()
                    .padding(.horizontal, 20)

                    // MARK: Bypass Button
                    Button {
                        SoundManager.shared.challengeAccepted()
                        showUnlockView = true
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "lock.open.fill")
                                .font(.system(size: 15))
                            Text("Attempt a Bypass")
                                .font(.system(size: 17, weight: .bold, design: .rounded))
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 56)
                        .background(theme.coralGradient)
                        .foregroundColor(theme.textInverted)
                        .cornerRadius(16)
                        .shadow(color: theme.coral.opacity(0.4), radius: 20, x: 0, y: 8)
                    }
                    .padding(.horizontal, 20)
                    .sheet(isPresented: $showUnlockView) {
                        UnlockView().environmentObject(challenge)
                    }

                    Spacer(minLength: 120)
                }
            }

            // MARK: Achievement Popup
            if showAchievement {
                VStack {
                    Spacer()
                    HStack(spacing: 12) {
                        Image(systemName: "star.fill")
                            .font(.system(size: 20))
                            .foregroundColor(Color(hex: "FFD166"))
                        Text(achievementText)
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .foregroundColor(theme.textPrimary)
                    }
                    .padding(.horizontal, 24)
                    .padding(.vertical, 16)
                    .background(.ultraThinMaterial)
                    .cornerRadius(20)
                    .overlay(
                        RoundedRectangle(cornerRadius: 20)
                            .stroke(Color(hex: "FFD166").opacity(0.3), lineWidth: 1)
                    )
                    .shadow(color: Color(hex: "FFD166").opacity(0.2), radius: 20)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .padding(.bottom, 100)
                }
                .zIndex(100)
            }
        }
        .onAppear {
            spherePulse = true
            withAnimation(.easeOut(duration: 0.5).delay(0.12)) { messageVisible = true }
            withAnimation(.spring(response: 0.6, dampingFraction: 0.6).delay(0.3)) { animateStreak = true }
            withAnimation(.easeOut(duration: 1.2).delay(0.5)) { animateRing = true }

            // Show achievement popup if streak milestone
            checkAchievementPopup()
        }
    }

    private func checkAchievementPopup() {
        let s = challenge.currentStreak
        let milestones = [3, 7, 14, 21, 30]
        if milestones.contains(s) {
            achievementText = "\(s) days without impulse buys · +\(s * 5) Discipline XP"
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                SoundManager.shared.achievementUnlocked()
                withAnimation(.spring()) { showAchievement = true }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 5.0) {
                withAnimation { showAchievement = false }
            }
        }
    }
}

// MARK: - Dashboard Stat Card
private struct DashStatCard: View {
    let icon: String
    let title: String
    let value: String
    let color: Color
    @EnvironmentObject var theme: ThemeManager

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(color)
            Text(value)
                .font(.system(size: 22, weight: .black, design: .rounded))
                .foregroundColor(theme.textPrimary)
            Text(title)
                .font(.system(size: 9, weight: .semibold, design: .rounded))
                .foregroundColor(theme.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .background(theme.cardBg)
        .cornerRadius(16)
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(theme.divider, lineWidth: 1)
        )
    }
}

// MARK: - Notification Inbox View

struct NotificationInboxView: View {
    @EnvironmentObject var challenge: ChallengeManager
    @Environment(\.dismiss) var dismiss

    var body: some View {
        ZStack {
            Color.centsauraBackground.ignoresSafeArea()

            VStack(spacing: 0) {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Inbox")
                            .font(.system(size: 26, weight: .black, design: .rounded))
                            .foregroundColor(.centsauraTextPrimary)
                        if challenge.unreadNotificationCount > 0 {
                            Text("\(challenge.unreadNotificationCount) unread")
                                .font(.system(size: 12, design: .rounded))
                                .foregroundColor(.centsauraCoral)
                        }
                    }
                    Spacer()
                    Button { dismiss() } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 24))
                            .foregroundColor(Color(hex: "3A3836"))
                    }
                }
                .padding(.horizontal, 24)
                .padding(.top, 28)
                .padding(.bottom, 20)

                if challenge.appNotifications.isEmpty {
                    Spacer()
                    VStack(spacing: 14) {
                        ZStack {
                            Circle()
                                .fill(Color.centsauraCardBg)
                                .frame(width: 72, height: 72)
                                .overlay(Circle().stroke(Color.centsauraDivider, lineWidth: 1))
                            Image(systemName: "bell.slash")
                                .font(.system(size: 28))
                                .foregroundColor(Color(hex: "3A3836"))
                        }
                        Text("No notifications yet")
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                            .foregroundColor(.centsauraTextSecondary)
                    }
                    Spacer()
                } else {
                    ScrollView(showsIndicators: false) {
                        VStack(spacing: 8) {
                            ForEach(challenge.appNotifications) { notification in
                                NotificationRow(notification: notification)
                            }
                        }
                        .padding(.horizontal, 20)
                        .padding(.bottom, 40)
                    }
                }
            }
        }
        .onAppear {
            challenge.markAllNotificationsRead()
        }
    }
}

// MARK: - Notification Row

struct NotificationRow: View {
    let notification: AppNotification

    private var icon: String {
        switch notification.category {
        case .punishment:  return "exclamationmark.triangle.fill"
        case .devMessage:  return "megaphone.fill"
        case .achievement: return "star.fill"
        }
    }

    private var iconColor: Color {
        switch notification.category {
        case .punishment:  return .orange
        case .devMessage:  return .centsauraCoral
        case .achievement: return .centsauraGold
        }
    }

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            ZStack {
                Circle()
                    .fill(iconColor.opacity(notification.isRead ? 0.07 : 0.16))
                    .frame(width: 44, height: 44)
                    .overlay(Circle().stroke(iconColor.opacity(notification.isRead ? 0.08 : 0.2), lineWidth: 1))
                Image(systemName: icon)
                    .font(.system(size: 17))
                    .foregroundColor(notification.isRead ? iconColor.opacity(0.4) : iconColor)
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .top) {
                    Text(notification.title)
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundColor(notification.isRead ? .centsauraTextSecondary : .centsauraTextPrimary)
                    Spacer()
                    if !notification.isRead {
                        Circle()
                            .fill(Color.centsauraCoral)
                            .frame(width: 7, height: 7)
                            .padding(.top, 4)
                    }
                }
                Text(notification.body)
                    .font(.system(size: 13, design: .rounded))
                    .foregroundColor(.centsauraTextSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .lineSpacing(2)
                Text(timeAgo(notification.date))
                    .font(.system(size: 11, design: .rounded))
                    .foregroundColor(Color(hex: "3A3836"))
                    .padding(.top, 2)
            }
        }
        .padding(14)
        .background(notification.isRead ? Color.centsauraCardBg : Color.centsauraCoral.opacity(0.04))
        .cornerRadius(16)
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(
                    notification.isRead ? Color.centsauraDivider : Color.centsauraCoral.opacity(0.18),
                    lineWidth: 1
                )
        )
    }

    private func timeAgo(_ date: Date) -> String {
        let s = Int(Date().timeIntervalSince(date))
        if s < 60    { return "just now" }
        if s < 3600  { return "\(s / 60)m ago" }
        if s < 86400 { return "\(s / 3600)h ago" }
        return "\(s / 86400)d ago"
    }
}
