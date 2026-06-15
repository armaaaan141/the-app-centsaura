import SwiftUI

struct JournalView: View {
    @EnvironmentObject var challenge: ChallengeManager
    @State private var showNewEntry = false
    @State private var selectedTab: JournalTab = .log

    enum JournalTab { case log, insights }

    var body: some View {
        ZStack {
            Color.centsauraBackground.ignoresSafeArea()

            VStack(spacing: 0) {

                // MARK: Header
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("JOURNAL")
                            .font(.system(size: 10, weight: .semibold, design: .rounded))
                            .foregroundColor(.centsauraTextSecondary)
                            .kerning(2.5)
                        Text("Reflect & grow")
                            .font(.system(size: 26, weight: .black, design: .rounded))
                            .foregroundColor(.centsauraTextPrimary)
                    }
                    Spacer()
                    if selectedTab == .log {
                        Button { showNewEntry = true } label: {
                            ZStack {
                                Circle()
                                    .fill(CentsauraGradients.coral)
                                    .frame(width: 40, height: 40)
                                    .coralGlow()
                                Image(systemName: "plus")
                                    .font(.system(size: 17, weight: .bold))
                                    .foregroundColor(Color.centsauraTextInverted)
                            }
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 20)
                .padding(.bottom, 12)

                // MARK: Segmented Picker
                Picker("", selection: $selectedTab) {
                    Text("Log").tag(JournalTab.log)
                    Text("Insights").tag(JournalTab.insights)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 20)
                .padding(.bottom, 16)

                // MARK: Content
                if selectedTab == .log {
                    if challenge.journalEntries.isEmpty {
                        Spacer()
                        VStack(spacing: 18) {
                            Image("CentsauraLogo")
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .frame(width: 70, height: 70)
                            VStack(spacing: 6) {
                                Text("No entries yet")
                                    .font(.system(size: 18, weight: .bold, design: .rounded))
                                    .foregroundColor(.centsauraTextPrimary)
                                Text("Log how you're feeling about\nyour spending journey.")
                                    .font(.system(size: 14, design: .rounded))
                                    .foregroundColor(.centsauraTextSecondary)
                                    .multilineTextAlignment(.center)
                                    .lineSpacing(2)
                            }
                            Button { showNewEntry = true } label: {
                                Text("Write first entry").primaryButtonStyle()
                            }
                            .padding(.horizontal, 40)
                            .padding(.top, 4)
                        }
                        Spacer()
                    } else {
                        ScrollView(showsIndicators: false) {
                            VStack(spacing: 8) {
                                ForEach(challenge.journalEntries) { entry in
                                    JournalEntryRow(entry: entry)
                                }
                            }
                            .padding(.horizontal, 20)
                            .padding(.bottom, 120)
                        }
                    }
                } else {
                    JournalInsightsView().environmentObject(challenge)
                }
            }
        }
        .sheet(isPresented: $showNewEntry) {
            NewJournalEntrySheet().environmentObject(challenge)
        }
    }
}

// MARK: - Journal Insights View

struct JournalInsightsView: View {
    @EnvironmentObject var challenge: ChallengeManager

