import SwiftUI

struct LoginView: View {
    @EnvironmentObject private var auth: AuthManager
    @Binding var screen: AuthScreen

    @State private var email = ""
    @State private var password = ""
    @State private var isLoading = false
    @State private var errorMessage = ""

    @FocusState private var focusedField: Field?
    enum Field { case email, password }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 0) {

                // ── Logo + headline ──────────────────────────────────────
                VStack(spacing: 14) {
                    Image("CentsauraLogo")
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 56, height: 56)
                        .padding(.top, 72)

                    Text("Welcome back")
                        .font(.system(size: 30, weight: .black, design: .rounded))
                        .foregroundColor(.centsauraTextPrimary)

                    Text("Sign in to continue your streak.")
                        .font(.system(size: 15, design: .rounded))
                        .foregroundColor(.centsauraTextSecondary)
                        .multilineTextAlignment(.center)
                }
                .padding(.bottom, 40)

                // ── Form ─────────────────────────────────────────────────
                VStack(spacing: 16) {
                    AuthInputField(
                        label: "Email",
                        placeholder: "you@example.com",
                        text: $email,
                        keyboardType: .emailAddress,
                        contentType: .emailAddress,
                        submitLabel: .next
                    )
                    .onSubmit { focusedField = .password }

                    AuthInputField(
                        label: "Password",
                        placeholder: "••••••••",
                        text: $password,
                        isSecure: true,
                        contentType: .password,
                        submitLabel: .go
                    )
                    .onSubmit { submit() }

                    // Forgot password
                    HStack {
                        Spacer()
                        Button {
                            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                                screen = .forgotPassword
                            }
                        } label: {
                            Text("Forgot password?")
                                .font(.system(size: 13, weight: .medium, design: .rounded))
                                .foregroundColor(.centsauraTextSecondary)
                                .underline()
                        }
                    }
                    .padding(.top, -4)

                    // Error
                    AuthErrorBanner(message: errorMessage)
                        .animation(.spring(response: 0.3), value: errorMessage)

                    // Sign In button
                    AuthActionButton(title: "Sign In", isLoading: isLoading) {
                        submit()
                    }
                    .padding(.top, 4)
                }
                .padding(.horizontal, 24)

                // ── Switch to sign up ────────────────────────────────────
                HStack(spacing: 4) {
                    Text("Don't have an account?")
                        .font(.system(size: 14, design: .rounded))
                        .foregroundColor(.centsauraTextSecondary)

                    Button {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                            screen = .signUp
                            errorMessage = ""
                        }
                    } label: {
                        Text("Sign up")
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .foregroundColor(.centsauraCoral)
                    }
                }
                .padding(.top, 28)
                .padding(.bottom, 60)
            }
        }
        .onTapGesture { focusedField = nil }
    }

    private func submit() {
        guard !email.trimmingCharacters(in: .whitespaces).isEmpty,
              !password.isEmpty else {
            errorMessage = "Please fill in all fields."
            return
        }
        focusedField = nil
        isLoading = true
        errorMessage = ""

        Task {
            do {
                try await auth.signIn(
                    email: email.trimmingCharacters(in: .whitespaces),
                    password: password
                )
            } catch {
                errorMessage = auth.friendlyError(error)
            }
            isLoading = false
        }
    }
}
