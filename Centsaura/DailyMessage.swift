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

// MARK: - DashboardView

struct DashboardView: View {
    @EnvironmentObject var challenge: ChallengeManager
    @EnvironmentObject var report: WeeklyReportManager
    @State private var spherePulse    = false
    @State private var showUnlockView = false
    @State private var messageVisible = false
    @State private var showInbox      = false
    @State private var showReport     = false

    private var todaysMessage: DailyMessage { dailyMessage(for: challenge.currentDay) }

    var body: some View {
        ZStack {
            Color.centsauraBackground.ignoresSafeArea()

            // Full-bleed coral hero gradient — edge to edge from top of screen
            LinearGradient(
                colors: [Color.centsauraCoral.opacity(0.13), Color.clear],
                startPoint: .top,
                endPoint: UnitPoint(x: 0.5, y: 0.42)
            )
            .ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 18) {

                    // MARK: Header
                    HStack(alignment: .center) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("YOUR AURA")
                                .font(.system(size: 10, weight: .semibold, design: .rounded))
                                .foregroundColor(.centsauraTextSecondary)
                                .kerning(2.5)
                            Text("Centsaura")
                                .font(.system(size: 30, weight: .black, design: .rounded))
                                .foregroundColor(.centsauraTextPrimary)
                        }
                        Spacer()
                        HStack(spacing: 12) {
                            // Notification bell
                            Button { showInbox = true } label: {
                                ZStack(alignment: .topTrailing) {
                                    ZStack {
                                        Circle()
                                            .fill(Color.centsauraCardBg)
                                            .frame(width: 40, height: 40)
                                            .overlay(Circle().stroke(Color.centsauraDivider, lineWidth: 1))
                                        Image(systemName: "bell.fill")
                                            .font(.system(size: 17))
                                            .foregroundColor(
                                                challenge.unreadNotificationCount > 0
                                                    ? .centsauraCoral
                                                    : .centsauraTextSecondary.opacity(0.55)
                                            )
                                    }
                                    if challenge.unreadNotificationCount > 0 {
                                        ZStack {
                                            Circle().fill(Color.red).frame(width: 16, height: 16)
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

                            Image("CentsauraLogo")
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .frame(width: 52, height: 52)
                                .scaleEffect(spherePulse ? 1.05 : 1.0)
                                .animation(.easeInOut(duration: 2.8).repeatForever(autoreverses: true), value: spherePulse)
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 20)

                    // MARK: Daily Message Card
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 5) {
                            Image(systemName: "flame.fill")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundColor(.centsauraCoral)
                            Text("TODAY")
                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                .foregroundColor(.centsauraTextSecondary)
                                .kerning(2.5)
                        }
                        Text(todaysMessage.heading)
                            .font(.system(size: 17, weight: .black, design: .rounded))
                            .foregroundColor(.centsauraCoral)
                        Text(todaysMessage.body)
                            .font(.system(size: 14, design: .rounded))
                            .foregroundColor(.centsauraTextSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .lineSpacing(3)
                    }
                    .padding(18)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.centsauraCardBg)
                    .cornerRadius(20)
                    .overlay(
                        RoundedRectangle(cornerRadius: 20)
                            .stroke(Color.centsauraDivider, lineWidth: 1)
                    )
                    .overlay(alignment: .leading) {
                        // Left accent bar
                        RoundedRectangle(cornerRadius: 3)
                            .fill(LinearGradient(colors: [.centsauraCoral, .centsauraCoralDeep], startPoint: .top, endPoint: .bottom))
                            .frame(width: 3)
                            .padding(.vertical, 20)
                    }
                    .shadow(color: .black.opacity(0.45), radius: 14, x: 0, y: 5)
                    .padding(.horizontal, 20)
                    .opacity(messageVisible ? 1 : 0)
                    .offset(y: messageVisible ? 0 : 10)
                    .animation(.easeOut(duration: 0.5).delay(0.12), value: messageVisible)

                    // MARK: Streak Hero Card
                    ZStack {
                        RoundedRectangle(cornerRadius: 24)
                            .fill(Color.centsauraCardBg)
                            .overlay(
                                RoundedRectangle(cornerRadius: 24)
                                    .stroke(Color.centsauraCoral.opacity(0.14), lineWidth: 1)
                            )

                        VStack(spacing: 16) {
                            HStack {
                                Text("30-DAY CHALLENGE")
                                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                                    .foregroundColor(.centsauraTextSecondary)
                                    .kerning(2.5)
                                Spacer()
                                Text("Day \(challenge.currentDay) of 30")
                                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                                    .foregroundColor(.centsauraTextSecondary)
                            }

                            HStack(alignment: .bottom, spacing: 8) {
                                Text("\(challenge.currentStreak)")
                                    .font(.system(size: 80, weight: .black, design: .rounded))
                                    .foregroundColor(.centsauraCoral)
                                    .coralGlow()
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("days")
                                    Text("clean")
                                }
                                .font(.system(size: 16, weight: .medium, design: .rounded))
                                .foregroundColor(.centsauraTextSecondary)
                                .padding(.bottom, 14)

                                Spacer()

                                // Progress ring
                                ZStack {
                                    Circle()
                                        .stroke(Color.centsauraDivider, lineWidth: 4)
                                        .frame(width: 52, height: 52)
                                    Circle()
                                        .trim(from: 0, to: CGFloat(challenge.progress))
                                        .stroke(Color.centsauraCoral, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                                        .frame(width: 52, height: 52)
                                        .rotationEffect(.degrees(-90))
                                        .coralGlow()
                                    Text("\(Int(challenge.progress * 100))%")
                                        .font(.system(size: 11, weight: .bold, design: .rounded))
                                        .foregroundColor(.centsauraCoral)
                                }
                                .padding(.bottom, 10)
                            }

                            // Progress bar
                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    RoundedRectangle(cornerRadius: 999)
                                        .fill(Color.centsauraDivider)
                                        .frame(height: 5)
                                    RoundedRectangle(cornerRadius: 999)
                                        .fill(LinearGradient(colors: [.centsauraCoral, .centsauraCoralDeep], startPoint: .leading, endPoint: .trailing))
                                        .frame(width: max(5, geo.size.width * CGFloat(challenge.currentStreak) / 30.0), height: 5)
                                        .coralGlow()
                                }
                            }
                            .frame(height: 5)
                        }
                        .padding(24)
                    }
                    .padding(.horizontal, 20)
                    .shadow(color: Color.centsauraCoral.opacity(0.12), radius: 24, x: 0, y: 8)

                    // MARK: Stats Row
                    HStack(spacing: 10) {
                        CentsauraStatCard(title: "Clean Days", value: "\(challenge.totalDaysCompleted)", subtitle: "completed")
                        CentsauraStatCard(title: "Bypasses",   value: "\(challenge.bypassCount)",        subtitle: "total")
                        CentsauraStatCard(title: "Aura XP",    value: "\(challenge.auraXP)",             subtitle: "points")
                    }
                    .padding(.horizontal, 20)

                    // MARK: Weekly Report
                    if let latest = report.latest {
                        WeeklyReportFeedCard(snapshot: latest, unseen: report.hasUnseenReport) {
                            showReport = true
                        }
                        .padding(.horizontal, 20)
                    }

                    // MARK: Aura Level Card
                    HStack(spacing: 16) {
                        ZStack {
                            Circle()
                                .fill(CentsauraGradients.coral)
                                .frame(width: 50, height: 50)
                                .coralGlow()
                            Text("\(challenge.auraLevel)")
                                .font(.system(size: 20, weight: .black, design: .rounded))
                                .foregroundColor(.centsauraTextInverted)
                        }

                        VStack(alignment: .leading, spacing: 5) {
                            Text(challenge.auraTitle)
                                .font(.system(size: 16, weight: .bold, design: .rounded))
                                .foregroundColor(.centsauraTextPrimary)
                            Text("Level \(challenge.auraLevel)  ·  \(challenge.xpToNextLevel) XP to next")
                                .font(.system(size: 12, design: .rounded))
                                .foregroundColor(.centsauraTextSecondary)
                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    RoundedRectangle(cornerRadius: 999).fill(Color.centsauraDivider).frame(height: 4)
                                    RoundedRectangle(cornerRadius: 999)
                                        .fill(Color.centsauraCoral)
                                        .frame(width: geo.size.width * min(CGFloat(challenge.auraXP % 100) / 100.0, 1.0), height: 4)
                                }
                            }
                            .frame(height: 4)
                        }
                        Spacer()
                    }
                    .centsauraCard()
                    .padding(.horizontal, 20)

                    // MARK: Day Grid
                    VStack(alignment: .leading, spacing: 14) {
                        HStack {
                            Text("30-DAY PROGRESS")
                                .font(.system(size: 10, weight: .semibold, design: .rounded))
                                .foregroundColor(.centsauraTextSecondary)
                                .kerning(2.5)
                            Spacer()
                            Text("\(challenge.daysRemaining) days left")
                                .font(.system(size: 12, design: .rounded))
                                .foregroundColor(.centsauraTextSecondary)
                        }
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 5), count: 6), spacing: 5) {
                            ForEach(1...30, id: \.self) { day in
                                DayPill(day: day, currentDay: challenge.currentDay)
                            }
                        }
                    }
                    .centsauraCard()
                    .padding(.horizontal, 20)

                    // MARK: Bypass Button
                    Button { showUnlockView = true } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "lock.open.fill")
                                .font(.system(size: 15))
                            Text("Attempt a Bypass")
                        }
                        .primaryButtonStyle()
                    }
                    .padding(.horizontal, 20)
                    .sheet(isPresented: $showUnlockView) {
                        UnlockView().environmentObject(challenge)
                            .interactiveDismissDisabled()
                    }
                    .sheet(isPresented: $showReport) {
                        WeeklyReportSheet().environmentObject(report)
                    }

                    Spacer(minLength: 120)
                }
            }
        }
        .onAppear {
            spherePulse = true
            withAnimation { messageVisible = true }
        }
    }
}

