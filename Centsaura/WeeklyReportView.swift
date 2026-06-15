import SwiftUI

// MARK: - Weekly Report UI
//
// A shareable card (same ImageRenderer + share-sheet pattern as the completion
// certificate) plus the sheet that hosts it, lets the user page through the last
// 12 weeks, and share or dismiss. Surfaced from the dashboard feed.

// MARK: Feed entry card

/// Compact teaser shown in the dashboard feed; taps open the full report.
struct WeeklyReportFeedCard: View {
    let snapshot: WeeklyReportSnapshot
    let unseen: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill(CentsauraGradients.coral)
                        .frame(width: 46, height: 46)
                        .coralGlow()
                    Image(systemName: "chart.bar.doc.horizontal.fill")
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundColor(.centsauraTextInverted)
                }

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text("WEEKLY REPORT")
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .foregroundColor(.centsauraTextSecondary)
                            .kerning(2)
                        if unseen {
                            Circle().fill(Color.centsauraCoral).frame(width: 7, height: 7)
                        }
                    }
                    Text(headline)
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundColor(.centsauraTextPrimary)
                    Text(snapshot.rangeLabel)
                        .font(.system(size: 12, design: .rounded))
                        .foregroundColor(.centsauraTextSecondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.centsauraTextSecondary)
            }
            .centsauraCard()
        }
        .buttonStyle(.plain)
    }

    private var headline: String {
        if !snapshot.hasActivity { return "A quiet week — nice." }
        if snapshot.budgetSaved > 0 {
            return "You kept \(WeeklyReportFormat.money(snapshot.budgetSaved)) this week"
        }
        return "\(snapshot.purchasesBlocked) purchase\(snapshot.purchasesBlocked == 1 ? "" : "s") blocked"
    }
}

// MARK: Sheet

struct WeeklyReportSheet: View {
    @EnvironmentObject var report: WeeklyReportManager
    @Environment(\.dismiss) private var dismiss

    @State private var index: Int = 0   // into report.snapshots (0 == latest)

    private var current: WeeklyReportSnapshot? {
        guard report.snapshots.indices.contains(index) else { return report.snapshots.first }
        return report.snapshots[index]
    }

    var body: some View {
        ZStack {
            Color.centsauraBackground.ignoresSafeArea()

            if let snap = current {
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 22) {
                        weekSelector
                        WeeklyReportCard(snapshot: snap)
                            .padding(.horizontal, 4)
                        actions(for: snap)
                        Spacer(minLength: 30)
                    }
                    .padding(20)
                }
            } else {
                emptyState
            }
        }
        .preferredColorScheme(.dark)
        .onAppear { report.markLatestSeen() }
    }

    private var weekSelector: some View {
        HStack {
            Button {
                if index < report.snapshots.count - 1 { index += 1 }   // older
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(index < report.snapshots.count - 1 ? .centsauraTextPrimary : .centsauraTextSecondary.opacity(0.4))
                    .frame(width: 40, height: 40)
            }
            .disabled(index >= report.snapshots.count - 1)

            Spacer()
            VStack(spacing: 2) {
                Text(current?.rangeLabel ?? "")
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundColor(.centsauraTextPrimary)
                if report.snapshots.count > 1 {
                    Text("\(index + 1) of \(report.snapshots.count)")
                        .font(.system(size: 11, design: .rounded))
                        .foregroundColor(.centsauraTextSecondary)
                }
            }
            Spacer()

            Button {
                if index > 0 { index -= 1 }   // newer
            } label: {
                Image(systemName: "chevron.right")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(index > 0 ? .centsauraTextPrimary : .centsauraTextSecondary.opacity(0.4))
                    .frame(width: 40, height: 40)
            }
            .disabled(index <= 0)
        }
    }

    private func actions(for snap: WeeklyReportSnapshot) -> some View {
        VStack(spacing: 12) {
            Button { share(snap) } label: {
                HStack(spacing: 10) {
                    Image(systemName: "square.and.arrow.up")
                    Text("Share")
                }
                .primaryButtonStyle()
            }
            Button { dismiss() } label: {
                Text("Done").ghostButtonStyle()
            }
        }
        .padding(.horizontal, 4)
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "chart.bar.doc.horizontal")
                .font(.system(size: 44))
                .foregroundColor(.centsauraTextSecondary)
            Text("Your first weekly report\narrives next Monday.")
                .multilineTextAlignment(.center)
                .font(.system(size: 16, weight: .semibold, design: .rounded))
                .foregroundColor(.centsauraTextPrimary)
            Button { dismiss() } label: { Text("Done").ghostButtonStyle() }
                .padding(.horizontal, 40)
                .padding(.top, 8)
        }
        .padding(40)
    }

    // MARK: Share (render card → image → activity sheet)

    private func share(_ snap: WeeklyReportSnapshot) {
        let renderer = ImageRenderer(
            content: WeeklyReportCard(snapshot: snap)
                .frame(width: 380)
                .padding(20)
                .background(Color(hex: "0D0D0D"))
        )
        renderer.scale = 3.0
        guard let image = renderer.uiImage else { return }

        let av = UIActivityViewController(activityItems: [image], applicationActivities: nil)
        guard let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let window = scene.keyWindow else { return }
        var root = window.rootViewController
        while let presented = root?.presentedViewController { root = presented }
        guard let top = root else { return }
        if let pop = av.popoverPresentationController {
            pop.sourceView = window
            pop.sourceRect = CGRect(x: window.bounds.midX, y: window.bounds.midY, width: 0, height: 0)
            pop.permittedArrowDirections = []
        }
        top.present(av, animated: true)
    }
}

