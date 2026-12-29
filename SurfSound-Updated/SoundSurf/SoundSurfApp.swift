import SwiftUI

@main
struct SoundSurfApp: App {
    @StateObject private var store = AppStore()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .tint(SoundSurfTheme.deepBlue)
                .preferredColorScheme(.light)
        }
    }
}
