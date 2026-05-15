import SwiftUI

// MARK: - Centsaura Design System v2
// Orange #FF7A00  |  Deep Orange #CC5500  |  Gold #FFB800  |  Near-black #1A1A1A  |  OLED #000000

// MARK: - Color Tokens
extension Color {
    static let centsauraBackground    = Color(hex: "000000")
    static let centsauraDarkBg        = Color(hex: "080808")
    static let centsauraCardBg        = Color(hex: "111111")
    static let centsauraCardElevated  = Color(hex: "191919")
    static let centsauraDivider       = Color(hex: "252525")
    static let centsauraCoral         = Color(hex: "FF7A00")
    static let centsauraCoralDeep     = Color(hex: "CC5500")
    static let centsauraGold          = Color(hex: "FFB800")
    static let centsauraGoldDeep      = Color(hex: "CC8800")
    static let centsauraTextPrimary   = Color(hex: "F0EBE8")
    static let centsauraTextSecondary = Color(hex: "857D7A")
    static let centsauraTextInverted  = Color(hex: "1A1A1A")

    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3:  (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6:  (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8:  (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default: (a, r, g, b) = (255, 0, 0, 0)
        }
        self.init(.sRGB, red: Double(r)/255, green: Double(g)/255, blue: Double(b)/255, opacity: Double(a)/255)
    }
}

// MARK: - Gradient Library
struct CentsauraGradients {
    static let coral = LinearGradient(
        colors: [.centsauraCoral, .centsauraCoralDeep],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
    static let gold = LinearGradient(
        colors: [.centsauraGold, .centsauraGoldDeep],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
    static let coralRadial = RadialGradient(
        colors: [Color.centsauraCoral.opacity(0.2), Color.clear],
        center: .center,
        startRadius: 0,
        endRadius: 130
    )
    static let sphereGlow = LinearGradient(
        colors: [.centsauraCoral, .centsauraCoralDeep],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
}

// MARK: - View Modifiers
extension View {

    func centsauraCard() -> some View {
        self
            .padding(16)
            .background(Color.centsauraCardBg)
            .cornerRadius(20)
            .overlay(
                RoundedRectangle(cornerRadius: 20)
                    .stroke(Color.centsauraDivider, lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.5), radius: 16, x: 0, y: 6)
    }

    func coralGlow() -> some View {
        self.shadow(color: Color.centsauraCoral.opacity(0.42), radius: 20, x: 0, y: 6)
    }

    func goldGlow() -> some View {
        self.shadow(color: Color.centsauraGold.opacity(0.5), radius: 16, x: 0, y: 4)
    }

    func primaryButtonStyle() -> some View {
        self
            .font(.system(size: 17, weight: .bold, design: .rounded))
            .foregroundColor(Color(hex: "1A1A1A"))
            .frame(maxWidth: .infinity)
            .frame(height: 56)
            .background(CentsauraGradients.coral)
            .cornerRadius(16)
            .shadow(color: Color.centsauraCoral.opacity(0.38), radius: 20, x: 0, y: 8)
    }

    func ghostButtonStyle() -> some View {
        self
            .font(.system(size: 17, weight: .semibold, design: .rounded))
            .foregroundColor(.centsauraCoral)
            .frame(maxWidth: .infinity)
            .frame(height: 56)
            .background(Color.centsauraCoral.opacity(0.08))
            .cornerRadius(16)
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(Color.centsauraCoral.opacity(0.28), lineWidth: 1)
            )
    }

    func goldButtonStyle() -> some View {
        self
            .font(.system(size: 17, weight: .bold, design: .rounded))
            .foregroundColor(Color(hex: "1A1A1A"))
            .frame(maxWidth: .infinity)
            .frame(height: 56)
            .background(CentsauraGradients.gold)
            .cornerRadius(16)
            .shadow(color: Color.centsauraGold.opacity(0.38), radius: 20, x: 0, y: 8)
    }
}

// MARK: - CentsauraSphere
// Brand logo: coral 3D sphere + glasses + dollar sign + orbital arcs
struct CentsauraSphere: View {
    var size: CGFloat = 80

    var body: some View {
        ZStack {
            // Ambient glow
            Circle()
                .fill(Color.centsauraCoral.opacity(0.15))
                .frame(width: size * 1.45, height: size * 1.45)
                .blur(radius: size * 0.22)

            // Sphere body — radial gradient for 3D effect
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            Color(hex: "FFA347"),
                            Color(hex: "FF7A00"),
                            Color(hex: "CC5500")
                        ],
                        center: UnitPoint(x: 0.35, y: 0.28),
                        startRadius: 0,
                        endRadius: size * 0.75
                    )
                )
                .frame(width: size, height: size)

            // Dollar sign target (behind glasses)
            Image(systemName: "dollarsign.circle")
                .font(.system(size: size * 0.38, weight: .bold))
                .foregroundColor(Color(hex: "1A1A1A").opacity(0.36))
                .offset(y: size * 0.01)

            SphereLeftArcs(size: size)
            SphereRightArcs(size: size)

            SphereGlasses(size: size)
                .offset(y: -size * 0.04)
        }
        // Composite all layers into one Metal texture before any parent animation.
        // Without this, each layer re-rasterizes every frame of a repeatForever animation.
        .drawingGroup()
    }
}