    private let weekdays = ["S", "M", "T", "W", "T", "F", "S"]

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 16) {

                if challenge.journalEntries.isEmpty {
                    VStack(spacing: 12) {
                        Spacer().frame(height: 40)
                        Image(systemName: "chart.bar.xaxis")
                            .font(.system(size: 40))
                            .foregroundColor(.centsauraTextSecondary)
                        Text("Add journal entries to see your patterns.")
                            .font(.system(size: 15, design: .rounded))
                            .foregroundColor(.centsauraTextSecondary)
                            .multilineTextAlignment(.center)
                    }
                } else {

                    // ── Stat row ──────────────────────────────────────────
                    HStack(spacing: 8) {
                        insightStat(value: "\(challenge.journalEntries.count)", label: "entries")
                        insightStat(
                            value: String(format: "%.1f", challenge.avgTemptationThisWeek > 0 ? challenge.avgTemptationThisWeek : Double(challenge.journalEntries.first?.temptationLevel ?? 0)),
                            label: "avg\ntemptation"
                        )
                        insightStat(value: "\(challenge.bypassesThisWeek)", label: "bypasses\nthis week")
                        insightStat(value: "\(challenge.copingWinsCount)", label: "coping\nwins")
                    }
                    .padding(.horizontal, 20)

                    // ── Weekly temptation bar chart ───────────────────────
                    VStack(alignment: .leading, spacing: 12) {
                        Text("TEMPTATION BY DAY")
                            .font(.system(size: 10, weight: .semibold, design: .rounded))
                            .foregroundColor(.centsauraTextSecondary)
                            .kerning(2)

                        let byDay = challenge.temptationByWeekday
                        let maxVal = byDay.max() ?? 1

                        HStack(alignment: .bottom, spacing: 6) {
                            ForEach(0..<7, id: \.self) { i in
                                VStack(spacing: 4) {
                                    ZStack(alignment: .bottom) {
                                        RoundedRectangle(cornerRadius: 5)
                                            .fill(Color.centsauraDivider)
                                            .frame(height: 80)
                                        if byDay[i] > 0 {
                                            RoundedRectangle(cornerRadius: 5)
                                                .fill(byDay[i] >= 4 ? Color.centsauraCoral : Color.centsauraCoral.opacity(0.35 + byDay[i] * 0.1))
                                                .frame(height: CGFloat(byDay[i] / max(maxVal, 1)) * 80)
                                        }
                                    }
                                    .frame(maxWidth: .infinity)
                                    Text(weekdays[i])
                                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                                        .foregroundColor(.centsauraTextSecondary)
                                }
                            }
                        }
                    }
                    .centsauraCard()
                    .padding(.horizontal, 20)

                    // ── Mood trend (last 14 entries) ──────────────────────
                    if challenge.journalEntries.count >= 3 {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("MOOD TREND")
                                .font(.system(size: 10, weight: .semibold, design: .rounded))
                                .foregroundColor(.centsauraTextSecondary)
                                .kerning(2)

                            let recent = Array(challenge.journalEntries.prefix(14).reversed())
                            let scores = recent.map { challenge.moodScore($0.mood) }

                            GeometryReader { geo in
                                let w = geo.size.width
                                let h: CGFloat = 60
                                let step = scores.count > 1 ? w / CGFloat(scores.count - 1) : w
                                let points: [CGPoint] = scores.enumerated().map { idx, score in
                                    CGPoint(x: CGFloat(idx) * step, y: h - (CGFloat(score - 1) / 4.0) * h)
                                }

                                ZStack {
                                    Path { path in
                                        guard points.count > 1 else { return }
                                        path.move(to: CGPoint(x: points[0].x, y: h))
                                        path.addLine(to: points[0])
                                        for p in points.dropFirst() { path.addLine(to: p) }
                                        path.addLine(to: CGPoint(x: points.last!.x, y: h))
                                        path.closeSubpath()
                                    }
                                    .fill(Color.centsauraGold.opacity(0.10))

                                    Path { path in
                                        guard points.count > 1 else { return }
                                        path.move(to: points[0])
                                        for p in points.dropFirst() { path.addLine(to: p) }
                                    }
                                    .stroke(Color.centsauraGold, lineWidth: 2)

                                    ForEach(points.indices, id: \.self) { i in
                                        Circle()
                                            .fill(Color.centsauraGold)
                                            .frame(width: 6, height: 6)
                                            .position(points[i])
                                    }
                                }
                                .frame(height: h)
                            }
                            .frame(height: 60)

                            HStack {
                                Text("😰 low")
                                    .font(.system(size: 10, design: .rounded))
                                    .foregroundColor(.centsauraTextSecondary)
                                Spacer()
                                Text("😌 high")
                                    .font(.system(size: 10, design: .rounded))
                                    .foregroundColor(.centsauraTextSecondary)
                            }
                        }
                        .centsauraCard()
                        .padding(.horizontal, 20)
                    }

                    // ── Hardest day callout ───────────────────────────────
                    if let hardestDay = challenge.hardestWeekdayName {
                        HStack(spacing: 12) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundColor(.centsauraCoral)
                                .font(.system(size: 18))
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Toughest day: \(hardestDay)")
                                    .font(.system(size: 14, weight: .bold, design: .rounded))
                                    .foregroundColor(.centsauraTextPrimary)
                                Text("Plan ahead — avoid triggers on \(hardestDay)s.")
                                    .font(.system(size: 12, design: .rounded))
                                    .foregroundColor(.centsauraTextSecondary)
                            }
                            Spacer()
                        }
                        .centsauraCard()
                        .padding(.horizontal, 20)
                    }
                }

                Spacer().frame(height: 120)
            }
            .padding(.top, 4)
        }
    }

    @ViewBuilder
    private func insightStat(value: String, label: String) -> some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.system(size: 22, weight: .black, design: .rounded))
                .foregroundColor(.centsauraTextPrimary)
            Text(label)
                .font(.system(size: 10, design: .rounded))
                .foregroundColor(.centsauraTextSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .background(Color.centsauraCardBg)
        .cornerRadius(16)
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.centsauraDivider, lineWidth: 1))
    }
}

// MARK: - Entry Row

