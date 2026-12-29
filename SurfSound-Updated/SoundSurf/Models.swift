import Foundation

enum SurfLevel: String, CaseIterable, Codable, Identifiable {
    case beginner = "Beginner"
    case intermediate = "Intermediate"
    case expert = "Expert"
    var id: String { rawValue }
}

struct Beach: Identifiable, Hashable, Codable {
    let id: String
    let name: String
    let region: String
    let latitude: Double
    let longitude: Double
    /// Approximate direction the beach faces. Unknown for searched locations.
    let orientation: Double?

    static let featured: [Beach] = [
        .init(id: "waikiki", name: "Waikiki Beach", region: "Honolulu, Hawaii", latitude: 21.275, longitude: -157.827, orientation: 220),
        .init(id: "huntington", name: "Huntington Beach", region: "Orange County, California", latitude: 33.655, longitude: -118.003, orientation: 215),
        .init(id: "malibu-surfrider", name: "Malibu Surfrider Beach", region: "Malibu, California", latitude: 34.037, longitude: -118.678, orientation: 180),
        .init(id: "cocoa", name: "Cocoa Beach", region: "Brevard County, Florida", latitude: 28.367, longitude: -80.603, orientation: 90),
        .init(id: "cape-hatteras", name: "Cape Hatteras", region: "Outer Banks, North Carolina", latitude: 35.251, longitude: -75.529, orientation: 90)
    ]
    static let samples: [Beach] = [
        .init(id: "ditch-plains", name: "Ditch Plains", region: "Montauk, New York", latitude: 41.0395, longitude: -71.8954, orientation: 135),
        .init(id: "main-beach", name: "Main Beach", region: "East Hampton, New York", latitude: 40.9489, longitude: -72.1894, orientation: 160),
        .init(id: "gin-beach", name: "Gin Beach", region: "Montauk, New York", latitude: 41.0733, longitude: -71.9392, orientation: 10),
        .init(id: "coopers-beach", name: "Coopers Beach", region: "Southampton, New York", latitude: 40.8744, longitude: -72.4143, orientation: 165),
        .init(id: "rockaway", name: "Rockaway Beach", region: "Queens, New York", latitude: 40.5830, longitude: -73.8166, orientation: 155)
    ]
    static let catalog = featured + samples
}

struct SurfConditions {
    let time: Date
    let waveHeightMeters: Double?
    let wavePeriodSeconds: Double?
    let waveDirectionDegrees: Double?
    let swellHeightMeters: Double?
    let swellPeriodSeconds: Double?
    let swellDirectionDegrees: Double?
    let currentVelocityKmh: Double?
    let currentDirectionDegrees: Double?
    let seaSurfaceTemperatureC: Double?
    let seaLevelHeightMeters: Double?
    let tideState: String
    let windSpeedKmh: Double?
    let windDirectionDegrees: Double?
    let windGustsKmh: Double?
}

struct SurfAssessment {
    let score: Int
    let label: String
    let summary: String
    let waveScore: Double
    let windScore: Double
    let safetyScore: Double

    var colorName: String {
        switch score {
        case 75...: "green"
        case 55..<75: "yellow"
        case 35..<55: "orange"
        default: "red"
        }
    }
}
