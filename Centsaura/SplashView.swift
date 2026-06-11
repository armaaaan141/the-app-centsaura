import SwiftUI

struct SplashView: View {
    @Binding var splashDone: Bool

    // Opening radar pings — fire immediately on appear
    @State private var ping1Scale: CGFloat = 0.05; @State private var ping1Alpha: Double = 0.70
    @State private var ping2Scale: CGFloat = 0.05; @State private var ping2Alpha: Double = 0.50
    @State private var ping3Scale: CGFloat = 0.05; @State private var ping3Alpha: Double = 0.35

    // "IMPULSE BUYING" hero text
    @State private var textOpacity: Double = 1.0

    // Coral scan line sweeps L → R, erasing text
    @State private var scanX:       CGFloat = 0
    @State private var scanOpacity: Double  = 0.0

    // Logo drop
    @State private var logoY:       CGFloat = -320
    @State private var logoOpacity: Double  = 0.0

    // Impact flash when logo lands
    @State private var flashOpacity: Double = 0.0

    // Impact rings burst from logo center on landing
    @State private var iRing1Scale: CGFloat = 0.05; @State private var iRing1Alpha: Double = 0.0
    @State private var iRing2Scale: CGFloat = 0.05; @State private var iRing2Alpha: Double = 0.0
    @State private var iRing3Scale: CGFloat = 0.05; @State private var iRing3Alpha: Double = 0.0

    // Wordmark
    @State private var wordmarkOpacity: Double  = 0.0
    @State private var wordmarkY:       CGFloat = 28

    // Tagline
    @State private var taglineOpacity:  Double  = 0.0
    @State private var taglineTracking: CGFloat = 10.0

    // Exit zoom (left lens anchor) — logo scales up at full opacity, then black fades in
    @State private var exitScale:          CGFloat = 1.0
    @State private var blackOverlayOpacity: Double = 0.0

    // Screen size captured from GeometryReader (UIScreen.main is deprecated)
    @State private var sw: CGFloat = 390
    @State private var sh: CGFloat = 844

    var body: some View {
        GeometryReader { geo in
            splashContent
                .onAppear {
                    sw = geo.size.width
                    sh = geo.size.height
                }
        }
        .ignoresSafeArea()
    }

    private var splashContent: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            // Radar pings from center
            radarRing(scale: ping1Scale, alpha: ping1Alpha, size: 110)
            radarRing(scale: ping2Scale, alpha: ping2Alpha, size: 110)
            radarRing(scale: ping3Scale, alpha: ping3Alpha, size: 110)

            // Hero text
            Text("IMPULSE\nBUYING")
                .font(.system(size: 22, weight: .ultraLight, design: .default))
                .foregroundColor(.white)
                .tracking(8)
                .multilineTextAlignment(.center)
                .lineSpacing(10)
                .opacity(textOpacity)

