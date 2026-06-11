import SwiftUI

// MARK: - Centsaura Design System v2
// Coral #E8604A  |  Deep Coral #B03020  |  Gold #FFB800  |  Near-black #1A1A1A  |  OLED #000000

// MARK: - Color Tokens
extension Color {
    static let centsauraBackground    = Color(hex: "000000")
    static let centsauraDarkBg        = Color(hex: "080808")
    static let centsauraCardBg        = Color(hex: "111111")
    static let centsauraCardElevated  = Color(hex: "191919")
    static let centsauraDivider       = Color(hex: "252525")
    static let centsauraCoral         = Color(hex: "E8604A")
    static let centsauraCoralDeep     = Color(hex: "B03020")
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
