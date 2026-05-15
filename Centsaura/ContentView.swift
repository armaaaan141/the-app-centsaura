import SwiftUI

struct ContentView: View {
    @EnvironmentObject var challenge: ChallengeManager
    @EnvironmentObject var theme: ThemeManager
    @StateObject private var auth = AuthManager.shared
    @AppStorage("hasAgreedToTerms") private var hasAgreedToTerms = false

    var body: some View {
        Group {
            if !auth.isLoggedIn {
                // Auth flow — login / signup / verify
                AuthContainerView()
                    .environmentObject(auth)
                    .environmentObject(theme)
            } else if !auth.isEmailVerified {
                // Email verification required
                VerifyEmailView()
                    .environmentObject(auth)
                    .environmentObject(theme)
            } else if !hasAgreedToTerms {
                ConsentView()
                    .environmentObject(theme)
            } else if !challenge.challengeActive {
                OnboardingView()
                    .environmentObject(challenge)
                    .environmentObject(theme)
            } else {
                MainTabView()
                    .environmentObject(challenge)
                    .environmentObject(theme)
            }
        }
        .preferredColorScheme(theme.currentTheme.colorScheme)
    }
}
