import SwiftUI
import Combine

enum AuthScreen: Equatable {
    case login, signUp, forgotPassword
}

struct AuthRootView: View {
    @State private var screen: AuthScreen = .login

    var body: some View {
        ZStack {
            // Background
            Color.centsauraBackground.ignoresSafeArea()

            // Full-bleed coral gradient — matches home screen
            LinearGradient(
                colors: [Color.centsauraCoral.opacity(0.10), Color.clear],
                startPoint: .top,
                endPoint: UnitPoint(x: 0.5, y: 0.45)
            )
            .ignoresSafeArea()

            // Screens with slide+fade transition
            ZStack {
                switch screen {
                case .login:
                    LoginView(screen: $screen)
                        .transition(
                            .asymmetric(
                                insertion: .opacity.combined(with: .offset(x: -24)),
                                removal: .opacity.combined(with: .offset(x: 24))
                            )
                        )

                case .signUp:
                    SignUpView(screen: $screen)
                        .transition(
                            .asymmetric(
                                insertion: .opacity.combined(with: .offset(x: 24)),
                                removal: .opacity.combined(with: .offset(x: -24))
                            )
                        )

                case .forgotPassword:
                    ForgotPasswordView(screen: $screen)
                        .transition(
                            .asymmetric(
                                insertion: .opacity.combined(with: .offset(y: 20)),
                                removal: .opacity.combined(with: .offset(y: -10))
                            )
                        )
                }
            }
            .animation(.spring(response: 0.38, dampingFraction: 0.82), value: screen)
        }
    }
}