// MARK: - Day Pill

private struct DayPill: View {
    let day: Int
    let currentDay: Int
    @State private var pulse = false

    private enum PillState { case past, active, future }

    private var state: PillState {
        if day < currentDay  { return .past }
        if day == currentDay { return .active }
        return .future
    }

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8)
                .fill(
                    state == .past   ? Color.centsauraCoral.opacity(0.20) :
                    state == .active ? Color.centsauraCoral.opacity(pulse ? 0.28 : 0.12) :
                                       Color.centsauraCardBg
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(
                            state == .active ? Color.centsauraCoral.opacity(0.75) :
                            state == .past   ? Color.centsauraCoral.opacity(0.15) :
                                              Color.centsauraDivider.opacity(0.6),
                            lineWidth: state == .active ? 1.5 : 1
                        )
                )

            if state == .past {
                Image(systemName: "checkmark")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundColor(Color.centsauraCoral.opacity(0.7))
            } else {
                Text("\(day)")
                    .font(.system(size: 11, weight: state == .future ? .regular : .bold, design: .rounded))
                    .foregroundColor(
                        state == .past   ? .centsauraCoral :
                        state == .active ? .centsauraCoral :
                                           Color.centsauraTextSecondary.opacity(0.25)
                    )
            }
        }
        .frame(height: 36)
        .scaleEffect(state == .active && pulse ? 1.04 : 1.0)
        .shadow(color: state == .active ? Color.centsauraCoral.opacity(0.25) : .clear, radius: 6)
        .onAppear {
            guard state == .active else { return }
            withAnimation(.easeInOut(duration: 1.4).repeatForever(autoreverses: true)) {
                pulse = true
            }
        }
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
                            .foregroundColor(.centsauraTextSecondary.opacity(0.45))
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
                                .foregroundColor(.centsauraTextSecondary.opacity(0.45))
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
                    .foregroundColor(.centsauraTextSecondary.opacity(0.45))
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
