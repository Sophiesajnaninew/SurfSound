import Foundation
import Supabase

// Replace these two values with the ones from your Surf Sound Supabase project.
// Never put a Google client secret, service_role key or sb_secret_ key in this app.
enum BackendConfig {
    static let projectURL = "https://ongufdrocskogvxeizvb.supabase.co"
    static let publishableKey = "sb_publishable_fN4k57aUS9q_NuS9qWAXYA_rXQo_Hln"
    static let redirectURL = URL(string: "surfsound://auth-callback")!

    static func makeClient() -> SupabaseClient? {
        guard !projectURL.contains("YOUR-PROJECT"),
              let url = URL(string: projectURL),
              url.scheme == "https", url.host != nil,
              publishableKey.hasPrefix("sb_publishable_") else { return nil }
        return SupabaseClient(supabaseURL: url, supabaseKey: publishableKey)
    }
}
