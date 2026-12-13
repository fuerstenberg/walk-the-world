import Foundation
import SwiftData
import WalkCore

@Model final class Profile {
    @Attribute(.unique) var id: UUID
    var name: String
    var colorHex: String
    var heightCm: Double?
    var weightKg: Double?
    var lastLat: Double?
    var lastLng: Double?
    var lastHeading: Double?
    var lastPlaceName: String?
    var createdAt: Date
    @Relationship(deleteRule: .cascade, inverse: \WalkSession.profile) var sessions: [WalkSession] = []

    init(name: String, colorHex: String, heightCm: Double? = nil, weightKg: Double? = nil) {
        id = UUID()
        self.name = name
        self.colorHex = colorHex
        self.heightCm = heightCm
        self.weightKg = weightKg
        createdAt = .now
    }

    var lastCoordinate: Coordinate? {
        guard let lastLat, let lastLng else { return nil }
        return Coordinate(lat: lastLat, lng: lastLng)
    }

    var totals: ProfileTotals {
        sessions.reduce(into: ProfileTotals()) {
            $0.distanceM += $1.distanceM
            $0.kcal += $1.kcal
            $0.durationS += $1.durationS
            $0.steps += $1.steps
            $0.sessionCount += 1
        }
    }
}

struct ProfileTotals: Equatable {
    var distanceM = 0.0, kcal = 0.0, durationS = 0.0
    var steps = 0, sessionCount = 0
}

@Model final class WalkSession {
    /// Bleibt stabil; die spätere iPhone-App erkennt daran bereits übertragene Läufe.
    @Attribute(.unique) var id: UUID
    var profile: Profile?
    var startedAt: Date
    var endedAt: Date?
    var lastActivityAt: Date
    var distanceM = 0.0
    var steps = 0
    var kcal = 0.0
    var durationS = 0.0
    var startLat: Double?
    var startLng: Double?
    var placeName: String?
    var trackData = Data()

    init(profile: Profile?, startedAt: Date) {
        id = UUID()
        self.profile = profile
        self.startedAt = startedAt
        lastActivityAt = startedAt
    }

    var track: [Coordinate] {
        get { (try? JSONDecoder().decode([Coordinate].self, from: trackData)) ?? [] }
        set { trackData = (try? JSONEncoder().encode(newValue)) ?? Data() }
    }

    var sessionTotals: SessionTotals {
        get { SessionTotals(distanceM: distanceM, kcal: kcal, durationS: durationS, steps: steps) }
        set { distanceM = newValue.distanceM; kcal = newValue.kcal; durationS = newValue.durationS; steps = newValue.steps }
    }
}
