import ManagedSettings
import ManagedSettingsUI
import UIKit

// MARK: - ShieldConfigurationExtension  (CentsauraShield target)
//
// Renders the shield shown over a blocked app and — critically — is the ONLY
// process that increments the per-app "times blocked" counter (it is the one
// thing guaranteed to run when a blocked app is opened, even with the main app
// dead). The action extension and main app only READ that counter.
//
// HARD CONSTRAINT (App Review 2.5.1): ShieldConfiguration customizes only
// backgroundColor, backgroundBlurStyle, icon, title, subtitle, the primary
// button (label + color), and the secondary button label. No custom layout, no
// text input, no private API.
//
// PRIVACY: copy is the Cost Receipt — it states the user's own budget/wage cost,
// never the identity of the blocked app. Per-app data is keyed by an opaque
// serialized token.

class ShieldConfigurationExtension: ShieldConfigurationDataSource {

    private let defaults = UserDefaults(suiteName: "group.serenity.centsaura") ?? .standard
    private let store = CostReceiptStore()

    // Brand tokens (design system v2) — kept in-file; the extension can't link
    // the main app's CentsauraGradients.
    private let coral = UIColor(red: 0.91, green: 0.376, blue: 0.29, alpha: 1.0)      // #E8604A
    private let textPrimary = UIColor(red: 0.94, green: 0.92, blue: 0.91, alpha: 1.0)  // #F0EBE8
    private let textSecondary = UIColor(red: 0.78, green: 0.74, blue: 0.72, alpha: 1.0)
    // Near-opaque warm near-black: keeps text past 4.5:1 even through the dark
    // blur over a bright shopping app.
    private let surface = UIColor(red: 0.07, green: 0.066, blue: 0.062, alpha: 0.97)

    // MARK: - App

    override func configuration(shielding application: Application) -> ShieldConfiguration {
        recordHeartbeat()
        return buildShield(tokenKey: key(forApp: application))
    }

    override func configuration(shielding application: Application, in category: ActivityCategory) -> ShieldConfiguration {
        recordHeartbeat()
        return buildShield(tokenKey: key(forApp: application))
    }

    // MARK: - Web Domain

    override func configuration(shielding webDomain: WebDomain) -> ShieldConfiguration {
        recordHeartbeat()
        return buildShield(tokenKey: key(forWeb: webDomain))
    }

    override func configuration(shielding webDomain: WebDomain, in category: ActivityCategory) -> ShieldConfiguration {
        recordHeartbeat()
        return buildShield(tokenKey: key(forWeb: webDomain))
    }

    // MARK: - Token keys

    private func key(forApp application: Application) -> String {
        if let token = application.token { return CostReceiptStore.tokenKey(token) }
        return "unknown"
    }

    private func key(forWeb webDomain: WebDomain) -> String {
        if let token = webDomain.token { return CostReceiptStore.tokenKey(token) }
        return "unknown"
    }

    // MARK: - Build

    private func buildShield(tokenKey: String) -> ShieldConfiguration {
        // WRITER: increment the dedup-guarded counter and use the fresh tally
        // for the receipt so the on-screen "Attempt #N" matches reality.
        let (today, week) = store.recordShield(tokenKey: tokenKey)
        let subtitle = store.receiptText(forKey: tokenKey, todayCount: today, weekCount: week)

        return ShieldConfiguration(
            backgroundBlurStyle: .systemThinMaterialDark,
            backgroundColor: surface,
            icon: brandIcon(),
            title: ShieldConfiguration.Label(text: "Before you do.", color: textPrimary),
            subtitle: ShieldConfiguration.Label(text: subtitle, color: textSecondary),
            primaryButtonLabel: ShieldConfiguration.Label(text: "Tell me why", color: .white),
            primaryButtonBackgroundColor: coral,
            secondaryButtonLabel: ShieldConfiguration.Label(text: "Not now", color: textSecondary)
        )
    }

    // MARK: - Icon
    //
    // MEMORY: a shield UI extension has a hard ~30–50 MB jetsam ceiling. Loading
    // a bundled PNG here is fatal — `UIImage(named:)` decodes to an uncompressed
    // W×H×4 bitmap (a 2K asset ≈ 16 MB), which tipped the process over
    // `per-process-limit` and got it killed before it could render, so iOS fell
    // back to the default gray shield every time. We therefore draw a tiny 48pt
    // glyph at render time (≈ 48×48×scale×4 ≈ a few hundred KB) and ship NO image
    // asset in this target.

    private func brandIcon() -> UIImage {
        let size = CGSize(width: 48, height: 48)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 2          // cap scale so the bitmap can't balloon on 3x devices
        format.opaque = false
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in
            coral.setFill()
            UIBezierPath(ovalIn: CGRect(origin: .zero, size: size)).fill()
            let attrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 27, weight: .black),
                .foregroundColor: UIColor.white
            ]
            let str = NSAttributedString(string: "C", attributes: attrs)
            let s = str.size()
            str.draw(at: CGPoint(x: (size.width - s.width) / 2 - 1, y: (size.height - s.height) / 2))
        }
    }

    // MARK: - Diagnostic heartbeat
    private func recordHeartbeat() {
        defaults.set(Date(), forKey: "shield_ext_last_run")
        defaults.set(defaults.integer(forKey: "shield_ext_run_count") + 1, forKey: "shield_ext_run_count")
    }
}
