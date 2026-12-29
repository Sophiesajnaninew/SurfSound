import ImageIO
import PhotosUI
import SwiftUI
import UIKit
import UserNotifications

struct ProfileView: View {
    @EnvironmentObject private var store: AppStore
    @State private var selectedPhoto: PhotosPickerItem?
    @State private var photoLoading = false
    @State private var photoError: String?

    var body: some View {
        Form {
            Section {
                HStack(spacing: 16) {
                    PhotosPicker(selection: $selectedPhoto, matching: .images) {
                        ZStack(alignment: .bottomTrailing) {
                            avatar
                            Image(systemName: "camera.fill").font(.caption).padding(6)
                                .background(SoundSurfTheme.deepBlue, in: Circle()).foregroundStyle(.white)
                        }
                    }
                    .disabled(photoLoading || store.authBusy)
                    .accessibilityLabel("Choose profile photo")
                    VStack(alignment: .leading, spacing: 5) {
                        TextField("Name", text: $store.name).font(.title2.bold())
                        Text(store.level.rawValue + " surfer").foregroundStyle(.secondary)
                        if let email = store.email { Text(email).font(.caption).foregroundStyle(.secondary) }
                    }
                }
                if photoLoading { ProgressView("Loading photo…") }
                if let photoError { Text(photoError).font(.footnote).foregroundStyle(SoundSurfTheme.red) }
                if store.profileImageData != nil {
                    Button("Remove photo", role: .destructive) { store.profileImageData = nil }
                        .disabled(photoLoading)
                }
            } header: { Text("Your profile") } footer: { Text("Profile photo, name and skill level are stored on this device for this account.") }
            Section("Explore") {
                Button { store.screen = .saved } label: {
                    Label("Saved beaches (\(store.favoriteBeaches.count))", systemImage: "bookmark")
                }
                Button { store.screen = .settings } label: { Label("Settings", systemImage: "gearshape") }
                Button { store.screen = .help } label: { Label("Help & support", systemImage: "questionmark.circle") }
            }
            Section("Account") {
                if store.isSignedIn {
                    Label("Signed in with Google", systemImage: "checkmark.circle.fill")
                } else {
                    Label("Guest mode", systemImage: "person")
                    GoogleLoginButton()
                }
                if let error = store.authError { Text(error).font(.footnote).foregroundStyle(SoundSurfTheme.red) }
                Button(role: .destructive) {
                    Task { await store.signOut() }
                } label: {
                    Label(store.isSignedIn ? "Log out" : "Return to login", systemImage: "rectangle.portrait.and.arrow.right")
                }.disabled(store.isBusy)
            }
        }
        .scrollContentBackground(.hidden)
        .task(id: selectedPhoto) {
            guard let item = selectedPhoto else { return }
            photoLoading = true
            photoError = nil
            defer { photoLoading = false }
            do {
                guard let original = try await item.loadTransferable(type: Data.self) else {
                    photoError = "Couldn't read this photo. Try another image."
                    return
                }
                let thumbnail = await Task.detached(priority: .userInitiated) {
                    Self.makeThumbnail(original)
                }.value
                try Task.checkCancellation()
                guard let thumbnail else {
                    photoError = "Couldn't process this photo. Try another image."
                    return
                }
                store.profileImageData = thumbnail
            } catch {
                if !Task.isCancelled { photoError = "Couldn't load this photo. Please try again." }
            }
        }
    }

    private var avatar: some View {
        Group {
            if let data = store.profileImageData, let image = UIImage(data: data) {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                ZStack {
                    Circle().fill(SoundSurfTheme.seafoam)
                    Image(systemName: "person.fill").font(.system(size: 30))
                }
            }
        }.frame(width: 74, height: 74).clipShape(Circle())
    }

    nonisolated private static func makeThumbnail(_ data: Data) -> Data? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: 512
              ] as CFDictionary) else { return nil }
        return UIImage(cgImage: image).jpegData(compressionQuality: 0.8)
    }
}

