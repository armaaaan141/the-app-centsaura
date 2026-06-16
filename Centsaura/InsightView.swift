import SwiftUI
import Charts

struct InsightView: View {
    @EnvironmentObject var report: WeeklyReportManager
    @EnvironmentObject var challenge: ChallengeManager

    @State private var stats: AllTimeStats = .empty
    @State private var reasons: [ReasonStat] = []
    @State private var loaded = false
    @State private var showReportSheet = false

    private var trend: [WeeklyReportSnapshot] {
        // Snapshots are stored newest first; the chart reads oldest -> newest.
        report.snapshots.reversed()
    }

    private var hasAnyData: Bool {
        stats.totalAttempts > 0 || report.snapshots.contains(where: { $0.hasActivity })
    }

    var body: some View {
        ZStack {
            Color.centsauraBackground.ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 22) {
                    header

                    if hasAnyData {
                        trendSection
                        allTimeStatsRow
                        if !reasons.isEmpty { reasonBreakdown }
                        bypassSection
                        weeklyReportSection
                    } else {
                        emptyState
                    }

                    Spacer(minLength: 110)
                }
                .padding(.horizontal, 20)
                .padding(.top, 70)
            }
        }
        .preferredColorScheme(.dark)
        .onAppear(perform: loadIfNeeded)
        .sheet(isPresented: $showReportSheet) {
            WeeklyReportSheet().environmentObject(report)
        }
    }

    // MARK: Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("INSIGHT")
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundColor(.centsauraTextSecondary)
                .kerning(3)
            Text("Your money, on the record")
                .font(.system(size: 26, weight: .black, design: .rounded))
                .foregroundColor(.centsauraTextPrimary)
        }
    }

    // MARK: Trend chart

    private var trendSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionLabel("12-WEEK TREND", systemImage: "chart.bar.fill")

            VStack(alignment: .leading, spacing: 6) {
                Text("Purchases blocked per week")
                    .font(.system(size: 13, design: .rounded))
                    .foregroundColor(.centsauraTextSecondary)

                ScrollView(.horizontal, showsIndicators: false) {
                    Chart(trend) { snap in
                        BarMark(
                            x: .value("Week", snap.rangeLabel),
                            y: .value("Blocked", snap.purchasesBlocked)
                        )
                        .foregroundStyle(CentsauraGradients.coral)
                        .cornerRadius(6)
                    }
                    .chartYAxis {
                        AxisMarks(position: .leading) { value in
                            AxisGridLine().foregroundStyle(Color.centsauraDivider)
                            AxisValueLabel {
                                if let n = value.as(Int.self) {
                                    Text("\(n)")
                                        .font(.system(size: 10, design: .rounded))
                                        .foregroundColor(.centsauraTextSecondary)
                                }
                            }
                        }
                    }
                    .chartXAxis {
                        AxisMarks { value in
                            AxisValueLabel {
                                if let label = value.as(String.self) {
                                    Text(label)
                                        .font(.system(size: 9, design: .rounded))
                                        .foregroundColor(.centsauraTextSecondary)
                                }
                            }
                        }
                    }
                    .frame(width: max(CGFloat(trend.count) * 46, 280), height: 180)
                }
            }
            .centsauraCard()
        }
    }

    // MARK: All-time stats

    private var allTimeStatsRow: some View {
        HStack(spacing: 12) {
            CentsauraStatCard(
                title: "Kept all-time",
                value: WeeklyReportFormat.money(stats.budgetSaved),
                subtitle: "money in your pocket"
            )
            CentsauraStatCard(
                title: "Peak hour",
                value: stats.peakHourLabel ?? "Not yet",
                subtitle: "most attempts"
            )
        }
    }

    // MARK: Reason breakdown

    private var reasonBreakdown: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionLabel("WHY YOU REACH FOR IT", systemImage: "brain.head.profile")

            VStack(spacing: 12) {
                ForEach(reasons) { item in
                    VStack(spacing: 6) {
                        HStack {
                            Text(item.label)
                                .font(.system(size: 14, weight: .semibold, design: .rounded))
                                .foregroundColor(.centsauraTextPrimary)
                            Spacer()
                            Text("\(item.count)")
                                .font(.system(size: 14, weight: .bold, design: .rounded))
                                .foregroundColor(.centsauraCoral)
                        }
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule()
                                    .fill(Color.centsauraDivider)
                                    .frame(height: 6)
                                Capsule()
                                    .fill(CentsauraGradients.coral)
                                    .frame(width: geo.size.width * item.fraction, height: 6)
                            }
                        }
                        .frame(height: 6)
                    }
                }
            }
            .centsauraCard()
        }
    }

    // MARK: Bypasses vs clean days

    private var bypassSection: some View {
        HStack(spacing: 12) {
            CentsauraStatCard(
                title: "Clean days",
                value: "\(challenge.totalDaysCompleted)",
                subtitle: "days completed"
            )
            CentsauraStatCard(
                title: "Bypasses",
                value: "\(challenge.bypassCount)",
                subtitle: "attempts to break out"
            )
        }
    }

    // MARK: Weekly report card

    @ViewBuilder
    private var weeklyReportSection: some View {
        if let latest = report.latest {
            VStack(alignment: .leading, spacing: 14) {
                sectionLabel("SHARE YOUR WEEK", systemImage: "square.and.arrow.up")
                WeeklyReportFeedCard(
                    snapshot: latest,
                    unseen: report.hasUnseenReport,
                    action: { showReportSheet = true }
                )
            }
        }
    }

    // MARK: Empty state

    private var emptyState: some View {
        VStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(Color.centsauraCoral.opacity(0.12))
                    .frame(width: 88, height: 88)
                Image(systemName: "chart.line.uptrend.xyaxis")
                    .font(.system(size: 36, weight: .semibold))
                    .foregroundColor(.centsauraCoral)
            }
            Text("No insight yet")
                .font(.system(size: 20, weight: .bold, design: .rounded))
                .foregroundColor(.centsauraTextPrimary)
            Text("Once a blocked app asks you to think twice, the cost of every impulse shows up here - trends, triggers, and what you kept.")
                .multilineTextAlignment(.center)
                .font(.system(size: 14, design: .rounded))
                .foregroundColor(.centsauraTextSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
        .padding(.horizontal, 12)
    }

    // MARK: Helpers

    private func sectionLabel(_ text: String, systemImage: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: systemImage)
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(.centsauraCoral)
            Text(text)
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundColor(.centsauraTextSecondary)
                .kerning(2)
        }
    }

    private func loadIfNeeded() {
        report.markLatestSeen()
        guard !loaded else { return }
        loaded = true

        let store = CostReceiptStore()
        let events = store.allEvents()

        var totalSaved = 0.0
        var hourCounts: [Int: Int] = [:]
        var reasonCounts: [String: Int] = [:]
        let cal = Calendar.current

        for e in events {
            hourCounts[cal.component(.hour, from: e.occurredAt), default: 0] += 1
            if e.outcome != CostOutcome.proceeded.rawValue {
                totalSaved += store.monthlyBudget(forKey: e.tokenKey) ?? 0
            }
            if let r = e.reason, !r.isEmpty { reasonCounts[r, default: 0] += 1 }
        }

        let peak = hourCounts.max { $0.value < $1.value }?.key
        stats = AllTimeStats(
            totalAttempts: events.count,
            budgetSaved: totalSaved,
            peakHourLabel: peak.map { "\(WeeklyReportSnapshot.formatHour($0))" }
        )

        let maxCount = reasonCounts.values.max() ?? 1
        reasons = reasonCounts
            .sorted { $0.value > $1.value }
            .map { ReasonStat(label: $0.key, count: $0.value, fraction: Double($0.value) / Double(maxCount)) }
    }
}

// MARK: - Loaded data models

private struct AllTimeStats {
    let totalAttempts: Int
    let budgetSaved: Double
    let peakHourLabel: String?

    static let empty = AllTimeStats(totalAttempts: 0, budgetSaved: 0, peakHourLabel: nil)
}

private struct ReasonStat: Identifiable {
    var id: String { label }
    let label: String
    let count: Int
    let fraction: Double
}
