import SwiftUI

// MARK: - Confetti Particle
private struct ConfettiParticle: Identifiable {
    let id    = UUID()
    let x: Double          // 0–1 horizontal start
    let color: Color
    let width: Double
    let height: Double
    let delay: Double
    let duration: Double
    let wobble: Double     // horizontal drift amplitude
    let rotSpeed: Double   // rotations per second

    static func generate(count: Int) -> [ConfettiParticle] {
        let colors: [Color] = [
            Color(hex: "E8604A"),
            Color(hex: "B03020"),
            Color(hex: "FF8C42"),
            Color(hex: "FFD166"),
            .white,
            Color(hex: "FFA07A"),
            Color(hex: "FF6B6B"),
        ]
        return (0..<count).map { _ in
            ConfettiParticle(
                x:        Double.random(in: 0...1),
                color:    colors.randomElement()!,
                width:    Double.random(in: 7...16),
                height:   Double.random(in: 4...9),
                delay:    Double.random(in: 0...3.5),
                duration: Double.random(in: 2.5...5.0),
                wobble:   Double.random(in: 20...60),
                rotSpeed: Double.random(in: 1...3)
            )
        }
    }
}

// MARK: - Confetti Layer
private struct ConfettiLayer: View {
    let particles: [ConfettiParticle]
    @State private var startTime = Date()

    var body: some View {
        TimelineView(.animation) { tl in
            Canvas { ctx, size in
                let elapsed = tl.date.timeIntervalSince(startTime)
                for p in particles {
                    let t = elapsed - p.delay
                    guard t > 0 else { continue }
                    let prog = (t.truncatingRemainder(dividingBy: p.duration)) / p.duration
                    let x  = p.x * Double(size.width) + sin(prog * .pi * 4) * p.wobble
                    let y  = -20.0 + prog * (Double(size.height) + 80)
                    let angle = CGFloat(t * p.rotSpeed * 2 * .pi)
                    let alpha = prog > 0.85 ? (1.0 - prog) / 0.15 : 1.0

                    let rect = CGRect(x: -p.width / 2, y: -p.height / 2,
                                     width: p.width, height: p.height)
                    let path = Path(rect).applying(
                        CGAffineTransform(rotationAngle: angle)
                            .concatenating(CGAffineTransform(translationX: CGFloat(x), y: CGFloat(y)))
                    )
                    ctx.fill(path, with: .color(p.color.opacity(alpha)))
                }
            }
        }
        .onAppear { startTime = Date() }
    }
}

// MARK: - Certificate Card
struct CertificateCard: View {
    let completionDate: Date
    let streak: Int
    let totalDays: Int
    let bypassCount: Int
    let userGoal: String
    let savedAmount: Double

    private let coral     = Color(hex: "E8604A")
    private let coralDeep = Color(hex: "B03020")
    private let cardBg    = Color(hex: "0D0D0D")

    private var dateString: String {
        let f = DateFormatter(); f.dateStyle = .long
        return f.string(from: completionDate)
    }