// MARK: Shareable card

struct WeeklyReportCard: View {
    let snapshot: WeeklyReportSnapshot

    private let coral     = Color(hex: "E8604A")
    private let coralDeep = Color(hex: "B03020")
    private let cardBg    = Color(hex: "0D0D0D")
    private let textPri   = Color(hex: "F5F0EE")
    private let textSec   = Color(hex: "9A8F8C")

    var body: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(LinearGradient(colors: [coralDeep, coral, coralDeep], startPoint: .leading, endPoint: .trailing))
                .frame(height: 5)

            VStack(spacing: 18) {
                // Header
                VStack(spacing: 6) {
                    Text("WEEKLY REPORT")
                        .font(.system(size: 11, weight: .black, design: .rounded))
                        .foregroundStyle(LinearGradient(colors: [coral, Color(hex: "FF8C72"), coral], startPoint: .leading, endPoint: .trailing))
                        .kerning(3)
                    Text(snapshot.rangeLabel)
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundColor(textSec)
                }
                .padding(.top, 26)

                if snapshot.hasActivity {
                    // Hero — money kept
                    VStack(spacing: 4) {
                        Text(WeeklyReportFormat.money(snapshot.budgetSaved))
                            .font(.system(size: 54, weight: .black, design: .rounded))
                            .foregroundStyle(LinearGradient(colors: [textPri, coral], startPoint: .topLeading, endPoint: .bottomTrailing))
                        Text("kept in your pocket")
                            .font(.system(size: 13, design: .rounded))
                            .foregroundColor(textSec)
                    }
                    .padding(.vertical, 4)

                    divider

                    // Stats grid
                    HStack(spacing: 0) {
                        stat(value: "\(snapshot.purchasesBlocked)", label: "Purchases\nblocked")
                        vRule
                        stat(value: "\(snapshot.entryAttempts)", label: "Entry\nattempts")
                    }

                    divider

                    // Insight rows
                    VStack(spacing: 12) {
                        insightRow(icon: "brain.head.profile",
                                   title: "Top impulse",
                                   value: snapshot.topReason ?? "Not logged")
                        insightRow(icon: "clock.fill",
                                   title: "Most attempts",
                                   value: snapshot.peakHourLabel ?? "—")
                    }
                    .padding(.horizontal, 22)
                } else {
                    VStack(spacing: 8) {
                        Image(systemName: "checkmark.seal.fill")
                            .font(.system(size: 40))
                            .foregroundColor(coral)
                        Text("Not a single bypass attempt.\nThat's a clean week.")
                            .multilineTextAlignment(.center)
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                            .foregroundColor(textPri)
                    }
                    .padding(.vertical, 22)
                }

                // Footer
                Text("— Centsaura")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(LinearGradient(colors: [coral, Color(hex: "FF8C72"), coral], startPoint: .leading, endPoint: .trailing))
                    .padding(.bottom, 24)
            }

            Rectangle()
                .fill(LinearGradient(colors: [coralDeep, coral, coralDeep], startPoint: .leading, endPoint: .trailing))
                .frame(height: 5)
        }
        .background(
            ZStack {
                cardBg
                RadialGradient(colors: [coral.opacity(0.16), coral.opacity(0.05), .clear], center: .top, startRadius: 0, endRadius: 260)
            }
        )
        .cornerRadius(16)
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(coral.opacity(0.30), lineWidth: 1))
    }

    private var divider: some View {
        HStack {
            Rectangle().fill(coral.opacity(0.22)).frame(height: 1)
            Circle().fill(coral.opacity(0.5)).frame(width: 5, height: 5)
            Rectangle().fill(coral.opacity(0.22)).frame(height: 1)
        }
        .padding(.horizontal, 20)
    }

    private var vRule: some View {
        Rectangle().fill(Color(hex: "222222")).frame(width: 1, height: 44)
    }

    private func stat(value: String, label: String) -> some View {
        VStack(spacing: 5) {
            Text(value)
                .font(.system(size: 30, weight: .black, design: .rounded))
                .foregroundColor(coral)
            Text(label)
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .multilineTextAlignment(.center)
                .foregroundColor(textSec)
        }
        .frame(maxWidth: .infinity)
    }

    private func insightRow(icon: String, title: String, value: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 14))
                .foregroundColor(coral)
                .frame(width: 22)
            Text(title)
                .font(.system(size: 13, design: .rounded))
                .foregroundColor(textSec)
            Spacer()
            Text(value)
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .foregroundColor(textPri)
                .multilineTextAlignment(.trailing)
        }
    }
}

// MARK: Formatting

enum WeeklyReportFormat {
    static func money(_ amount: Double) -> String {
        if amount.rounded() == amount { return "$\(Int(amount))" }
        return String(format: "$%.2f", amount)
    }
}
