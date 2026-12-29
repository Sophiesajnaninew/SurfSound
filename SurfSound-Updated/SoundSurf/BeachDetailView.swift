import SwiftUI

struct BeachDetailView: View {
    let beach: Beach
    @EnvironmentObject private var store: AppStore
    @State private var conditions: SurfConditions?
    @State private var errorMessage: String?
    @State private var loading = true

    private var assessment: SurfAssessment? {
        guard let conditions, conditions.waveHeightMeters != nil, conditions.windSpeedKmh != nil else { return nil }
        return SurfScoreCalculator.assess(conditions, beach: beach, level: store.level)
    }

    var body: some View {
        ZStack {
            SoundSurfTheme.sand.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    BeachPhoto(beach: beach)
                        .frame(height: 210).clipShape(RoundedRectangle(cornerRadius: 24))
                    Text("Illustrative ocean photograph · NOAA")
                        .font(.caption).foregroundStyle(.secondary)
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(beach.name).font(.system(size: 30, weight: .semibold, design: .serif))
                            Text(beach.region).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button { Task { await store.toggleFavorite(beach) } } label: {
                            if store.savingBeachID == beach.id { ProgressView() }
                            else {
                                Image(systemName: store.isFavorite(beach) ? "bookmark.fill" : "bookmark")
                                    .font(.title2).foregroundStyle(SoundSurfTheme.ocean)
                            }
                        }.disabled(store.isBusy)
                            .accessibilityLabel(store.isFavorite(beach) ? "Remove saved beach" : "Save beach")
                    }

                    if loading {
                        ProgressView("Reading today’s conditions...").frame(maxWidth: .infinity).padding(50)
                    } else if let errorMessage {
                        ContentUnavailableView("Forecast unavailable", systemImage: "wifi.exclamationmark", description: Text(errorMessage))
                    } else if let conditions {
                        if let assessment {
                            ScoreCard(assessment: assessment, level: store.level)
                        } else {
                            Text("Not enough forecast data for a surf score.").font(.headline)
                        }
                        Text("What’s behind your score").font(.title2.bold())
                        LazyVGrid(columns: [.init(.flexible()), .init(.flexible())], spacing: 12) {
                            MetricCard(title: "Wave size", value: feet(conditions.waveHeightMeters), detail: "Overall height", icon: "water.waves")
                            MetricCard(title: "Swell", value: feet(conditions.swellHeightMeters), detail: seconds(conditions.swellPeriodSeconds), icon: "wave.3.right")
                            MetricCard(title: "Wind", value: speed(conditions.windSpeedKmh), detail: compass(conditions.windDirectionDegrees) + " · 10 m forecast", icon: "wind")
                            MetricCard(title: "Current", value: speed(conditions.currentVelocityKmh), detail: compass(conditions.currentDirectionDegrees) + " · modeled velocity", icon: "arrow.up.right")
                            MetricCard(title: "Water", value: fahrenheit(conditions.seaSurfaceTemperatureC), detail: "Surface temp", icon: "thermometer.medium")
                            MetricCard(title: "Tide", value: conditions.tideState, detail: "From hourly sea-level trend", icon: "arrow.up.and.down")
                        }
                        Text("Forecast models can miss local hazards. This is not a rip-current warning or a substitute for lifeguards, posted signs, or local knowledge.")
                            .font(.footnote).foregroundStyle(.secondary).padding(.top, 4)
                        Link("Data from Open-Meteo", destination: URL(string: "https://open-meteo.com/en/docs/marine-weather-api")!)
                            .font(.footnote)
                    }
                }.padding()
            }
        }
        .foregroundStyle(SoundSurfTheme.deepBlue)
        .task { await load() }
        .refreshable { await load() }
    }

    private func load() async {
        loading = true; errorMessage = nil
        do { conditions = try await OpenMeteoService.shared.conditions(for: beach) }
        catch { if !Task.isCancelled { errorMessage = error.localizedDescription } }
        loading = false
    }
}

private struct ScoreCard: View {
    let assessment: SurfAssessment
    let level: SurfLevel
    private var color: Color {
        switch assessment.colorName {
        case "green": SoundSurfTheme.green
        case "yellow": SoundSurfTheme.yellow
        case "orange": SoundSurfTheme.orange
        default: SoundSurfTheme.red
        }
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("\(assessment.score)").font(.system(size: 62, weight: .bold, design: .rounded))
                Text("/100").font(.title3)
                Spacer()
                Text(assessment.label).font(.headline).padding(.horizontal, 12).padding(.vertical, 8).background(.white.opacity(0.7), in: Capsule())
            }
            Text("Personalized for a \(level.rawValue.lowercased()) surfer").font(.subheadline.bold())
            Text(assessment.summary).font(.subheadline)
        }
        .padding(20).background(color.opacity(0.34), in: RoundedRectangle(cornerRadius: 24))
    }
}

private struct MetricCard: View {
    let title: String; let value: String; let detail: String; let icon: String
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: icon).foregroundStyle(SoundSurfTheme.ocean)
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text(value).font(.title3.bold())
            Text(detail).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(14)
        .background(.white, in: RoundedRectangle(cornerRadius: 16))
    }
}

private func feet(_ meters: Double?) -> String { meters.map { String(format: "%.1f ft", $0 * 3.28084) } ?? "—" }
private func seconds(_ value: Double?) -> String { value.map { String(format: "%.1f sec period", $0) } ?? "Period unavailable" }
private func speed(_ value: Double?) -> String { value.map { String(format: "%.1f km/h", $0) } ?? "—" }
private func fahrenheit(_ celsius: Double?) -> String { celsius.map { String(format: "%.0f°F", $0 * 9 / 5 + 32) } ?? "—" }
private func compass(_ degrees: Double?) -> String {
    guard let degrees, degrees.isFinite else { return "Direction unavailable" }
    let points = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
    let normalized = (degrees.truncatingRemainder(dividingBy: 360) + 360).truncatingRemainder(dividingBy: 360)
    return points[Int((normalized + 22.5) / 45) % 8]
}
