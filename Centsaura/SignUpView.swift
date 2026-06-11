import SwiftUI

struct SignUpView: View {
    @EnvironmentObject private var auth: AuthManager
    @Binding var screen: AuthScreen

    @State private var email = ""
    @State private var password = ""
    @State private var confirmPassword = ""
    @State private var isLoading = false
    @State private var errorMessage = ""
    @State private var showConfirmationNote = false

    @FocusState private var focusedField: Field?
    enum Field { case email, password, confirm }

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

                    Text("Create account")
                        .font(.system(size: 30, weight: .black, design: .rounded))
                        .foregroundColor(.centsauraTextPrimary)

                    Text("Start your 30-day no-impulse challenge.")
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
                        placeholder: "Min. 6 characters",
                        text: $password,
                        isSecure: true,
                        contentType: .newPassword,
                        submitLabel: .next
                    )
                    .onSubmit { focusedField = .confirm }

                    AuthInputField(
                        label: "Confirm Password",
                        placeholder: "Repeat password",
                        text: $confirmPassword,
                        isSecure: true,
                        contentType: .newPassword,
                        submitLabel: .go
                    )
                    .onSubmit { submit() }

                    // Email confirmation note
                    if showConfirmationNote {
                        HStack(spacing: 8) {
                            Image(systemName: "envelope.badge.fill")
                                .font(.system(size: 13))
                            Text("Check your inbox and confirm your email to continue.")
                                .font(.system(size: 13, weight: .medium, design: .rounded))
                        }
                        .foregroundColor(.centsauraGold)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(Color.centsauraGold.opacity(0.08))
                        .cornerRadius(10)
                        .overlay(
                            RoundedRectangle(cornerRadius: 10)
                                .stroke(Color.centsauraGold.opacity(0.2), lineWidth: 1)
                        )
                        .transition(.opacity.combined(with: .offset(y: -4)))
                    }

                    // Error
                    AuthErrorBanner(message: errorMessage)
                        .animation(.spring(response: 0.3), value: errorMessage)

                    // Create Account button
                    AuthActionButton(title: "Create Account", isLoading: isLoading) {
                        submit()
                    }
                    .padding(.top, 4)
                }
                .padding(.horizontal, 24)

                // ── Switch to sign in ────────────────────────────────────
                HStack(spacing: 4) {
                    Text("Already have an account?")
                        .font(.system(size: 14, design: .rounded))
                        .foregroundColor(.centsauraTextSecondary)

                    Button {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                            screen = .login
                            errorMessage = ""
                            showConfirmationNote = false
                        }
                    } label: {
                        Text("Sign in")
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
        errorMessage = ""
        let trimmedEmail = email.trimmingCharacters(in: .whitespaces)

        guard !trimmedEmail.isEmpty, !password.isEmpty, !confirmPassword.isEmpty else {
            errorMessage = "Please fill in all fields."
            return
        }
        guard password.count >= 6 else {
            errorMessage = "Password must be at least 6 characters."
            return
        }
        guard password == confirmPassword else {
            errorMessage = "Passwords don't match."
            return
        }

        focusedField = nil
        isLoading = true

        Task {
            do {
                let outcome = try await auth.signUp(email: trimmedEmail, password: password)
                if outcome == .confirmationRequired {
                    withAnimation { showConfirmationNote = true }
                }
            } catch {
                errorMessage = auth.friendlyError(error)
            }
            isLoading = false
        }
    }
}
