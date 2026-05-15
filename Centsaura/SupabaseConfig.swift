import Foundation
import Supabase

// MARK: - Supabase Configuration
// Project URL and publishable key. Publishable keys are safe to embed in client code.

enum SupabaseConfig {
    static let projectURL = URL(string: "https://kdcxrjlhpkbvofvwgnoo.supabase.co")!
    static let publishableKey = "sb_publishable__oa4_UVhAFOQmIhavTF_6A_-hwafRAY"
}

// Shared Supabase client — used app-wide for auth, database, storage, etc.
let supabase = SupabaseClient(
    supabaseURL: SupabaseConfig.projectURL,
    supabaseKey: SupabaseConfig.publishableKey
)
