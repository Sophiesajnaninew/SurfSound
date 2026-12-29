import AuthenticationServices
import Combine
import Foundation
import Supabase

enum AppScreen: Equatable {
    case home, profile, saved, settings, help
    case beach(Beach)
}

@MainActor
final class AppStore: ObservableObject {
    enum Access: Equatable { case loading, welcome, guest, signedIn }

    @Published private(set) var access: Access = .loading
    @Published var screen: AppScreen = .home
    @Published private(set) var accountID: UUID?
    @Published private(set) var email: String?
    @Published private(set) var favoriteBeaches: [Beach] = []
    @Published private(set) var authBusy = false
    @Published private(set) var savingBeachID: String?
    @Published private(set) var syncing = false
    @Published var authError: String?
    @Published var syncError: String?
    @Published var name = "Surfer" { didSet { persistProfile() } }
    @Published var level = SurfLevel.beginner { didSet { persistProfile() } }
    @Published var profileImageData: Data? { didSet { persistProfile() } }

    private let client = BackendConfig.makeClient()
    private let defaults = UserDefaults.standard
    private var restoringProfile = false
    private var restored = false

    var isConfigured: Bool { client != nil }
    var isSignedIn: Bool { access == .signedIn }
    var isBusy: Bool { authBusy || syncing || savingBeachID != nil }
    private var scope: String? {
        switch access {
        case .guest: return "guest"
        case .signedIn: return accountID?.uuidString.lowercased()
        default: return nil
        }
    }

    func restoreSession() async {
        guard !restored else { return }
        restored = true
        guard let client, client.auth.currentSession != nil else {
            access = .welcome
            return
        }
        authBusy = true
        defer { authBusy = false }
        do {
            let session = try await client.auth.session
            await enterAccount(session)
        } catch {
            // Never expose the previous account if its session could not be verified.
            access = .welcome
            authError = "Couldn't restore your session. Sign in again or continue as a guest."
        }
    }

    func observeAuth() async {
        guard let client else { return }
        for await change in client.auth.authStateChanges {
            if change.event == .signedOut, isSignedIn, !authBusy {
                leaveAccount()
                authError = "Your session ended. Please sign in again."
            }
        }
    }

    func continueAsGuest() {
        guard !isBusy else { return }
        accountID = nil
        email = nil
        authError = nil
        syncError = nil
        access = .guest
        screen = .home
        loadLocal(defaultName: "Surfer")
    }

    func signIn() async {
        guard !isBusy else { return }
        guard let client else {
            authError = "Google login needs your Supabase project URL and publishable key in BackendConfig.swift."
            return
        }
        authBusy = true
        authError = nil
        defer { authBusy = false }
        do {
            let session = try await client.auth.signInWithOAuth(
                provider: .google,
                redirectTo: BackendConfig.redirectURL
            ) { (browser: ASWebAuthenticationSession) in
                browser.prefersEphemeralWebBrowserSession = true
            }
            await enterAccount(session)
        } catch let error as ASWebAuthenticationSessionError where error.code == .canceledLogin {
            // Cancel returns to the current screen without changing the account.
        } catch {
            authError = "Google sign-in didn't complete. Check your connection and Supabase Google setup, then try again."
        }
    }

    func signOut() async {
        guard !isBusy else { return }
        authBusy = true
        defer { authBusy = false }
        if isSignedIn, let client {
            do {
                try await client.auth.signOut(scope: .local)
            } catch {
                // The SDK removes its local session before the server request.
                // Check that it really did so before allowing a local logout.
                guard client.auth.currentSession == nil else {
                    authError = "Couldn't log out. Please try again."
                    return
                }
                leaveAccount()
                authError = "Logged out on this device; the server couldn't be reached."
                return
            }
        }
        leaveAccount()
    }

    private func enterAccount(_ session: Session) async {
        accountID = session.user.id
        email = session.user.email
        access = .signedIn
        screen = .home
        authError = nil
        syncError = nil
        let displayName = session.user.userMetadata["full_name"]?.stringValue
            ?? session.user.userMetadata["name"]?.stringValue
            ?? session.user.email?.components(separatedBy: "@").first ?? "Surfer"
        loadLocal(defaultName: displayName)
        await refreshFavorites()
    }

