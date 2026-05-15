import SwiftUI

struct JournalView: View {
    @EnvironmentObject var challenge: ChallengeManager
    @State private var showNewEntry = false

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
                .padding(.horizontal, 20)
                .padding(.top, 20)
                .padding(.bottom, 16)

                if challenge.journalEntries.isEmpty {
                    Spacer()
                    VStack(spacing: 18) {
                        CentsauraSphere(size: 70)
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
            }
        }
        .sheet(isPresented: $showNewEntry) {
            NewJournalEntrySheet().environmentObject(challenge)
        }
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
                    Text(entry.mood)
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

    @State private var selectedMood = "😐"
    @State private var temptation = 3
    @State private var note = ""

    let moods = ["😌", "😐", "😤", "😰", "🤑", "💪", "🥳"]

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
                    HStack(spacing: 8) {
                        ForEach(moods, id: \.self) { mood in
                            Button { selectedMood = mood } label: {
                                Text(mood)
                                    .font(.system(size: 26))
                                    .padding(9)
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
                                    .scaleEffect(selectedMood == mood ? 1.08 : 1.0)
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
