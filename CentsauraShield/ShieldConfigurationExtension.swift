import ManagedSettings
import ManagedSettingsUI
import UIKit

// MARK: - ShieldConfigurationExtension
// Lives in the CentsauraShield target
// Controls what the shield screen LOOKS like when a blocked app is opened

class ShieldConfigurationExtension: ShieldConfigurationDataSource {

    private let defaults = UserDefaults(suiteName: "group.serenity.centsaura") ?? .standard
    private let kWeeklyUnlocks = "weekly_unlock_count"
    private let kUserGoal = "user_goal"

    // PRIVACY: the names of the apps/domains a user opens are Screen Time /
    // FamilyControls data and must never leave the device. We deliberately do
    // NOT persist `application.localizedDisplayName` or `webDomain.domain`
    // anywhere that gets synced — the shield copy is generic and the bypass
    // event log records only that a bypass happened, not which app.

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
        let userGoal = defaults.string(forKey: kUserGoal) ?? ""
        let coral = UIColor(red: 0.91, green: 0.376, blue: 0.29, alpha: 1.0)

        return ShieldConfiguration(
            backgroundBlurStyle: .systemUltraThinMaterialDark,
            backgroundColor: UIColor(red: 0.09, green: 0.09, blue: 0.09, alpha: 0.97),
            icon: makeBrandIcon(),
            title: shieldTitle(weeklyAttempts: weeklyAttempts),
            subtitle: shieldSubtitle(userGoal: userGoal, weeklyAttempts: weeklyAttempts),
            primaryButtonLabel: shieldPrimaryLabel(weeklyAttempts: weeklyAttempts),
            primaryButtonBackgroundColor: coral,
            secondaryButtonLabel: nil
        )
    }

    // MARK: - Brand Icon

    private func makeBrandIcon() -> UIImage {
        let size = CGSize(width: 60, height: 60)
        let coral = UIColor(red: 0.91, green: 0.376, blue: 0.29, alpha: 1.0)
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { _ in
            // Coral circle background
            coral.setFill()
            UIBezierPath(ovalIn: CGRect(origin: .zero, size: size)).fill()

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