    private func leaveAccount() {
        access = .welcome
        screen = .home
        accountID = nil
        email = nil
        favoriteBeaches = []
        authError = nil
        syncError = nil
        restoringProfile = true
        name = "Surfer"
        level = .beginner
        profileImageData = nil
        restoringProfile = false
    }

    func isFavorite(_ beach: Beach) -> Bool {
        favoriteBeaches.contains { $0.id == beach.id }
    }

    func toggleFavorite(_ beach: Beach) async {
        guard !isBusy, let scope else { return }
        savingBeachID = beach.id
        syncError = nil
        defer { savingBeachID = nil }
        let wasSaved = isFavorite(beach)
        do {
            if let userID = accountID, let client, isSignedIn {
                if wasSaved {
                    try await client.from("surf_saved_beaches")
                        .delete().eq("user_id", value: userID.uuidString.lowercased())
                        .eq("beach_id", value: beach.id).execute()
                } else {
                    try await client.from("surf_saved_beaches")
                        .upsert(SavedBeachRow(userID: userID, beach: beach), onConflict: "user_id,beach_id")
                        .execute()
                }
            }
            guard self.scope == scope else { return }
            if wasSaved {
                favoriteBeaches.removeAll { $0.id == beach.id }
            } else {
                favoriteBeaches.append(beach)
            }
            persistFavorites()
        } catch {
            syncError = "Couldn't update saved beaches. Check your connection and Supabase database setup, then try again."
        }
    }

    func refreshFavorites() async {
        guard !syncing, savingBeachID == nil, let client, let userID = accountID, isSignedIn else { return }
        syncing = true
        syncError = nil
        defer { syncing = false }
        do {
            let rows: [SavedBeachRow] = try await client.from("surf_saved_beaches")
                .select().eq("user_id", value: userID.uuidString.lowercased()).execute().value
            guard accountID == userID, isSignedIn else { return }
            favoriteBeaches = rows.map(\.beach).sorted {
                $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
            }
            persistFavorites()
        } catch {
            guard accountID == userID, isSignedIn else { return }
            syncError = "Couldn't sync saved beaches. Showing this device's last saved copy."
        }
    }

    private struct LocalProfile: Codable {
        let name: String
        let level: SurfLevel
        let photo: Data?
    }

    private func loadLocal(defaultName: String) {
        guard let scope else { return }
        restoringProfile = true
        defer { restoringProfile = false }
        let profile = defaults.data(forKey: "surf.profile.\(scope)")
            .flatMap { try? JSONDecoder().decode(LocalProfile.self, from: $0) }
        name = profile?.name ?? defaultName
        level = profile?.level ?? .beginner
        profileImageData = profile?.photo
        favoriteBeaches = defaults.data(forKey: "surf.favorites.\(scope)")
            .flatMap { try? JSONDecoder().decode([Beach].self, from: $0) } ?? []
    }

    private func persistProfile() {
        guard !restoringProfile, let scope,
              let data = try? JSONEncoder().encode(LocalProfile(name: name, level: level, photo: profileImageData)) else { return }
        defaults.set(data, forKey: "surf.profile.\(scope)")
    }

    private func persistFavorites() {
        guard let scope, let data = try? JSONEncoder().encode(favoriteBeaches) else { return }
        defaults.set(data, forKey: "surf.favorites.\(scope)")
    }
}

private struct SavedBeachRow: Codable {
    let userID: UUID
    let beachID: String
    let name: String
    let region: String
    let latitude: Double
    let longitude: Double
    let orientation: Double?

    enum CodingKeys: String, CodingKey {
        case userID = "user_id", beachID = "beach_id"
        case name, region, latitude, longitude, orientation
    }

    init(userID: UUID, beach: Beach) {
        self.userID = userID
        beachID = beach.id
        name = beach.name
        region = beach.region
        latitude = beach.latitude
        longitude = beach.longitude
        orientation = beach.orientation
    }

    var beach: Beach {
        Beach(id: beachID, name: name, region: region, latitude: latitude, longitude: longitude, orientation: orientation)
    }
}
