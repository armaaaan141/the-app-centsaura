import ManagedSettings
import ManagedSettingsUI
import UIKit

// MARK: - ShieldConfigurationExtension
// Lives in the CentsauraShield target.
// Controls what the shield screen LOOKS like when a blocked app is opened.
//
// CRITICAL: Configuration extensions have very strict memory + execution-time
// limits. If we go over, iOS silently falls back to the default Apple shield.
// Rules followed in this file:
//   1. NO UserDefaults *writes* (only reads). Writes are deferred to the action
//      extension which has a more permissive runtime context.
//   2. NO heavy work, no networking, no big image generation each call.
//   3. The brand icon is built ONCE and cached as a static let.
//   4. Pure functions only — no side effects.

class ShieldConfigurationExtension: ShieldConfigurationDataSource {

    private let defaults = UserDefaults(suiteName: "group.serenity.centsaura") ?? .standard
    private let kWeeklyUnlocks = "weekly_unlock_count"
    private let kUserGoal = "user_goal"

    // Pre-built icon (built once across all shield invocations in this process)
    private static let brandIcon: UIImage = ShieldConfigurationExtension.makeBrandIcon()

    // Centsaura orange — matches the new in-app theme
    private static let orange = UIColor(red: 1.0, green: 0.478, blue: 0.0, alpha: 1.0)         // #FF7A00
    private static let orangeDeep = UIColor(red: 0.8, green: 0.333, blue: 0.0, alpha: 1.0)     // #CC5500

    // MARK: - Required data-source methods
    //
    // These are the four methods the system calls. Signatures match Apple's
    // ShieldConfigurationDataSource exactly — single-token form for whole-app
    // / whole-domain shields, and the (shielding:in:) form for individual apps
    // or domains shielded as part of a category.

    override func configuration(shielding application: ApplicationToken) -> ShieldConfiguration {
        buildShield()
    }

    override func configuration(shielding application: ApplicationToken, in category: ActivityCategoryToken) -> ShieldConfiguration {
        buildShield()
    }

    override func configuration(shielding webDomain: WebDomainToken) -> ShieldConfiguration {
        buildShield()
    }

    override func configuration(shielding webDomain: WebDomainToken, in category: ActivityCategoryToken) -> ShieldConfiguration {
        buildShield()
    }

    // MARK: - Build Shield

    private func buildShield() -> ShieldConfiguration {
        let weeklyAttempts = defaults.integer(forKey: kWeeklyUnlocks)
        let userGoal = defaults.string(forKey: kUserGoal) ?? ""

        return ShieldConfiguration(
            backgroundBlurStyle: .systemUltraThinMaterialDark,
            backgroundColor: UIColor(red: 0.04, green: 0.04, blue: 0.04, alpha: 0.97),
            icon: Self.brandIcon,
            title: shieldTitle(weeklyAttempts: weeklyAttempts),
            subtitle: shieldSubtitle(userGoal: userGoal, weeklyAttempts: weeklyAttempts),
            primaryButtonLabel: shieldPrimaryLabel(weeklyAttempts: weeklyAttempts),
            primaryButtonBackgroundColor: Self.orange,
            secondaryButtonLabel: nil
        )
    }

    // MARK: - Brand Icon (built once)

    private static func makeBrandIcon() -> UIImage {
        let size = CGSize(width: 60, height: 60)
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { ctx in
            // Orange gradient circle
            let colors = [orange.cgColor, orangeDeep.cgColor] as CFArray
            let space = CGColorSpaceCreateDeviceRGB()
            if let gradient = CGGradient(colorsSpace: space, colors: colors, locations: [0.0, 1.0]) {
                ctx.cgContext.saveGState()
                ctx.cgContext.addEllipse(in: CGRect(origin: .zero, size: size))
                ctx.cgContext.clip()
                ctx.cgContext.drawLinearGradient(
                    gradient,
                    start: CGPoint(x: 0, y: 0),
                    end: CGPoint(x: size.width, y: size.height),
                    options: []
                )
                ctx.cgContext.restoreGState()
            } else {
                orange.setFill()
                UIBezierPath(ovalIn: CGRect(origin: .zero, size: size)).fill()
            }

            // White "C" centered
            let attrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 34, weight: .black),
                .foregroundColor: UIColor.white
            ]
            let str = NSAttributedString(string: "C", attributes: attrs)
            let textSize = str.size()
            str.draw(at: CGPoint(
                x: (size.width - textSize.width) / 2 - 1,
                y: (size.height - textSize.height) / 2
            ))
        }
    }

    // MARK: - Dynamic Copy

    private func shieldTitle(weeklyAttempts: Int) -> ShieldConfiguration.Label {
        let text: String
        switch weeklyAttempts {
        case 0:     text = "Attempt logged."
        case 1:     text = "Another attempt logged."
        case 2:     text = "This keeps getting logged."
        case 3...5: text = "Still logged."
        case 6...8: text = "Final warning."
        default:    text = "Blocked for today."
        }
        return ShieldConfiguration.Label(text: text, color: UIColor.white)
    }

    private func shieldSubtitle(userGoal: String, weeklyAttempts: Int) -> ShieldConfiguration.Label {
        let dimWhite = UIColor(white: 0.65, alpha: 1.0)
        let text: String

        if weeklyAttempts >= 9 {
            text = "You've hit your limit. Blocked for the rest of today."
        } else if weeklyAttempts >= 6 {
            text = "One more attempt triggers a full-day block. Complete your challenge now."
        } else if !userGoal.isEmpty {
            text = "You committed: \"\(userGoal)\"\n\nTap below — complete your challenge in 3 hours or your streak resets."
        } else {
            text = "Tap below. You have 3 hours to complete your challenge in Centsaura or your streak resets."
        }

        return ShieldConfiguration.Label(text: text, color: dimWhite)
    }

    private func shieldPrimaryLabel(weeklyAttempts: Int) -> ShieldConfiguration.Label {
        let text = weeklyAttempts >= 9 ? "Blocked" : "Start My Challenge Now"
        return ShieldConfiguration.Label(text: text, color: UIColor.white)
    }
}