    var body: some View {
        ZStack(alignment: .topTrailing) {
            // Card body
            VStack(spacing: 0) {

                // ── Top coral band ─────────────────────────
                Rectangle()
                    .fill(LinearGradient(
                        colors: [coralDeep, coral, coralDeep],
                        startPoint: .leading, endPoint: .trailing))
                    .frame(height: 5)

                VStack(spacing: 18) {

                    // Header
                    VStack(spacing: 6) {
                        HStack(spacing: 10) {
                            coralDash; coralDot; coralDash
                        }
                        .padding(.top, 24)

                        Text("CERTIFICATE OF COMPLETION")
                            .font(.system(size: 11, weight: .black, design: .rounded))
                            .foregroundStyle(
                                LinearGradient(colors: [coral, Color(hex: "FF8C72"), coral],
                                               startPoint: .leading, endPoint: .trailing))
                            .kerning(3)

                        HStack(spacing: 10) { coralDash; coralDot; coralDash }
                    }

                    // Body
                    VStack(spacing: 12) {
                        Text("This certificate is awarded to")
                            .font(.system(size: 13, design: .rounded).italic())
                            .foregroundColor(Color(hex: "9A8F8C"))

                        if !userGoal.isEmpty {
                            Text("\"\(userGoal)\"")
                                .font(.system(size: 15, weight: .bold, design: .rounded).italic())
                                .foregroundColor(Color(hex: "F5F0EE"))
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 16)
                        }

                        Text("for successfully completing the")
                            .font(.system(size: 13, design: .rounded).italic())
                            .foregroundColor(Color(hex: "9A8F8C"))

                        Text("30-Day No-Impulse\nSpending Challenge")
                            .font(.system(size: 22, weight: .black, design: .rounded))
                            .foregroundStyle(
                                LinearGradient(
                                    colors: [Color(hex: "F5F0EE"), Color(hex: "E8604A")],
                                    startPoint: .topLeading, endPoint: .bottomTrailing))
                            .multilineTextAlignment(.center)
                            .lineSpacing(4)
                    }

                    // Divider
                    HStack {
                        Rectangle().fill(coral.opacity(0.25)).frame(height: 1)
                        Circle()
                            .fill(coral.opacity(0.5))
                            .frame(width: 5, height: 5)
                        Rectangle().fill(coral.opacity(0.25)).frame(height: 1)
                    }
                    .padding(.horizontal, 20)

                    // Stats row
                    HStack(spacing: 0) {
                        certStat(value: "30", label: "Day Streak")
                        Rectangle().fill(Color(hex: "222222")).frame(width: 1, height: 40)
                        certStat(value: "30", label: "Clean Days")
                        Rectangle().fill(Color(hex: "222222")).frame(width: 1, height: 40)
                        certStat(value: "\(bypassCount)", label: "Bypasses")
                    }

                    // Closing message
                    VStack(spacing: 8) {
                        Text("Good job — you did well. We hope that in the future you will continue to strive for greatness like you did in these 30 days.")
                            .font(.system(size: 13, design: .rounded).italic())
                            .foregroundColor(Color(hex: "9A8F8C"))
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 20)

                        Text("HAPPY BUDGETING")
                            .font(.system(size: 11, weight: .black, design: .rounded))
                            .foregroundStyle(
                                LinearGradient(colors: [coral, Color(hex: "FF8C72"), coral],
                                               startPoint: .leading, endPoint: .trailing))
                            .kerning(3)
                    }

                    // Date + branding
                    VStack(spacing: 6) {
                        Text("Completed on \(dateString)")
                            .font(.system(size: 11, design: .rounded).italic())
                            .foregroundColor(Color(hex: "9A8F8C").opacity(0.7))

                        Text("— Team Centsaura")
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundStyle(
                                LinearGradient(colors: [coral, Color(hex: "FF8C72"), coral],
                                               startPoint: .leading, endPoint: .trailing))
                    }
                    .padding(.bottom, 24)
                }

                // ── Bottom coral band ──────────────────────
                Rectangle()
                    .fill(LinearGradient(
                        colors: [coralDeep, coral, coralDeep],
                        startPoint: .leading, endPoint: .trailing))
                    .frame(height: 5)
            }
            .background(
                ZStack {
                    cardBg
                    // Coral radial glow from center
                    RadialGradient(
                        colors: [coral.opacity(0.18), coral.opacity(0.06), Color.clear],
                        center: .center,
                        startRadius: 0,
                        endRadius: 220
                    )
                }
            )
            .cornerRadius(16)
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(coral.opacity(0.30), lineWidth: 1)
            )

            // ── App logo in top-right corner ───────────────
            ZStack {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [coral.opacity(0.50), coral.opacity(0.15), Color.clear],
                            center: .center,
                            startRadius: 0,
                            endRadius: 32
                        )
                    )
                    .frame(width: 64, height: 64)
                    .blur(radius: 8)

                Image("CentsauraLogo")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 40, height: 40)
            }
            .padding(.top, 12)
            .padding(.trailing, 16)
        }
        .padding(.horizontal, 24)
    }

    // ── Helpers ───────────────────────────────────────────
    private var coralDash: some View {
        Rectangle()
            .fill(LinearGradient(colors: [coral.opacity(0), coral.opacity(0.5), coral.opacity(0)],
                                 startPoint: .leading, endPoint: .trailing))
            .frame(height: 1)
    }

    private var coralDot: some View {
        Circle()
            .fill(coral)
            .frame(width: 5, height: 5)
    }

    private func certStat(value: String, label: String) -> some View {
        VStack(spacing: 3) {
            Text(value)
                .font(.system(size: 22, weight: .black, design: .rounded))
                .foregroundStyle(
                    LinearGradient(colors: [coral, coralDeep], startPoint: .top, endPoint: .bottom))
            Text(label)
                .font(.system(size: 10, design: .rounded))
                .foregroundColor(Color(hex: "9A8F8C"))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
    }
}

// MARK: - Challenge Complete View
struct ChallengeCompleteView: View {
    @EnvironmentObject var challenge: ChallengeManager
    @Environment(\.dismiss) var dismiss

    @State private var headerScale: CGFloat   = 0.2
    @State private var headerOpacity: Double  = 0
    @State private var subtitleOpacity: Double = 0
    @State private var certOffset: CGFloat    = 500
    @State private var certOpacity: Double    = 0
    @State private var buttonsOpacity: Double = 0
    @State private var particles              = ConfettiParticle.generate(count: 90)