// MARK: - Left Arcs
struct SphereLeftArcs: View {
    var size: CGFloat
    var body: some View {
        ZStack {
            Circle()
                .trim(from: 0.62, to: 0.72)
                .stroke(Color(hex: "1A1A1A").opacity(0.36), style: StrokeStyle(lineWidth: size * 0.018, lineCap: .round))
                .frame(width: size * 0.50, height: size * 0.50)
            Circle()
                .trim(from: 0.62, to: 0.72)
                .stroke(Color(hex: "1A1A1A").opacity(0.24), style: StrokeStyle(lineWidth: size * 0.015, lineCap: .round))
                .frame(width: size * 0.70, height: size * 0.70)
        }
    }
}

// MARK: - Right Arcs
struct SphereRightArcs: View {
    var size: CGFloat
    var body: some View {
        ZStack {
            Circle()
                .trim(from: 0.12, to: 0.22)
                .stroke(Color(hex: "1A1A1A").opacity(0.36), style: StrokeStyle(lineWidth: size * 0.018, lineCap: .round))
                .frame(width: size * 0.50, height: size * 0.50)
            Circle()
                .trim(from: 0.12, to: 0.22)
                .stroke(Color(hex: "1A1A1A").opacity(0.24), style: StrokeStyle(lineWidth: size * 0.015, lineCap: .round))
                .frame(width: size * 0.70, height: size * 0.70)
        }
    }
}

// MARK: - Glasses (Canvas for sharpness at any size)
struct SphereGlasses: View {
    var size: CGFloat
    var body: some View {
        Canvas { context, canvasSize in
            let w  = canvasSize.width
            let h  = canvasSize.height
            let cx = w / 2
            let cy = h / 2

            let lensW  = w * 0.28
            let lensH  = h * 0.20
            let gap    = w * 0.045
            let thick  = w * 0.024
            let corner = lensW * 0.20

            let leftLens = CGRect(x: cx - gap/2 - lensW, y: cy - lensH/2, width: lensW, height: lensH)
            let rightLens = CGRect(x: cx + gap/2, y: cy - lensH/2, width: lensW, height: lensH)

            context.stroke(Path(roundedRect: leftLens,  cornerRadius: corner), with: .color(Color(hex: "1A1A1A")), lineWidth: thick)
            context.stroke(Path(roundedRect: rightLens, cornerRadius: corner), with: .color(Color(hex: "1A1A1A")), lineWidth: thick)

            var bridge = Path()
            bridge.move(to:    CGPoint(x: cx - gap/2, y: cy - lensH * 0.08))
            bridge.addLine(to: CGPoint(x: cx + gap/2, y: cy - lensH * 0.08))
            context.stroke(bridge, with: .color(Color(hex: "1A1A1A")), lineWidth: thick)

            var lt = Path()
            lt.move(to: CGPoint(x: leftLens.minX, y: cy - lensH * 0.12))
            lt.addLine(to: CGPoint(x: leftLens.minX - w * 0.07, y: cy - lensH * 0.12))
            context.stroke(lt, with: .color(Color(hex: "1A1A1A")), lineWidth: thick)

            var rt = Path()
            rt.move(to: CGPoint(x: rightLens.maxX, y: cy - lensH * 0.12))
            rt.addLine(to: CGPoint(x: rightLens.maxX + w * 0.07, y: cy - lensH * 0.12))
            context.stroke(rt, with: .color(Color(hex: "1A1A1A")), lineWidth: thick)
        }
        .frame(width: size, height: size)
    }
}

// MARK: - Stat Card
struct CentsauraStatCard: View {
    let title: String
    let value: String
    let subtitle: String

    var body: some View {
        VStack(spacing: 4) {
            Text(title)
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .foregroundColor(.centsauraTextSecondary)
                .textCase(.uppercase)
                .kerning(1.2)
            Text(value)
                .font(.system(size: 22, weight: .black, design: .rounded))
                .foregroundColor(.centsauraCoral)
            Text(subtitle)
                .font(.system(size: 11, design: .rounded))
                .foregroundColor(.centsauraTextSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .background(Color.centsauraCardBg)
        .cornerRadius(16)
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.centsauraDivider, lineWidth: 1))
    }
}