struct SavedBeachesView: View {
    @EnvironmentObject private var store: AppStore

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text("Saved beaches").font(.system(size: 31, weight: .semibold, design: .serif))
                    Spacer()
                    if store.isSignedIn {
                        Button {
                            Task { await store.refreshFavorites() }
                        } label: {
                            if store.syncing { ProgressView() }
                            else { Image(systemName: "arrow.clockwise").font(.title3) }
                        }.disabled(store.isBusy).accessibilityLabel("Sync saved beaches")
                    }
                }
                Text(store.isSignedIn ? "Saved to your account." : "Guest saves are stored on this device.")
                    .font(.subheadline).foregroundStyle(.secondary)
                if store.favoriteBeaches.isEmpty {
                    ContentUnavailableView("No saved beaches yet", systemImage: "bookmark",
                        description: Text("Open a beach and tap its bookmark."))
                    Button("Explore beaches") { store.screen = .home }
                        .buttonStyle(.borderedProminent).frame(maxWidth: .infinity)
                } else {
                    ForEach(store.favoriteBeaches) { beach in
                        BeachTile(beach: beach)
                    }
                }
            }.padding()
        }
        .refreshable { await store.refreshFavorites() }
    }
}

struct SettingsView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    @State private var notificationStatus: UNAuthorizationStatus = .notDetermined
    @State private var notificationError: String?

    var body: some View {
        Form {
            Section("Settings") {
                Picker("Skill level", selection: $store.level) {
                    ForEach(SurfLevel.allCases) { Text($0.rawValue).tag($0) }
                }
            }
            Section {
                LabeledContent("Notifications", value: notificationStatus == .authorized || notificationStatus == .provisional ? "Allowed" : "Off")
                Button(notificationStatus == .notDetermined ? "Enable notifications" : "Manage in iOS Settings") {
                    Task { await manageNotifications() }
                }
                if let notificationError { Text(notificationError).font(.footnote) }
            } header: { Text("Notifications") } footer: {
                Text("This manages permission only. Automated surf alerts are not yet available.")
            }
        }
        .scrollContentBackground(.hidden)
        .task { await updateStatus() }
        .onChange(of: scenePhase) { _, value in
            if value == .active { Task { await updateStatus() } }
        }
    }

    private func updateStatus() async {
        notificationStatus = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }

    private func manageNotifications() async {
        if notificationStatus == .notDetermined {
            do {
                _ = try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound])
            } catch { notificationError = "Couldn't request notification permission." }
            await updateStatus()
        } else if let url = URL(string: UIApplication.openSettingsURLString) {
            openURL(url)
        }
    }
}

struct HelpView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("Help & support").font(.system(size: 31, weight: .semibold, design: .serif))
                section("How ratings work", "The score is a personal forecast estimate, not a universal surf rating. Wave and swell conditions contribute 40%, wind 25%, and modeled hazard factors 35%. Your skill level changes the thresholds. Higher scores suggest a closer match to your level, not a guarantee of safety.")
                section("Where the data comes from", "Marine and weather forecasts come from Open-Meteo; beach search uses Apple Maps. A forecast may not reflect beach-specific conditions. The ocean photos are illustrative NOAA images, not live cameras or photographs of each location.")
                Link("Open-Meteo marine data", destination: URL(string: "https://open-meteo.com/en/docs/marine-weather-api")!)
                Link("Ocean image source (NOAA)", destination: URL(string: "https://commons.wikimedia.org/wiki/File:Large_breaking_wave.jpg")!)
                Link("Open ocean photograph (NOAA)", destination: URL(string: "https://commons.wikimedia.org/wiki/File:Wea00816.jpg")!)
                Link("Ocean horizon photograph (Shannon Rankin / NOAA)", destination: URL(string: "https://commons.wikimedia.org/wiki/File:Clipperton_Waves.jpg")!)
                section("Surf safety", "Check official local warnings, flags, lifeguards and observed conditions before entering the water. Forecasts cannot reliably identify rip currents or every local hazard. If you are unsure, stay out.")
                section("Your account and data", "Google sign-in is managed by Supabase. Signed-in bookmarks are synced to your account; name, skill level and profile photos stay on this device. Guest bookmarks are kept separately.")
            }.padding()
        }
    }

    private func section(_ heading: String, _ body: String) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(heading).font(.headline)
            Text(body).font(.subheadline).foregroundStyle(.secondary)
        }.frame(maxWidth: .infinity, alignment: .leading)
            .padding(16).background(.white, in: RoundedRectangle(cornerRadius: 16))
    }
}
