import SwiftUI

struct ContentView: View {
    @EnvironmentObject var challenge: ChallengeManager
    @AppStorage("hasAgreedToTerms") private var hasAgreedToTerms = false

    var body: some View {
        if !hasAgreedToTerms {
            ConsentView()
        } else if !challenge.challengeActive {
            OnboardingView()
                .environmentObject(challenge)
        } else {
            MainTabView()
                .environmentObject(challenge)
        }
    }
}
