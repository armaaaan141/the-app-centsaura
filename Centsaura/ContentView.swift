import SwiftUI

struct ContentView: View {
    @EnvironmentObject var challenge: ChallengeManager
    @EnvironmentObject var auth: AuthManager

    var body: some View {
        // Auth, legal + age gate, and permission consent now live INSIDE the
        // onboarding flow (before any personal data is collected). Onboarding
        // runs until the challenge is active; a signed-out or not-yet-onboarded
        // user lands there and resumes at the correct step (see OnboardingView
        // onAppear). The standalone AuthRootView / ConsentView are no longer
        // top-level gates.
        if !auth.isAuthenticated || !challenge.challengeActive {
            OnboardingView()
                .environmentObject(challenge)
                .environmentObject(auth)
        } else {
            MainTabView()
                .environmentObject(challenge)
        }
    }
}
