import SwiftUI
import Combine
import Supabase

enum SignUpOutcome {
    case signedIn
    case confirmationRequired
}

final class AuthManager: ObservableObject, @unchecked Sendable {
    static let shared = AuthManager()

    @Published var isAuthenticated = false
    @Published var currentUserID: String?

    private init() {
        if let session = supabase.auth.currentSession {
            isAuthenticated = true
            currentUserID = session.user.id.uuidString
        }
        Task {
            for await (event, session) in supabase.auth.authStateChanges {
                await MainActor.run {
                    switch event {
                    case .initialSession, .signedIn, .tokenRefreshed:
                        self.isAuthenticated = session != nil
                        self.currentUserID = session?.user.id.uuidString
                    case .signedOut:
                        self.isAuthenticated = false
                        self.currentUserID = nil
                    default:
                        break
                    }
                }
            }
        }
    }

    // MARK: - Sign In

    @MainActor
    func signIn(email: String, password: String) async throws {
        let session = try await supabase.auth.signIn(email: email, password: password)
        isAuthenticated = true
        currentUserID = session.user.id.uuidString
    }

    // MARK: - Sign Up

    @MainActor
    func signUp(email: String, password: String) async throws -> SignUpOutcome {
        let response = try await supabase.auth.signUp(email: email, password: password)
        let user = response.user

        try await supabase
            .from("challenges")
            .insert(["user_id": user.id.uuidString])
            .execute()

        if response.session != nil {
            isAuthenticated = true
            currentUserID = user.id.uuidString
            return .signedIn
        }
        return .confirmationRequired
    }

    // MARK: - Profile (write onboarding data to the authenticated row)

    /// Mirrors onboarding-collected profile fields to the signed-in user's
    /// `challenges` row (RLS restricts writes to the caller's own row). Local
    /// ChallengeManager stays the source of truth for app state; this is the
    /// durable server mirror so name + goal survive reinstalls. Best-effort:
    /// failures are logged, not surfaced (onboarding must not block on network).
    @MainActor
    func updateProfile(name: String? = nil, goal: String? = nil) async {
        guard let userID = currentUserID else { return }
        var payload: [String: String] = [:]
        if let name, !name.isEmpty { payload["display_name"] = name }
        if let goal, !goal.isEmpty { payload["user_goal"] = goal }
        guard !payload.isEmpty else { return }
        do {
            try await supabase
                .from("challenges")
                .update(payload)
                .eq("user_id", value: userID)
                .execute()
        } catch {
            print("Profile sync failed: \(error.localizedDescription)")
        }
    }

    // MARK: - Sign Out

    @MainActor
    func signOut() async throws {
        try await supabase.auth.signOut()
        isAuthenticated = false
        currentUserID = nil
    }

    // MARK: - Delete Account (App Store Guideline 5.1.1(v))

    /// Permanently deletes the signed-in user. The client (anon key) cannot
    /// touch `auth.users`, so this calls a SECURITY DEFINER Postgres function
    /// `delete_account` that removes the caller's rows and their auth record.
    /// The function must be deployed in Supabase — see supabase-setup.md.
    @MainActor
    func deleteAccount() async throws {
        try await supabase.rpc("delete_account").execute()
        // Session is now invalid server-side; clear it locally too.
        try? await supabase.auth.signOut()
        isAuthenticated = false
        currentUserID = nil
    }

    // MARK: - Password Reset

    func resetPassword(email: String) async throws {
        try await supabase.auth.resetPasswordForEmail(email)
    }

    // MARK: - Error Mapping

    func friendlyError(_ error: Error) -> String {
        let msg = error.localizedDescription.lowercased()
        switch true {
        case msg.contains("invalid login credentials"), msg.contains("invalid_credentials"):
            return "Wrong email or password."
        case msg.contains("already registered"), msg.contains("user_already_exists"):
            return "An account with this email already exists."
        case msg.contains("password should be at least"), msg.contains("weak_password"):
            return "Password must be at least 6 characters."
        case msg.contains("email not confirmed"):
            return "Please confirm your email first."
        case msg.contains("rate limit"), msg.contains("too many"):
            return "Too many attempts. Please wait a moment."
        case msg.contains("network"), msg.contains("internet"), msg.contains("offline"):
            return "No internet connection. Try again."
        default:
            return "Something went wrong. Please try again."
        }
    }

    enum AuthError: LocalizedError {
        case unknown
        var errorDescription: String? { "Something went wrong. Please try again." }
    }
}
