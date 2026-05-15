import SwiftUI

// MARK: - Theme Manager
// Handles dark/light theme toggle across the entire app.

enum AppTheme: String, CaseIterable {
    case dark = "dark"
    case light = "light"

    var displayName: String {
        switch self {
        case .dark:  return "Midnight Black"
        case .light: return "Clean White"
        }
    }

    var icon: String {
        switch self {
        case .dark:  return "moon.fill"
        case .light: return "sun.max.fill"
        }
    }

    var colorScheme: ColorScheme {
        switch self {
        case .dark:  return .dark
        case .light: return .light
        }
    }
}

class ThemeManager: ObservableObject {
    static let shared = ThemeManager()

    @AppStorage("app_theme") var currentTheme: AppTheme = .dark {
        didSet { objectWillChange.send() }
    }

    // MARK: - Core Colors (adapt per theme)
    var background: Color {
        currentTheme == .dark ? Color(hex: "000000") : Color(hex: "F8F7F4")
    }

    var cardBg: Color {
        currentTheme == .dark ? Color(hex: "111111") : Color(hex: "FFFFFF")
    }

    var cardElevated: Color {
        currentTheme == .dark ? Color(hex: "191919") : Color(hex: "F2F1EE")
    }

    var divider: Color {
        currentTheme == .dark ? Color(hex: "252525") : Color(hex: "E5E3DE")
    }

    var textPrimary: Color {
        currentTheme == .dark ? Color(hex: "F0EBE8") : Color(hex: "1A1A1A")
    }

    var textSecondary: Color {
        currentTheme == .dark ? Color(hex: "857D7A") : Color(hex: "6B6560")
    }

    var textInverted: Color {
        currentTheme == .dark ? Color(hex: "1A1A1A") : Color(hex: "FFFFFF")
    }

    // MARK: - Accent Colors (same in both themes)
    let coral      = Color(hex: "FF7A00")  // Primary orange accent
    let coralDeep  = Color(hex: "CC5500")  // Deep orange
    let green      = Color(hex: "34C759")
    let orange     = Color(hex: "FF9500")
    let red        = Color(hex: "FF3B30")

    // MARK: - Glass Effect
    var glassBackground: some ShapeStyle {
        currentTheme == .dark
            ? AnyShapeStyle(.ultraThinMaterial)
            : AnyShapeStyle(.regularMaterial)
    }

    var glassBorder: Color {
        currentTheme == .dark
            ? Color.white.opacity(0.08)
            : Color.black.opacity(0.06)
    }

    var glassShadow: Color {
        currentTheme == .dark
            ? Color.black.opacity(0.6)
            : Color.black.opacity(0.08)
    }

    // MARK: - Gradients
    var coralGradient: LinearGradient {
        LinearGradient(
            colors: [coral, coralDeep],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    var subtleGlow: RadialGradient {
        currentTheme == .dark
            ? RadialGradient(colors: [coral.opacity(0.12), Color.clear], center: .center, startRadius: 0, endRadius: 200)
            : RadialGradient(colors: [coral.opacity(0.06), Color.clear], center: .center, startRadius: 0, endRadius: 200)
    }

    // MARK: - Toggle
    func toggle() {
        withAnimation(.easeInOut(duration: 0.4)) {
            currentTheme = currentTheme == .dark ? .light : .dark
        }
    }
}

// MARK: - Glassmorphism Card Modifier
struct GlassCard: ViewModifier {
    @EnvironmentObject var theme: ThemeManager

    func body(content: Content) -> some View {
        content
            .padding(18)
            .background(
                ZStack {
                    if theme.currentTheme == .dark {
                        RoundedRectangle(cornerRadius: 24)
                            .fill(Color(hex: "111111").opacity(0.85))
                    } else {
                        RoundedRectangle(cornerRadius: 24)
                            .fill(Color.white.opacity(0.85))
                    }
                    RoundedRectangle(cornerRadius: 24)
                        .fill(.ultraThinMaterial)
                }
            )
            .overlay(
                RoundedRectangle(cornerRadius: 24)
                    .stroke(theme.glassBorder, lineWidth: 1)
            )
            .shadow(color: theme.glassShadow, radius: 20, x: 0, y: 10)
    }
}

// MARK: - Animated Gradient Background
struct AnimatedMeshBackground: View {
    @EnvironmentObject var theme: ThemeManager
    @State private var phase: CGFloat = 0

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { timeline in
            Canvas { context, size in
                let t = timeline.date.timeIntervalSinceReferenceDate
                let isDark = theme.currentTheme == .dark

                // Slow-moving orange orb
                let x1 = size.width * 0.3 + sin(t * 0.3) * size.width * 0.2
                let y1 = size.height * 0.2 + cos(t * 0.25) * size.height * 0.15
                let r1: CGFloat = 180

                context.drawLayer { ctx in
                    ctx.fill(
                        Path(ellipseIn: CGRect(x: x1 - r1, y: y1 - r1, width: r1 * 2, height: r1 * 2)),
                        with: .color(Color(hex: "FF7A00").opacity(isDark ? 0.06 : 0.04))
                    )
                }

                // Second subtle orb
                let x2 = size.width * 0.7 + cos(t * 0.2) * size.width * 0.15
                let y2 = size.height * 0.6 + sin(t * 0.35) * size.height * 0.1
                let r2: CGFloat = 140

                context.drawLayer { ctx in
                    ctx.fill(
                        Path(ellipseIn: CGRect(x: x2 - r2, y: y2 - r2, width: r2 * 2, height: r2 * 2)),
                        with: .color(Color(hex: "FF7A00").opacity(isDark ? 0.04 : 0.025))
                    )
                }
            }
        }
        .blur(radius: 60)
        .ignoresSafeArea()
    }
}

// MARK: - View Extensions
extension View {
    func glassCard() -> some View {
        self.modifier(GlassCard())
    }

    func themedBackground() -> some View {
        self.background(AnimatedMeshBackground())
    }
}
