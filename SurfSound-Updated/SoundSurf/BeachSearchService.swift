import Foundation
import MapKit

@MainActor
enum BeachSearchService {
    static func localMatches(_ query: String) -> [Beach] {
        let words = normalize(query).split(separator: " ")
        guard !words.isEmpty else { return [] }
        return Beach.catalog.filter { beach in
            let searchable = normalize(beach.name + " beach " + beach.region)
            return words.allSatisfy { searchable.contains($0) }
        }
    }

    static func remoteMatches(_ query: String) async throws -> [Beach] {
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = normalize(query).contains("beach") ? query : query + " beach"
        request.resultTypes = .pointOfInterest
        request.pointOfInterestFilter = MKPointOfInterestFilter(including: [.beach])
        let search = MKLocalSearch(request: request)
        let response = try await search.start()
        try Task.checkCancellation()
        var seen = Set<String>()
        return response.mapItems.compactMap { item in
            guard let name = item.name, !name.isEmpty,
                  item.placemark.isoCountryCode == "US",
                  item.pointOfInterestCategory == .beach else { return nil }
            let coordinate = item.placemark.coordinate
            guard CLLocationCoordinate2DIsValid(coordinate) else { return nil }
            let existing = Beach.catalog.first {
                let near = abs($0.latitude - coordinate.latitude) < 0.035 &&
                    abs($0.longitude - coordinate.longitude) < 0.035
                return near && (normalize(name).contains(normalize($0.name)) ||
                    normalize($0.name).contains(normalize(name)))
            }
            let region = [item.placemark.locality, item.placemark.administrativeArea]
                .compactMap { $0 }.joined(separator: ", ")
            let id = "map-\(normalize(name))-\(Int((coordinate.latitude * 10000).rounded()))-\(Int((coordinate.longitude * 10000).rounded()))"
            let beach = existing ?? Beach(id: id, name: name, region: region.isEmpty ? "United States" : region,
                latitude: coordinate.latitude, longitude: coordinate.longitude, orientation: nil)
            return seen.insert(beach.id).inserted ? beach : nil
        }
    }

    private static func normalize(_ value: String) -> String {
        value.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
            .lowercased().replacingOccurrences(of: "'", with: "")
    }
}
