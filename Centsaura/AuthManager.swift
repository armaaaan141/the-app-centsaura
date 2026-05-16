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

    // MARK: - Sign Out

    @MainActor
    func signOut() async throws {
        try await supabase.auth.signOut()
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
