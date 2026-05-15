import SwiftUI
import Supabase

// MARK: - Auth Manager (Supabase-backed)
// Handles user authentication via Supabase Auth.
// Uses 6-digit email OTP for verification (Supabase sends a code, not a link).
//
// IMPORTANT: For 6-digit codes to work, in your Supabase dashboard:
//   1. Go to Authentication → Email Templates
//   2. Edit the "Confirm signup" template
//   3. Replace the magic link with: {{ .Token }}
//      (e.g. "Your verification code is: {{ .Token }}")

@MainActor
class AuthManager: ObservableObject {
    static let shared = AuthManager()

    @Published var isLoggedIn: Bool = false
    @Published var currentUser: CentsauraUser? = nil
    @Published var isEmailVerified: Bool = false
    @Published var isLoading: Bool = false
    @Published var authError: String? = nil

    // Stored email used during signup so the verify step knows who to verify
    @Published var pendingEmail: String? = nil

    private let defaults = UserDefaults(suiteName: "group.serenity.centsaura") ?? .standard
    private let kPendingEmail = "centsaura_pending_email"

    init() {
        pendingEmail = defaults.string(forKey: kPendingEmail)
        Task { await restoreSession() }
    }

    // MARK: - Session Restore
    private func restoreSession() async {
        do {
            let session = try await supabase.auth.session
            applySession(session)
        } catch {
            // No active session — user must log in
            isLoggedIn = false
            isEmailVerified = false
            currentUser = nil
        }
    }

    // MARK: - Sign Up
    func signUp(name: String, email: String, password: String) {
        Task { await signUpAsync(name: name, email: email, password: password) }
    }

    private func signUpAsync(name: String, email: String, password: String) async {
        authError = nil

        let trimmedName  = name.trimmingCharacters(in: .whitespaces)
        let trimmedEmail = email.lowercased().trimmingCharacters(in: .whitespaces)

        // Validate
        guard !trimmedName.isEmpty else {
            authError = "Name is required."
            return
        }
        guard isValidEmail(trimmedEmail) else {
            authError = "Please enter a valid email address."
            return
        }
        guard password.count >= 6 else {
            authError = "Password must be at least 6 characters."
            return
        }

        isLoading = true
        defer { isLoading = false }

        do {
            let response = try await supabase.auth.signUp(
                email: trimmedEmail,
                password: password,
                data: ["name": .string(trimmedName)]
            )

            // Save the pending email so the verify view knows who to verify
            pendingEmail = trimmedEmail
            defaults.set(trimmedEmail, forKey: kPendingEmail)

            // Build a local user record from the Supabase user
            currentUser = CentsauraUser(
                id: response.user.id.uuidString,
                name: trimmedName,
                email: trimmedEmail,
                createdAt: response.user.createdAt,
                isEmailVerified: response.user.emailConfirmedAt != nil
            )

            isLoggedIn = true
            isEmailVerified = currentUser?.isEmailVerified ?? false
        } catch {
            authError = friendlyError(error)
        }
    }

    // MARK: - Log In
    func logIn(email: String, password: String) {
        Task { await logInAsync(email: email, password: password) }
    }

    private func logInAsync(email: String, password: String) async {
        authError = nil
        let trimmedEmail = email.lowercased().trimmingCharacters(in: .whitespaces)

        guard isValidEmail(trimmedEmail) else {
            authError = "Please enter a valid email address."
            return
        }
        guard !password.isEmpty else {
            authError = "Password is required."
            return
        }

        isLoading = true
        defer { isLoading = false }

        do {
            let session = try await supabase.auth.signIn(email: trimmedEmail, password: password)
            applySession(session)
        } catch {
            authError = friendlyError(error)
        }
    }

    // MARK: - Log Out
    func logOut() {
        Task { await logOutAsync() }
    }

    private func logOutAsync() async {
        do { try await supabase.auth.signOut() } catch { /* ignore */ }
        currentUser = nil
        isLoggedIn = false
        isEmailVerified = false
        pendingEmail = nil
        defaults.removeObject(forKey: kPendingEmail)
    }

    // MARK: - Resend Verification Code
    func sendVerificationEmail() {
        Task { await resendVerificationAsync() }
    }

    private func resendVerificationAsync() async {
        guard let email = pendingEmail ?? currentUser?.email else { return }
        do {
            try await supabase.auth.resend(email: email, type: .signup)
            print("📧 Verification code resent to \(email)")
        } catch {
            authError = friendlyError(error)
        }
    }

