import Foundation

/// Schätzwerte für alles, was das Pad nicht selbst meldet.
public enum Estimates {
    public static func stepLengthM(heightCm: Double?) -> Double {
        guard let heightCm, heightCm > 0 else { return 0.70 }
        return heightCm * 0.415 / 100
    }

    public static func steps(distanceM: Double, heightCm: Double?) -> Int {
        Int((distanceM / stepLengthM(heightCm: heightCm)).rounded())
    }

    /// MET × Körpergewicht × Stunden.
    public static func kcal(speedKmh: Double, seconds: Double, weightKg: Double?) -> Double {
        guard speedKmh > 0 else { return 0 }
        let met = switch speedKmh {
        case ..<3.2: 2.8
        case ..<4.8: 3.5
        case ..<6.4: 5.0
        default: 6.3
        }
        return met * (weightKg ?? 75) * seconds / 3600
    }
}
