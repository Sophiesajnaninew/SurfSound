import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var store: AppStore
    @State private var query = ""
    @State private var remote: [Beach] = []
    @State private var remoteQuery = ""
    @State private var searchStatus = ""
    @FocusState private var focused: Bool

    private var term: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var suggestions: [Beach] {
        let local = BeachSearchService.localMatches(term)
        let ids = Set(local.map(\.id))
        return local + (remoteQuery == term ? remote.filter { !ids.contains($0.id) } : [])
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("Find your wave").font(.system(size: 34, weight: .semibold, design: .serif))
                Text("Explore surf conditions across the United States.")
                    .font(.subheadline).foregroundStyle(.secondary)
                HStack(spacing: 12) {
                    Image(systemName: "magnifyingglass")
                    TextField("Search beaches or cities", text: $query)
                        .focused($focused).autocorrectionDisabled()
                        .submitLabel(.search).onSubmit { focused = false }
                    if !query.isEmpty {
                        Button { query = "" } label: { Image(systemName: "xmark.circle.fill") }
                            .accessibilityLabel("Clear search")
                    }
                }
                .padding(15).background(.white, in: RoundedRectangle(cornerRadius: 15))
                if term.isEmpty {
                    Button {
                        focused = false
                        store.screen = .saved
                    } label: {
                        HStack {
                            Image(systemName: "bookmark")
                            Text("Saved beaches")
                            Spacer()
                            Text("\(store.favoriteBeaches.count)").foregroundStyle(.secondary)
                            Image(systemName: "chevron.right").font(.caption)
                        }.padding(14).background(SoundSurfTheme.oat, in: RoundedRectangle(cornerRadius: 14))
                    }.buttonStyle(.plain)
                    Text("5 popular U.S. surf beaches").font(.title2.bold())
                    Text("A hand-picked starting point, from Hawaii to the East Coast.")
                        .font(.caption).foregroundStyle(.secondary)
                    ForEach(Beach.featured) { beach in
                        BeachTile(beach: beach)
                    }
                    Text("Ocean photographs: NOAA · illustrations of ocean conditions, not live beach images.")
                        .font(.caption).foregroundStyle(.secondary)
                } else {
                    Text("Beach suggestions").font(.title2.bold())
                    ForEach(suggestions) { beach in
                        Button {
                            focused = false
                            store.screen = .beach(beach)
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "water.waves").foregroundStyle(SoundSurfTheme.ocean)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(beach.name).font(.headline)
                                    Text(beach.region).font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Image(systemName: "chevron.right").font(.caption)
                            }.padding(14).background(.white, in: RoundedRectangle(cornerRadius: 14))
                        }.buttonStyle(.plain)
                    }
                    if !searchStatus.isEmpty {
                        Text(searchStatus).font(.footnote).foregroundStyle(.secondary)
                    }
                }
            }.padding()
        }
        .scrollDismissesKeyboard(.interactively)
        .task(id: term) { await autocomplete(term) }
    }

    private func autocomplete(_ value: String) async {
        remote = []
        remoteQuery = value
        guard value.count >= 2 else {
            searchStatus = value.isEmpty ? "" : "Keep typing to search more beaches."
            return
        }
        searchStatus = "Looking for beaches…"
        do {
            try await Task.sleep(for: .milliseconds(350))
            let results = try await BeachSearchService.remoteMatches(value)
            try Task.checkCancellation()
            guard term == value else { return }
            remote = results
            remoteQuery = value
            searchStatus = suggestions.isEmpty ? "No matching U.S. beaches. Try a beach name or nearby city." : ""
        } catch {
            guard !Task.isCancelled, term == value else { return }
            searchStatus = suggestions.isEmpty ? "Live search is unavailable or found no beaches. Try another name." : ""
        }
    }
}

struct BeachTile: View {
    @EnvironmentObject private var store: AppStore
    let beach: Beach

    var body: some View {
        Button {
            store.screen = .beach(beach)
        } label: {
            HStack(spacing: 13) {
                BeachPhoto(beach: beach).frame(width: 100, height: 86)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                VStack(alignment: .leading, spacing: 6) {
                    Text(beach.name).font(.headline)
                    Text(beach.region).font(.caption).foregroundStyle(.secondary)
                }
                Spacer(minLength: 4)
                if store.isFavorite(beach) {
                    Image(systemName: "bookmark.fill").foregroundStyle(SoundSurfTheme.ocean)
                }
                Image(systemName: "chevron.right").font(.caption)
            }.padding(10).background(.white, in: RoundedRectangle(cornerRadius: 18))
        }.buttonStyle(.plain)
    }
}

struct BeachPhoto: View {
    let beach: Beach
    private var asset: String {
        switch beach.id {
        case "waikiki", "cocoa", "gin-beach": return "OceanHorizon"
        case "huntington", "rockaway": return "OceanBlue"
        default: return "OceanWave"
        }
    }
    var body: some View {
        GeometryReader { proxy in
            Image(asset)
                .resizable().scaledToFill()
                .frame(width: proxy.size.width, height: proxy.size.height)
                .clipped()
        }.accessibilityLabel("Illustrative ocean wave photograph, NOAA")
    }
}