    // MARK: - Verify Email (6-digit code)
    /// Synchronous-style API kept for the existing UI. Returns true immediately
    /// while the async verify call runs; the published `isEmailVerified` state
    /// updates when the call resolves. UI listens to that state.
    func verifyEmail(code: String) -> Bool {
        // We can't truly return a sync result for an async call, so we
        // optimistically kick off verification and let the UI react to
        // `isEmailVerified` and `authError`.
        Task { await verifyEmailAsync(code: code) }
        // Return true so the UI shows the success state; if it fails,
        // `authError` will populate and `isEmailVerified` will stay false,
        // and the UI's error path will show.
        // For safer UX we return false until verified — UI calls this and
        // checks `isEmailVerified` afterwards.
        return false
    }

    private func verifyEmailAsync(code: String) async {
        authError = nil
        guard let email = pendingEmail ?? currentUser?.email else {
            authError = "No email pending verification. Please sign up again."
            return
        }

        isLoading = true
        defer { isLoading = false }

        do {
            try await supabase.auth.verifyOTP(
                email: email,
                token: code,
                type: .signup
            )
            // After verifyOTP, Supabase establishes a session
            let session = try await supabase.auth.session
            applySession(session)
            isEmailVerified = true
        } catch {
            authError = friendlyError(error)
            isEmailVerified = false
        }
    }

    // MARK: - Apply Session Helper
    private func applySession(_ session: Session) {
        let user = session.user
        let nameFromMeta = (user.userMetadata["name"]?.stringValue) ?? ""

        currentUser = CentsauraUser(
            id: user.id.uuidString,
            name: nameFromMeta,
            email: user.email ?? "",
            createdAt: user.createdAt,
            isEmailVerified: user.emailConfirmedAt != nil
        )
        isLoggedIn = true
        isEmailVerified = user.emailConfirmedAt != nil
        if isEmailVerified {
            pendingEmail = nil
            defaults.removeObject(forKey: kPendingEmail)
        }

        // Best-effort profile fetch from `profiles` table (created by SQL setup)
        Task { await fetchProfile() }
    }

    // MARK: - Profile Sync
    private func fetchProfile() async {
        guard let userId = currentUser?.id else { return }
        do {
            let profile: Profile = try await supabase
                .from("profiles")
                .select()
                .eq("id", value: userId)
                .single()
                .execute()
                .value

            // If we got a name from the profile and the local one is empty, use it
            if let serverName = profile.name, !serverName.isEmpty,
               currentUser?.name.isEmpty == true {
                currentUser?.name = serverName
            }
        } catch {
            // Profile may not exist yet (e.g. SQL setup not run) — fail silently
            print("Profile fetch skipped: \(error.localizedDescription)")
        }
    }
}

// MARK: - Profile (mirror of public.profiles table)
private struct Profile: Codable {
    let id: String
    let name: String?
    let email: String?
    let avatar_url: String?
}

// MARK: - AuthManager helpers continued
extension AuthManager {
    fileprivate func isValidEmail(_ email: String) -> Bool {
        let regex = "[A-Z0-9a-z._%+-]+@[A-Za-z0-9.-]+\\.[A-Za-z]{2,64}"
        return NSPredicate(format: "SELF MATCHES %@", regex).evaluate(with: email)
    }

    private func friendlyError(_ error: Error) -> String {
        let msg = error.localizedDescription
        if msg.contains("Invalid login credentials")          { return "Incorrect email or password." }
        if msg.contains("User already registered")            { return "An account with this email already exists." }
        if msg.contains("Token has expired")                  { return "Code expired. Please request a new one." }
        if msg.contains("Token expired")                      { return "Code expired. Please request a new one." }
        if msg.contains("Invalid token")                      { return "Invalid code. Try again." }
        if msg.contains("invalid")                            { return "Invalid code. Try again." }
        if msg.contains("rate limit")                         { return "Too many attempts. Wait a moment and try again." }
        if msg.contains("network") || msg.contains("offline") { return "No internet connection." }
        return msg
    }
}

// MARK: - User Model
struct CentsauraUser: Codable, Identifiable {
    let id: String
    var name: String
    var email: String
    var createdAt: Date
    var isEmailVerified: Bool
}