            // Coral scan line (1.5pt vertical stripe sweeping horizontally)
            Rectangle()
                .fill(
                    LinearGradient(
                        colors: [Color.centsauraCoral.opacity(0.2), Color.centsauraCoral, Color.centsauraCoral.opacity(0.2)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: 1.5, height: sh)
                .offset(x: scanX)
                .opacity(scanOpacity)

            // Logo + impact rings (offset together so rings burst from logo center)
            ZStack {
                radarRing(scale: iRing1Scale, alpha: iRing1Alpha, size: 140)
                radarRing(scale: iRing2Scale, alpha: iRing2Alpha, size: 140)
                radarRing(scale: iRing3Scale, alpha: iRing3Alpha, size: 140)

                Image("CentsauraLogo")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 130, height: 130)
                    .shadow(color: Color.centsauraCoral.opacity(0.85), radius: 22)
            }
            .offset(y: logoY)
            .scaleEffect(exitScale, anchor: UnitPoint(x: 0.35, y: 0.55))
            .opacity(logoOpacity)

            // Wordmark + tagline — floats below logo
            VStack(spacing: 8) {
                Text("CENTSAURA")
                    .font(.system(size: 26, weight: .black, design: .rounded))
                    .foregroundStyle(LinearGradient(
                        colors: [Color(hex: "FF9272"), Color.centsauraCoral, Color(hex: "C84030")],
                        startPoint: .leading,
                        endPoint: .trailing
                    ))
                    .tracking(4)
                    .shadow(color: Color.centsauraCoral.opacity(0.55), radius: 16)

                Text("build better habits")
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundColor(.white.opacity(0.38))
                    .tracking(taglineTracking)
                    .textCase(.uppercase)
                    .opacity(taglineOpacity)
            }
            .opacity(wordmarkOpacity)
            .offset(y: wordmarkY + 118)

            // Coral impact flash
            Color.centsauraCoral
                .opacity(flashOpacity)
                .ignoresSafeArea()
                .allowsHitTesting(false)

            // Black curtain fades in over the zooming logo to bridge to the app
            Color.black
                .opacity(blackOverlayOpacity)
                .ignoresSafeArea()
                .allowsHitTesting(false)
        }
        .onAppear { runAnimation() }
    }

    @ViewBuilder
    private func radarRing(scale: CGFloat, alpha: Double, size: CGFloat) -> some View {
        Circle()
            .stroke(Color.centsauraCoral, lineWidth: 1.2)
            .frame(width: size, height: size)
            .scaleEffect(scale)
            .opacity(alpha)
    }

    // MARK: - Animation sequence

    private func runAnimation() {
        // Mark the cinematic intro as seen so it only ever plays once —
        // CentsauraApp skips straight to the app on subsequent launches.
        UserDefaults(suiteName: "group.serenity.centsaura")?.set(true, forKey: "has_seen_intro")

        // ── Phase 0: Radar pings fire on launch ──────────────────────────────
        withAnimation(.easeOut(duration: 0.55)) {
            ping1Scale = 4.0; ping1Alpha = 0
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.07) {
            withAnimation(.easeOut(duration: 0.55)) {
                ping2Scale = 4.0; ping2Alpha = 0
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) {
            withAnimation(.easeOut(duration: 0.55)) {
                ping3Scale = 4.0; ping3Alpha = 0
            }
        }

        // ── Phase 1: Scan line erases text (at 1.10s) ────────────────────────
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.10) {
            // position line off-screen left then sweep right
            scanX       = -(sw / 2 + 2)
            scanOpacity = 1.0
            withAnimation(.linear(duration: 0.26)) {
                scanX = sw / 2 + 2
            }
            // text fades as line passes centre
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.09) {
                withAnimation(.easeIn(duration: 0.13)) { textOpacity = 0.0 }
            }
            // line vanishes when it exits right edge
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.26) {
                scanOpacity = 0.0
            }
        }

        // ── Phase 2: Logo drops from above (at 1.44s) ────────────────────────
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.44) {

            // Coral flash on impact
            withAnimation(.easeOut(duration: 0.06)) { flashOpacity = 0.40 }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) {
                withAnimation(.easeOut(duration: 0.20)) { flashOpacity = 0.0 }
            }

            // Logo spring-drops into centre
            withAnimation(.spring(response: 0.42, dampingFraction: 0.54)) {
                logoY       = 0
                logoOpacity = 1.0
            }

            // Impact rings burst outward at landing
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.10) {
                iRing1Alpha = 0.70
                withAnimation(.easeOut(duration: 0.50)) { iRing1Scale = 3.4; iRing1Alpha = 0 }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.07) {
                    iRing2Alpha = 0.55
                    withAnimation(.easeOut(duration: 0.50)) { iRing2Scale = 3.4; iRing2Alpha = 0 }
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) {
                    iRing3Alpha = 0.38
                    withAnimation(.easeOut(duration: 0.50)) { iRing3Scale = 3.4; iRing3Alpha = 0 }
                }
            }
        }

        // ── Phase 3: Wordmark rises (at 1.96s) ───────────────────────────────
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.96) {
            withAnimation(.spring(response: 0.40, dampingFraction: 0.72)) {
                wordmarkOpacity = 1.0
                wordmarkY       = 0
            }
        }

        // ── Phase 4: Tagline contracts in (at 2.22s) ─────────────────────────
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.22) {
            withAnimation(.easeOut(duration: 0.36)) {
                taglineOpacity  = 1.0
                taglineTracking = 5.5
            }
        }

        // ── Phase 5: Zoom into left lens → black curtain → app (at 2.88s) ──────
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.88) {

            // Wordmark exits immediately
            withAnimation(.easeIn(duration: 0.18)) { wordmarkOpacity = 0.0 }

            // Logo zooms into the left lens — no opacity change, so zoom is visible
            withAnimation(.easeIn(duration: 0.60)) { exitScale = 15.0 }

            // Halfway through the zoom, black curtain fades in over the logo
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.32) {
                withAnimation(.easeIn(duration: 0.42)) { blackOverlayOpacity = 1.0 }
            }

            // Hand off once screen is fully black
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.76) {
                splashDone = true
            }
        }
    }
}
