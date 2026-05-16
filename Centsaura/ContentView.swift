import SwiftUI

struct ContentView: View {
    @EnvironmentObject var challenge: ChallengeManager
    @EnvironmentObject var auth: AuthManager
    @AppStorage("hasAgreedToTerms") private var hasAgreedToTerms = false

    var body: some View {
        if !auth.isAuthenticated {
            AuthRootView()
                .environmentObject(auth)
        } else if !hasAgreedToTerms {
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
