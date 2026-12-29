import Foundation
import OpenMeteoSdk

enum SurfAPIError: LocalizedError {
    case invalidURL
    case noForecast

    var errorDescription: String? {
        switch self {
        case .invalidURL: "The forecast URL could not be created."
        case .noForecast: "No forecast is available for this beach right now."
        }
    }
}

actor OpenMeteoService {
    static let shared = OpenMeteoService()
    private let apiKey: String? = nil

    func conditions(for beach: Beach) async throws -> SurfConditions {
        async let marine = fetchMarine(for: beach)
        async let weather = fetchWeather(for: beach)
        let (marineData, weatherData) = try await (marine, weather)
        let now = Date()
        guard let marineIndex = marineData.time.nearestIndex(to: now),
              let weatherIndex = weatherData.time.nearestIndex(to: now) else {
            throw SurfAPIError.noForecast
        }
        return SurfConditions(
            time: marineData.time[marineIndex],
            waveHeightMeters: marineData.waveHeight.finiteValue(at: marineIndex),
            wavePeriodSeconds: marineData.wavePeriod.finiteValue(at: marineIndex),
            waveDirectionDegrees: marineData.waveDirection.finiteValue(at: marineIndex),
            swellHeightMeters: marineData.swellWaveHeight.finiteValue(at: marineIndex),
            swellPeriodSeconds: marineData.swellWavePeriod.finiteValue(at: marineIndex),
            swellDirectionDegrees: marineData.swellWaveDirection.finiteValue(at: marineIndex),
            currentVelocityKmh: marineData.oceanCurrentVelocity.finiteValue(at: marineIndex),
            currentDirectionDegrees: marineData.oceanCurrentDirection.finiteValue(at: marineIndex),
            seaSurfaceTemperatureC: marineData.seaSurfaceTemperature.finiteValue(at: marineIndex),
            seaLevelHeightMeters: marineData.seaLevelHeightMSL.finiteValue(at: marineIndex),
            tideState: tideState(values: marineData.seaLevelHeightMSL, index: marineIndex),
            windSpeedKmh: weatherData.windSpeed10m.finiteValue(at: weatherIndex),
            windDirectionDegrees: weatherData.windDirection10m.finiteValue(at: weatherIndex),
            windGustsKmh: weatherData.windGusts10m.finiteValue(at: weatherIndex)
        )
    }

    private func tideState(values: [Float], index: Int) -> String {
        guard values.indices.contains(index), values[index].isFinite else { return "Unavailable" }
        let current = values[index]
        let valid = values.filter(\.isFinite)
        guard let low = valid.min(), let high = valid.max(), high > low else { return "Unavailable" }
        let position = (current - low) / (high - low)
        let previous = values.indices.contains(index - 1) ? values[index - 1] : current
        let next = values.indices.contains(index + 1) ? values[index + 1] : current
        if position >= 0.82 { return "High tide" }
        if position <= 0.18 { return "Low tide" }
        return next > previous ? "Rising tide" : "Falling tide"
    }

    private func fetchMarine(for beach: Beach) async throws -> MarineData {
        // The variable order must match variables(at:) below.
        let variables = [
            "wave_height", "wave_period", "wave_direction",
            "swell_wave_height", "swell_wave_period", "swell_wave_direction",
            "ocean_current_velocity", "ocean_current_direction",
            "sea_surface_temperature", "sea_level_height_msl"
        ]
        var components = URLComponents(string: "https://marine-api.open-meteo.com/v1/marine")
        components?.queryItems = commonQuery(for: beach) + [
            URLQueryItem(name: "hourly", value: variables.joined(separator: ",")),
            URLQueryItem(name: "forecast_days", value: "3"),
            URLQueryItem(name: "cell_selection", value: "sea"),
            URLQueryItem(name: "format", value: "flatbuffers")
        ]
        addAPIKey(to: &components)
        guard let url = components?.url else { throw SurfAPIError.invalidURL }
        let responses = try await WeatherApiResponse.fetch(url: url)
        guard let response = responses.first, let hourly = response.hourly else { throw SurfAPIError.noForecast }
        return MarineData(
            time: hourly.getDateTime(offset: response.utcOffsetSeconds),
            waveHeight: hourly.variables(at: 0)?.values ?? [],
            wavePeriod: hourly.variables(at: 1)?.values ?? [],
            waveDirection: hourly.variables(at: 2)?.values ?? [],
            swellWaveHeight: hourly.variables(at: 3)?.values ?? [],
            swellWavePeriod: hourly.variables(at: 4)?.values ?? [],
            swellWaveDirection: hourly.variables(at: 5)?.values ?? [],
            oceanCurrentVelocity: hourly.variables(at: 6)?.values ?? [],
            oceanCurrentDirection: hourly.variables(at: 7)?.values ?? [],
            seaSurfaceTemperature: hourly.variables(at: 8)?.values ?? [],
            seaLevelHeightMSL: hourly.variables(at: 9)?.values ?? []
        )
    }

    private func fetchWeather(for beach: Beach) async throws -> WeatherData {
        let variables = ["wind_speed_10m", "wind_direction_10m", "wind_gusts_10m"]
        var components = URLComponents(string: "https://api.open-meteo.com/v1/forecast")
        components?.queryItems = commonQuery(for: beach) + [
            URLQueryItem(name: "hourly", value: variables.joined(separator: ",")),
            URLQueryItem(name: "forecast_days", value: "3"),
            URLQueryItem(name: "format", value: "flatbuffers")
        ]
        addAPIKey(to: &components)
        guard let url = components?.url else { throw SurfAPIError.invalidURL }
        let responses = try await WeatherApiResponse.fetch(url: url)
        guard let response = responses.first, let hourly = response.hourly else { throw SurfAPIError.noForecast }
        return WeatherData(
            time: hourly.getDateTime(offset: response.utcOffsetSeconds),
            windSpeed10m: hourly.variables(at: 0)?.values ?? [],
            windDirection10m: hourly.variables(at: 1)?.values ?? [],
            windGusts10m: hourly.variables(at: 2)?.values ?? []
        )
    }

    private func commonQuery(for beach: Beach) -> [URLQueryItem] {
        [
            URLQueryItem(name: "latitude", value: String(beach.latitude)),
            URLQueryItem(name: "longitude", value: String(beach.longitude)),
            URLQueryItem(name: "timezone", value: "GMT")
        ]
    }

    private func addAPIKey(to components: inout URLComponents?) {
        guard let apiKey, !apiKey.isEmpty else { return }
        components?.queryItems?.append(URLQueryItem(name: "apikey", value: apiKey))
    }
}

private struct MarineData {
    let time: [Date]
    let waveHeight: [Float]
    let wavePeriod: [Float]
    let waveDirection: [Float]
    let swellWaveHeight: [Float]
    let swellWavePeriod: [Float]
    let swellWaveDirection: [Float]
    let oceanCurrentVelocity: [Float]
    let oceanCurrentDirection: [Float]
    let seaSurfaceTemperature: [Float]
    let seaLevelHeightMSL: [Float]
}

private struct WeatherData {
    let time: [Date]
    let windSpeed10m: [Float]
    let windDirection10m: [Float]
    let windGusts10m: [Float]
}

private extension Array where Element == Date {
    func nearestIndex(to date: Date) -> Int? {
        indices.min { abs(self[$0].timeIntervalSince(date)) < abs(self[$1].timeIntervalSince(date)) }
    }
}

private extension Array where Element == Float {
    func finiteValue(at index: Int) -> Double? {
        guard indices.contains(index), self[index].isFinite else { return nil }
        return Double(self[index])
    }
}