struct JournalEntryRow: View {
    let entry: JournalEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                // Mood badge
                ZStack {
                    Circle()
                        .fill(Color.centsauraCardElevated)
                        .frame(width: 44, height: 44)
                    Text(entry.mood.emoji)
                        .font(.system(size: 24))
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(entry.date.formatted(date: .abbreviated, time: .shortened))
                        .font(.system(size: 12, design: .rounded))
                        .foregroundColor(.centsauraTextSecondary)

                    // Temptation dots
                    HStack(spacing: 4) {
                        ForEach(0..<5) { i in
                            RoundedRectangle(cornerRadius: 2)
                                .fill(i < entry.temptationLevel ? Color.centsauraCoral : Color.centsauraDivider)
                                .frame(width: 14, height: 5)
                        }
                        Text("temptation")
                            .font(.system(size: 10, design: .rounded))
                            .foregroundColor(.centsauraTextSecondary)
                    }
                }
                Spacer()
            }

            if !entry.note.isEmpty {
                Text(entry.note)
                    .font(.system(size: 14, design: .rounded))
                    .foregroundColor(.centsauraTextPrimary)
                    .lineLimit(3)
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .centsauraCard()
    }
}

// MARK: - New Entry Sheet

struct NewJournalEntrySheet: View {
    @EnvironmentObject var challenge: ChallengeManager
    @Environment(\.dismiss) var dismiss

    @State private var selectedMood: EmotionTag = .neutral
    @State private var temptation = 3
    @State private var note = ""

    var body: some View {
        ZStack {
            Color.centsauraDarkBg.ignoresSafeArea()

            VStack(spacing: 24) {

                // Sheet handle
                RoundedRectangle(cornerRadius: 3)
                    .fill(Color.centsauraDivider)
                    .frame(width: 36, height: 4)
                    .padding(.top, 12)

                // Header
                HStack {
                    Text("New Entry")
                        .font(.system(size: 22, weight: .black, design: .rounded))
                        .foregroundColor(.centsauraTextPrimary)
                    Spacer()
                    Button { dismiss() } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 24))
                            .foregroundColor(Color.centsauraTextSecondary.opacity(0.45))
                    }
                }

                // Mood picker
                VStack(alignment: .leading, spacing: 10) {
                    Text("How are you feeling?")
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundColor(.centsauraTextSecondary)
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                        ForEach(EmotionTag.allCases, id: \.self) { mood in
                            Button { selectedMood = mood } label: {
                                VStack(spacing: 4) {
                                    Text(mood.emoji).font(.system(size: 26))
                                    Text(mood.label)
                                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                                        .foregroundColor(selectedMood == mood ? .centsauraCoral : .centsauraTextSecondary)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(
                                    selectedMood == mood
                                        ? Color.centsauraCoral.opacity(0.16)
                                        : Color.centsauraCardBg
                                )
                                .cornerRadius(12)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12)
                                        .stroke(
                                            selectedMood == mood ? Color.centsauraCoral.opacity(0.45) : Color.centsauraDivider,
                                            lineWidth: 1.5
                                        )
                                )
                                .scaleEffect(selectedMood == mood ? 1.04 : 1.0)
                                .animation(.spring(response: 0.3, dampingFraction: 0.7), value: selectedMood)
                            }
                        }
                    }
                }

                // Temptation level
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("Temptation level")
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .foregroundColor(.centsauraTextSecondary)
                        Spacer()
                        Text("\(temptation) / 5")
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .foregroundColor(.centsauraCoral)
                    }
                    HStack(spacing: 8) {
                        ForEach(1..<6) { i in
                            Button { withAnimation(.spring(response: 0.25)) { temptation = i } } label: {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 10)
                                        .fill(i <= temptation ? Color.centsauraCoral : Color.centsauraCardBg)
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 10)
                                                .stroke(i <= temptation ? Color.centsauraCoral : Color.centsauraDivider, lineWidth: 1)
                                        )
                                    Text("\(i)")
                                        .font(.system(size: 15, weight: .bold, design: .rounded))
                                        .foregroundColor(i <= temptation ? Color.centsauraTextInverted : .centsauraTextSecondary)
                                }
                                .frame(maxWidth: .infinity)
                                .frame(height: 44)
                            }
                        }
                    }
                }

                // Note
                VStack(alignment: .leading, spacing: 10) {
                    Text("Notes (optional)")
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundColor(.centsauraTextSecondary)
                    ZStack(alignment: .topLeading) {
                        if note.isEmpty {
                            Text("What's on your mind...")
                                .foregroundColor(.centsauraTextSecondary.opacity(0.45))
                                .font(.system(size: 15, design: .rounded))
                                .padding(14)
                        }
                        TextEditor(text: $note)
                            .foregroundColor(.centsauraTextPrimary)
                            .font(.system(size: 15, design: .rounded))
                            .frame(height: 100)
                            .padding(10)
                            .scrollContentBackground(.hidden)
                    }
                    .background(Color.centsauraCardBg)
                    .cornerRadius(14)
                    .overlay(
                        RoundedRectangle(cornerRadius: 14)
                            .stroke(note.isEmpty ? Color.centsauraDivider : Color.centsauraCoral.opacity(0.35), lineWidth: 1.5)
                    )
                }

                Button {
                    challenge.addJournalEntry(mood: selectedMood, temptationLevel: temptation, note: note)
                    dismiss()
                } label: {
                    Text("Save Entry").primaryButtonStyle()
                }

                Spacer()
            }
            .padding(.horizontal, 24)
        }
    }
}