    var body: some View {
        ZStack {
            Color.centsauraBackground.ignoresSafeArea()

            // Ambient coral glow — matches app's radial style
            Circle()
                .fill(
                    RadialGradient(
                        colors: [Color.centsauraCoral.opacity(0.22), Color.clear],
                        center: .center,
                        startRadius: 0,
                        endRadius: 260
                    )
                )
                .frame(width: 520, height: 520)
                .offset(y: -120)
                .ignoresSafeArea()

            // Confetti
            ConfettiLayer(particles: particles)
                .ignoresSafeArea()
                .allowsHitTesting(false)

            // Content
            ScrollView(showsIndicators: false) {
                VStack(spacing: 32) {
                    Spacer(minLength: 50)

                    // ── Dramatic Header ────────────────
                    VStack(spacing: 8) {
                        Text("30")
                            .font(.system(size: 120, weight: .black, design: .rounded))
                            .foregroundStyle(
                                LinearGradient(
                                    colors: [Color.centsauraCoral, Color.centsauraCoralDeep],
                                    startPoint: .top, endPoint: .bottom))
                            .shadow(color: Color.centsauraCoral.opacity(0.6), radius: 40)

                        Text("DAYS COMPLETE")
                            .font(.system(size: 14, weight: .black, design: .rounded))
                            .foregroundColor(Color.centsauraCoral.opacity(0.8))
                            .kerning(7)
                            .opacity(subtitleOpacity)

                        Text("You actually did it.")
                            .font(.system(size: 24, weight: .black, design: .rounded))
                            .foregroundColor(.centsauraTextPrimary)
                            .opacity(subtitleOpacity)
                    }
                    .scaleEffect(headerScale)
                    .opacity(headerOpacity)

                    // ── Certificate ────────────────────
                    CertificateCard(
                        completionDate:  Date(),
                        streak:          challenge.currentStreak,
                        totalDays:       challenge.totalDaysCompleted,
                        bypassCount:     challenge.bypassCount,
                        userGoal:        challenge.userGoal,
                        savedAmount:     challenge.savedAmount
                    )
                    .offset(y: certOffset)
                    .opacity(certOpacity)

                    // ── Action Buttons ─────────────────
                    VStack(spacing: 12) {
                        Button { shareCertificate() } label: {
                            HStack(spacing: 10) {
                                Image(systemName: "square.and.arrow.up")
                                Text("Share / Print Certificate")
                            }
                            .primaryButtonStyle()
                        }

                        Button {
                            challenge.completionScreenSeen = true
                            dismiss()
                        } label: {
                            Text("Continue").ghostButtonStyle()
                        }
                    }
                    .padding(.horizontal, 24)
                    .opacity(buttonsOpacity)

                    Spacer(minLength: 50)
                }
            }
        }
        .onAppear { runAnimation() }
    }

    // MARK: - Animation Sequence
    private func runAnimation() {
        withAnimation(.spring(response: 0.45, dampingFraction: 0.45).delay(0.2)) {
            headerScale   = 1.0
            headerOpacity = 1.0
        }
        withAnimation(.easeOut(duration: 0.5).delay(0.8)) {
            subtitleOpacity = 1.0
        }
        withAnimation(.spring(response: 0.75, dampingFraction: 0.70).delay(1.1)) {
            certOffset  = 0
            certOpacity = 1.0
        }
        withAnimation(.easeOut(duration: 0.4).delay(2.0)) {
            buttonsOpacity = 1.0
        }
    }

    // MARK: - Share / Print
    private func shareCertificate() {
        let card = CertificateCard(
            completionDate: Date(),
            streak:         challenge.currentStreak,
            totalDays:      challenge.totalDaysCompleted,
            bypassCount:    challenge.bypassCount,
            userGoal:       challenge.userGoal,
            savedAmount:    challenge.savedAmount
        )
        let renderer = ImageRenderer(
            content: card
                .frame(width: 380)
                .padding(20)
                .background(Color(hex: "0D0D0D"))
        )
        renderer.scale = 3.0

        guard let image = renderer.uiImage else { return }

        let av = UIActivityViewController(activityItems: [image], applicationActivities: nil)

        guard let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let window = scene.keyWindow else { return }

        // Walk to the topmost presented controller so we don't double-present
        var root = window.rootViewController
        while let presented = root?.presentedViewController {
            root = presented
        }
        guard let top = root else { return }

        if let pop = av.popoverPresentationController {
            pop.sourceView = window
            pop.sourceRect = CGRect(x: window.bounds.midX, y: window.bounds.midY, width: 0, height: 0)
            pop.permittedArrowDirections = []
        }
        top.present(av, animated: true)
    }
}
