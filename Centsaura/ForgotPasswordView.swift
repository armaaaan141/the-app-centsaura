import SwiftUI

struct ForgotPasswordView: View {
    @EnvironmentObject private var auth: AuthManager
    @Binding var screen: AuthScreen

    @State private var email = ""
    @State private var isLoading = false
    @State private var errorMessage = ""
    @State private var didSend = false

    @FocusState private var emailFocused: Bool

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 0) {

                // ── Back + header ────────────────────────────────────────
                HStack {
                    Button {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                            screen = .login
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "chevron.left")
                                .font(.system(size: 14, weight: .semibold))
                            Text("Back")
                                .font(.system(size: 15, weight: .medium, design: .rounded))
                        }
                        .foregroundColor(.centsauraTextSecondary)
                    }
                    Spacer()
                }
                .padding(.top, 64)
                .padding(.horizontal, 24)

                VStack(spacing: 14) {
                    // Lock icon in a coral circle
                    ZStack {
                        Circle()
                            .fill(Color.centsauraCoral.opacity(0.12))
                            .frame(width: 72, height: 72)
                        Image(systemName: "lock.rotation")
                            .font(.system(size: 30, weight: .semibold))
                            .foregroundColor(.centsauraCoral)
                    }
                    .padding(.top, 32)

                    Text("Reset password")
                        .font(.system(size: 28, weight: .black, design: .rounded))
                        .foregroundColor(.centsauraTextPrimary)

                    Text("Enter your email and we'll send you a reset link.")
                        .font(.system(size: 15, design: .rounded))
                        .foregroundColor(.centsauraTextSecondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)
                }
                .padding(.bottom, 40)

                // ── Form ─────────────────────────────────────────────────
                VStack(spacing: 16) {
                    if didSend {
                        // Success state
                        VStack(spacing: 12) {
                            HStack(spacing: 10) {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 20))
                                    .foregroundColor(.centsauraCoral)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Reset link sent")
                                        .font(.system(size: 15, weight: .bold, design: .rounded))
                                        .foregroundColor(.centsauraTextPrimary)
                                    Text("Check your inbox. The link expires in 1 hour.")
                                        .font(.system(size: 13, design: .rounded))
                                        .foregroundColor(.centsauraTextSecondary)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(16)
                            .background(Color.centsauraCardBg)
                            .cornerRadius(14)
                            .overlay(
                                RoundedRectangle(cornerRadius: 14)
                                    .stroke(Color.centsauraCoral.opacity(0.25), lineWidth: 1)
                            )

                            Button {
                                withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                                    screen = .login
                                }
                            } label: {
                                Text("Back to Sign In")
                            }
                            .primaryButtonStyle()
                            .padding(.top, 4)
                        }
                    } else {
                        AuthInputField(
                            label: "Email",
                            placeholder: "you@example.com",
                            text: $email,
                            keyboardType: .emailAddress,
                            contentType: .emailAddress,
                            submitLabel: .send
                        )
                        .onSubmit { submit() }

                        AuthErrorBanner(message: errorMessage)
                            .animation(.spring(response: 0.3), value: errorMessage)

                        AuthActionButton(title: "Send Reset Link", isLoading: isLoading) {
                            submit()
                        }
                        .padding(.top, 4)
                    }
                }
                .padding(.horizontal, 24)
                .animation(.spring(response: 0.38, dampingFraction: 0.82), value: didSend)

                Spacer(minLength: 60)
            }
        }
        .onTapGesture { emailFocused = false }
    }

    private func submit() {
        let trimmed = email.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else {
            errorMessage = "Please enter your email."
            return
        }
        emailFocused = false
        isLoading = true
        errorMessage = ""

        Task {
            do {
                try await auth.resetPassword(email: trimmed)
                withAnimation { didSend = true }
            } catch {
                errorMessage = auth.friendlyError(error)
            }
            isLoading = false
        }
    }
}
