import SwiftUI

struct RootView: View {
    @EnvironmentObject private var store: AppStore

    var body: some View {
        ZStack {
            SoundSurfTheme.sand.ignoresSafeArea()
            switch store.access {
            case .loading:
                VStack(spacing: 16) {
                    Image("SurfSoundLogo").resizable().scaledToFit().frame(width: 200, height: 200)
                    ProgressView("Opening Surf Sound…")
                }
            case .welcome:
                LoginView()
            case .guest, .signedIn:
                VStack(spacing: 0) {
                    header
                    Divider()
                    if let error = store.syncError {
                        HStack(alignment: .top) {
                            Text(error).font(.caption)
                            Spacer()
                            Button { store.syncError = nil } label: { Image(systemName: "xmark") }
                                .accessibilityLabel("Dismiss message")
                        }
                        .padding(12)
                        .background(SoundSurfTheme.oat)
                    }
                    screenContent
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        }
        .foregroundStyle(SoundSurfTheme.deepBlue)
        .task { await store.restoreSession() }
        .task { await store.observeAuth() }
    }

    private var header: some View {
        HStack(spacing: 12) {
            Button {
                store.screen = .home
            } label: {
                VStack(spacing: 3) {
                    Image(systemName: "house.fill").font(.title3)
                    Text("Home").font(.caption2)
                }.frame(width: 52, height: 44)
            }.accessibilityLabel("Home")
            Spacer()
            Button { store.screen = .home } label: {
                Text("Surf Sound").font(.system(size: 27, weight: .semibold, design: .serif))
                    .lineLimit(1).minimumScaleFactor(0.7)
            }.accessibilityLabel("Surf Sound, home")
            Spacer()
            Button {
                store.screen = .profile
            } label: {
                VStack(spacing: 3) {
                    Image(systemName: "person.crop.circle").font(.title3)
                    Text("Profile").font(.caption2)
                }.frame(width: 52, height: 44)
            }.accessibilityLabel("Profile")
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 16).padding(.vertical, 8)
        .background(SoundSurfTheme.sand)
    }

    @ViewBuilder
    private var screenContent: some View {
        switch store.screen {
        case .home: HomeView()
        case .beach(let beach): BeachDetailView(beach: beach).id(beach.id)
        case .profile: ProfileView()
        case .saved: SavedBeachesView()
        case .settings: SettingsView()
        case .help: HelpView()
        }
    }
}
