import SwiftUI

// ── Shared input field used by all auth screens ───────────────────────────────
struct AuthInputField: View {
    let label: String
    let placeholder: String
    @Binding var text: String
    var isSecure: Bool = false
    var keyboardType: UIKeyboardType = .default
    var contentType: UITextContentType? = nil
    var submitLabel: SubmitLabel = .next

    @FocusState private var isFocused: Bool
    @State private var isRevealed = false

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(label)
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundColor(.centsauraTextSecondary)
                .textCase(.uppercase)
                .tracking(0.6)

            ZStack(alignment: .trailing) {
                Group {
                    if isSecure && !isRevealed {
                        SecureField(placeholder, text: $text)
                            .textContentType(contentType)
                    } else {
                        TextField(placeholder, text: $text)
                            .keyboardType(keyboardType)
                            .textContentType(contentType)
                            .textInputAutocapitalization(.never)
                            .disableAutocorrection(true)
                    }
                }
                .focused($isFocused)
                .submitLabel(submitLabel)
                .font(.system(size: 16, design: .rounded))
                .foregroundColor(.centsauraTextPrimary)
                .padding(.horizontal, 16)
                .padding(.trailing, isSecure ? 48 : 16)
                .padding(.vertical, 15)
                .background(Color.centsauraCardBg)
                .cornerRadius(14)
                .overlay(
                    RoundedRectangle(cornerRadius: 14)
                        .stroke(
                            isFocused ? Color.centsauraCoral.opacity(0.55) : Color.centsauraDivider,
                            lineWidth: 1
                        )
                )
                .animation(.easeInOut(duration: 0.18), value: isFocused)

                if isSecure {
                    Button {
                        isRevealed.toggle()
                    } label: {
                        Image(systemName: isRevealed ? "eye.slash" : "eye")
                            .font(.system(size: 15, weight: .regular))
                            .foregroundColor(.centsauraTextSecondary.opacity(0.7))
                            .frame(width: 44, height: 44)
                    }
                }
            }
        }
    }
}

// ── Button that shows a spinner during async work ─────────────────────────────
struct AuthActionButton: View {
    let title: String
    let isLoading: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Text(title)
                    .opacity(isLoading ? 0 : 1)
                if isLoading {
                    ProgressView()
                        .tint(.centsauraTextInverted)
                        .scaleEffect(0.9)
                }
            }
        }
        .primaryButtonStyle()
        .disabled(isLoading)
        .opacity(isLoading ? 0.65 : 1)
        .animation(.easeInOut(duration: 0.15), value: isLoading)
    }
}

// ── Inline error banner ───────────────────────────────────────────────────────
struct AuthErrorBanner: View {
    let message: String

    var body: some View {
        if !message.isEmpty {
            HStack(spacing: 8) {
                Image(systemName: "exclamationmark.circle.fill")
                    .font(.system(size: 13))
                Text(message)
                    .font(.system(size: 13, weight: .medium, design: .rounded))
            }
            .foregroundColor(.centsauraCoral)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(Color.centsauraCoral.opacity(0.08))
            .cornerRadius(10)
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(Color.centsauraCoral.opacity(0.2), lineWidth: 1)
            )
            .transition(.opacity.combined(with: .offset(y: -4)))
        }
    }
}
