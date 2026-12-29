import Foundation

enum SurfScoreCalculator {
    static func assess(_ conditions: SurfConditions, beach: Beach, level: SurfLevel) -> SurfAssessment {
        let wave = waveScore(height: conditions.waveHeightMeters, period: conditions.swellPeriodSeconds, level: level)
        let wind = windScore(speed: conditions.windSpeedKmh, windDirection: conditions.windDirectionDegrees, beachOrientation: beach.orientation)
        let safety = safetyScore(waveHeight: conditions.waveHeightMeters, current: conditions.currentVelocityKmh, gusts: conditions.windGustsKmh, level: level)
        let total = Int((wave * 0.40 + wind * 0.25 + safety * 0.35).rounded())

        let label: String
        let summary: String
        switch total {
        case 75...:
            label = "Good for you"
            summary = "Conditions look suitable for your level. Check the beach and lifeguard guidance before entering."
        case 55..<75:
            label = "Use caution"
            summary = "Some conditions are workable, but at least one factor deserves extra attention."
        case 35..<55:
            label = "Challenging"
            summary = "Conditions may be difficult for your level. Consider waiting or surfing with experienced support."
        default:
            label = "Stay out"
            summary = "The modeled conditions are not a good match for your level right now."
        }
        return SurfAssessment(score: max(0, min(100, total)), label: label, summary: summary, waveScore: wave, windScore: wind, safetyScore: safety)
    }

    private static func waveScore(height: Double?, period: Double?, level: SurfLevel) -> Double {
        guard let height else { return 50 }
        let ideal: ClosedRange<Double>
        switch level {
        case .beginner: ideal = 0.3...1.0
        case .intermediate: ideal = 0.6...1.8
        case .expert: ideal = 1.0...3.0
        }
        var score = rangeScore(height, ideal: ideal, tolerance: 1.2)
        if let period { score += min(10, max(-10, (period - 8) * 2)) }
        return clamp(score)
    }

    private static func windScore(speed: Double?, windDirection: Double?, beachOrientation: Double?) -> Double {
        guard let speed else { return 50 }
        var score = 100 - min(75, speed * 2.2)
        if let windDirection, let beachOrientation {
            let offshoreDirection = (beachOrientation + 180).truncatingRemainder(dividingBy: 360)
            let difference = angularDifference(windDirection, offshoreDirection)
            score += difference < 45 ? 15 : (difference > 135 ? -15 : 0)
        }
        return clamp(score)
    }

    private static func safetyScore(waveHeight: Double?, current: Double?, gusts: Double?, level: SurfLevel) -> Double {
        var score = 100.0
        if waveHeight == nil { score -= 40 }
        if current == nil { score -= 25 }
        if gusts == nil { score -= 15 }
        let currentLimit: Double = level == .beginner ? 1.2 : (level == .intermediate ? 2.0 : 3.0)
        if let current, current > currentLimit { score -= min(55, (current - currentLimit) * 28) }
        let waveLimit: Double = level == .beginner ? 1.2 : (level == .intermediate ? 2.2 : 3.5)
        if let waveHeight, waveHeight > waveLimit { score -= min(40, (waveHeight - waveLimit) * 22) }
        if let gusts, gusts > 35 { score -= min(30, (gusts - 35) * 1.2) }
        return clamp(score)
    }

    private static func rangeScore(_ value: Double, ideal: ClosedRange<Double>, tolerance: Double) -> Double {
        if ideal.contains(value) { return 90 }
        let distance = value < ideal.lowerBound ? ideal.lowerBound - value : value - ideal.upperBound
        return 90 - min(80, distance / tolerance * 80)
    }

    private static func angularDifference(_ a: Double, _ b: Double) -> Double {
        let diff = abs(a - b).truncatingRemainder(dividingBy: 360)
        return min(diff, 360 - diff)
    }

    private static func clamp(_ value: Double) -> Double { max(0, min(100, value)) }
}
