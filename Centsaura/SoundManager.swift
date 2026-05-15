import SwiftUI
import AVFoundation

// MARK: - Sound & Haptics Manager
// Provides premium-feel haptic feedback and sound effects across the app.

final class SoundManager {
    static let shared = SoundManager()

    private var audioPlayer: AVAudioPlayer?

    // MARK: - Haptics

    /// Light tap — buttons, toggles, selections
    func tap() {
        let impact = UIImpactFeedbackGenerator(style: .light)
        impact.impactOccurred()
    }

    /// Medium impact — confirmations, card interactions
    func impact() {
        let impact = UIImpactFeedbackGenerator(style: .medium)
        impact.impactOccurred()
    }

    /// Heavy thud — challenge start, boss battle
    func heavyImpact() {
        let impact = UIImpactFeedbackGenerator(style: .heavy)
        impact.impactOccurred()
    }

    /// Success notification — streak milestone, achievement unlocked
    func success() {
        let notification = UINotificationFeedbackGenerator()
        notification.notificationOccurred(.success)
    }

    /// Warning notification — bypass attempt, approaching limit
    func warning() {
        let notification = UINotificationFeedbackGenerator()
        notification.notificationOccurred(.warning)
    }

    /// Error notification — failed attempt, streak reset
    func error() {
        let notification = UINotificationFeedbackGenerator()
        notification.notificationOccurred(.error)
    }

    /// Selection changed — tab switch, picker
    func selection() {
        let selection = UISelectionFeedbackGenerator()
        selection.selectionChanged()
    }

    // MARK: - Sound Effects (System Sounds)

    /// Play system sound by ID — lightweight, no audio file needed
    func playSystemSound(_ soundID: SystemSoundID) {
        AudioServicesPlaySystemSound(soundID)
    }

    /// Streak milestone celebration
    func streakSound() {
        // System sound 1025 = a pleasant "ding"
        AudioServicesPlaySystemSound(1025)
        success()
    }

    /// Challenge accepted — dramatic
    func challengeAccepted() {
        // System sound 1110 = a firm confirmation tone
        AudioServicesPlaySystemSound(1110)
        heavyImpact()
    }

    /// Fail / streak reset
    func failBuzz() {
        // System sound 1053 = low error tone
        AudioServicesPlaySystemSound(1053)
        error()
    }

    /// Success chime — challenge complete, achievement
    func successChime() {
        // System sound 1025 = pleasant notification
        AudioServicesPlaySystemSound(1025)
        success()
    }

    /// Countdown tick
    func countdownTick() {
        // System sound 1104 = subtle tick
        AudioServicesPlaySystemSound(1104)
        tap()
    }

    /// Rep counted
    func repCounted() {
        // System sound 1057 = short tap
        AudioServicesPlaySystemSound(1057)
        impact()
    }

    /// Achievement unlocked
    func achievementUnlocked() {
        // Play a triple haptic burst for dramatic effect
        AudioServicesPlaySystemSound(1025)
        let impact = UIImpactFeedbackGenerator(style: .heavy)
        impact.impactOccurred()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            impact.impactOccurred()
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
            impact.impactOccurred()
        }
    }

    /// Button press — subtle
    func buttonPress() {
        tap()
    }

    /// Tab switch
    func tabSwitch() {
        selection()
    }
}

// MARK: - Haptic Button Modifier
struct HapticButton: ViewModifier {
    let style: UIImpactFeedbackGenerator.FeedbackStyle

    func body(content: Content) -> some View {
        content
            .simultaneousGesture(
                TapGesture().onEnded {
                    let impact = UIImpactFeedbackGenerator(style: style)
                    impact.impactOccurred()
                }
            )
    }
}

extension View {
    func hapticTap(_ style: UIImpactFeedbackGenerator.FeedbackStyle = .light) -> some View {
        self.modifier(HapticButton(style: style))
    }
}
