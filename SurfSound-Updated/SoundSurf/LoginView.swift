import SwiftUI

struct LoginView: View {
    @EnvironmentObject private var store: AppStore

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                Spacer(minLength: 35)
                Image("SurfSoundLogo")
                    .resizable().scaledToFit()
                    .frame(maxWidth: 310, maxHeight: 310)
                    .accessibilityLabel("Surf Sound logo")
                Text("Surf Sound")
                    .font(.system(size: 38, weight: .semibold, design: .serif))
                Text("Find your next wave.")
                    .font(.title3).foregroundStyle(.secondary)
                Text("Discover beaches and understand surf conditions for your skill level.")
                    .font(.subheadline).multilineTextAlignment(.center).foregroundStyle(.secondary)
                GoogleLoginButton()
                Button("Continue as guest") { store.continueAsGuest() }
                    .buttonStyle(.bordered)
                    .disabled(store.isBusy)
                if let error = store.authError {
                    Text(error).font(.footnote).foregroundStyle(SoundSurfTheme.red)
                        .multilineTextAlignment(.center)
                }
                Text("Guest mode works without an account.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            .frame(maxWidth: 440)
            .padding(28).frame(maxWidth: .infinity)
        }
        .background(SoundSurfTheme.sand)
    }
}

struct GoogleLoginButton: View {
    @EnvironmentObject private var store: AppStore
    var body: some View {
        Button {
            Task { await store.signIn() }
        } label: {
            HStack(spacing: 12) {
                if store.authBusy { ProgressView() }
                Text(store.authBusy ? "Connecting…" : "Continue with Google")
                    .font(.headline)
            }
            .frame(maxWidth: .infinity).padding(.vertical, 16)
            .background(.white, in: RoundedRectangle(cornerRadius: 14))
            .overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(SoundSurfTheme.deepBlue.opacity(0.2)) }
        }
        .buttonStyle(.plain)
        .disabled(store.isBusy)
    }
}
