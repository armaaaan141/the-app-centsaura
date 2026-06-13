import ManagedSettings
import ManagedSettingsUI
import UIKit

// MARK: - ShieldConfigurationExtension
// Lives in the CentsauraShield target
// Controls what the shield screen LOOKS like when a blocked app is opened.
//
// HARD CONSTRAINT (App Review 2.5.1): ShieldConfiguration can only customize
// backgroundColor, backgroundBlurStyle, icon, title, subtitle, the primary
// button (label + background color), and the secondary button label. There is
// no custom layout or custom shield shape — we design entirely within these
// fields. Do not attempt private API or a custom full-screen surface.

class ShieldConfigurationExtension: ShieldConfigurationDataSource {

    private let defaults = UserDefaults(suiteName: "group.serenity.centsaura") ?? .standard
    private let kWeeklyUnlocks = "weekly_unlock_count"
    private let kNextReps = "next_required_reps"

    // Brand tokens (design system v2). Kept in-file because the extension
    // target does not link the main app's CentsauraGradients.
    private let coral = UIColor(red: 0.91, green: 0.376, blue: 0.29, alpha: 1.0)   // #E8604A
    private let textPrimary = UIColor(red: 0.94, green: 0.92, blue: 0.91, alpha: 1.0) // #F0EBE8
    private let textSecondary = UIColor(red: 0.78, green: 0.74, blue: 0.72, alpha: 1.0)
    // Near-opaque warm near-black. High alpha so the dark blur cannot let a
    // bright shopping app behind it wash out the text contrast (HIG: maintain
    // 4.5:1 against the *blurred* result, not just the solid color).
    private let surface = UIColor(red: 0.07, green: 0.066, blue: 0.062, alpha: 0.97)

    // PRIVACY: the names of the apps/domains a user opens are Screen Time /
    // FamilyControls data and must never leave the device. We deliberately do
    // NOT read or persist `application.localizedDisplayName` / `webDomain.domain`
    // — the shield copy is generic. It states the *cost* (push-ups owed), never
    // the identity of the blocked app. The bypass event log records only that a
    // bypass happened, not which app.

    // MARK: - App

    override func configuration(shielding application: Application) -> ShieldConfiguration {
        recordHeartbeat()
        return buildShield()
    }

    // MARK: - App in Category

    override func configuration(shielding application: Application, in category: ActivityCategory) -> ShieldConfiguration {
        recordHeartbeat()
        return buildShield()
    }

    // MARK: - Web Domain

    override func configuration(shielding webDomain: WebDomain) -> ShieldConfiguration {
        recordHeartbeat()
        return buildShield()
    }

    // MARK: - Web Domain in Category

    override func configuration(shielding webDomain: WebDomain, in category: ActivityCategory) -> ShieldConfiguration {
        recordHeartbeat()
        return buildShield()
    }

    // DIAGNOSTIC: proves whether iOS is actually invoking this extension.
    // Every time the system asks for a shield config, stamp the shared
    // container. The main app's debug panel reads this back. If the count
    // climbs when a blocked app is opened, the extension runs; if it never
    // moves, iOS isn't loading the extension at all (signing/registration).
    private func recordHeartbeat() {
        defaults.set(Date(), forKey: "shield_ext_last_run")
        defaults.set(defaults.integer(forKey: "shield_ext_run_count") + 1, forKey: "shield_ext_run_count")
    }

    // MARK: - Build Shield

    private func buildShield() -> ShieldConfiguration {
        let weeklyAttempts = defaults.integer(forKey: kWeeklyUnlocks)
        let reps = defaults.integer(forKey: kNextReps) // published by the main app; 0 if unknown
        let hardBlocked = weeklyAttempts >= 9

        return ShieldConfiguration(
            backgroundBlurStyle: .systemThinMaterialDark,
            backgroundColor: surface,
            icon: brandIcon(),
            title: shieldTitle(hardBlocked: hardBlocked),
            subtitle: shieldSubtitle(reps: reps, hardBlocked: hardBlocked),
            primaryButtonLabel: shieldPrimaryLabel(reps: reps, hardBlocked: hardBlocked),
            primaryButtonBackgroundColor: hardBlocked ? UIColor(white: 0.22, alpha: 1.0) : coral,
            secondaryButtonLabel: shieldSecondaryLabel(hardBlocked: hardBlocked)
        )
    }

    // MARK: - Brand Icon
    // Loads the Centsaura shield mark from THIS extension's asset catalog
    // (CentsauraShield/Media.xcassets). The extension has its own bundle — an
    // image that lives only in the main app target resolves to nil here and the
    // system silently falls back to a letter monogram. If the named lookup ever
    // fails we draw a coral disc so we never regress to the bare "C".
    private func brandIcon() -> UIImage? {
        if let asset = UIImage(named: "CentsauraShieldIcon") {
            return asset
        }
        return drawnFallbackIcon()
    }

    private func drawnFallbackIcon() -> UIImage {
        let size = CGSize(width: 72, height: 72)
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { _ in
            coral.setFill()
            UIBezierPath(ovalIn: CGRect(origin: .zero, size: size)).fill()
            let attrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 40, weight: .black),
                .foregroundColor: UIColor.white
            ]
            let str = NSAttributedString(string: "C", attributes: attrs)
            let textSize = str.size()
            str.draw(at: CGPoint(x: (size.width - textSize.width) / 2 - 1,
                                 y: (size.height - textSize.height) / 2))
        }
    }

    // MARK: - Dynamic Copy
    // Tone (HIG): clear over clever, second-person, non-judgmental. Title sets
    // the stop; subtitle states the concrete cost; the primary label is a verb.
    // Strings are kept short so they don't truncate at large Dynamic Type sizes.

    private func shieldTitle(hardBlocked: Bool) -> ShieldConfiguration.Label {
        let text = hardBlocked ? "Locked for today." : "Hold up."
        return ShieldConfiguration.Label(text: text, color: textPrimary)
    }

    private func shieldSubtitle(reps: Int, hardBlocked: Bool) -> ShieldConfiguration.Label {
        let text: String
        if hardBlocked {
            text = "You've hit this week's limit. The block lifts at midnight — give yourself the night off."
        } else if reps > 0 {
            text = "Opening this costs \(reps) push-ups. You set this limit. Still want in?"
        } else {
            text = "Opening this costs a quick push-up set. You set this limit. Still want in?"
        }
        return ShieldConfiguration.Label(text: text, color: textSecondary)
    }

    private func shieldPrimaryLabel(reps: Int, hardBlocked: Bool) -> ShieldConfiguration.Label {
        let text: String
        if hardBlocked {
            text = "Got it"
        } else if reps > 0 {
            text = "Earn it — \(reps) push-ups"
        } else {
            text = "Earn it — start push-ups"
        }
        return ShieldConfiguration.Label(text: text, color: .white)
    }

    private func shieldSecondaryLabel(hardBlocked: Bool) -> ShieldConfiguration.Label? {
        // On a hard block there is nothing to defer — only the dismiss button.
        guard !hardBlocked else { return nil }
        return ShieldConfiguration.Label(text: "Not now", color: textSecondary)
    }
}
