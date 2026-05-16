import Foundation
import Supabase

// ── Supabase Config ───────────────────────────────────────────────────────────
// Fill these in from: Supabase Dashboard → Settings → API
// Use the "anon / public" key — NOT the secret/service_role key.
enum SupabaseConfig {
    static let url     = URL(string: "https://udcesseohdietocuneyz.supabase.co")!
    static let anonKey = "sb_publishable_UIU2wt2f7nnMDNQokiUjww_8J1kIHGN"
}

let supabase = SupabaseClient(
    supabaseURL: SupabaseConfig.url,
    supabaseKey: SupabaseConfig.anonKey
)
