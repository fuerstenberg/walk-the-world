import Foundation
import Testing
@testable import WalkCore

@MainActor struct SimulatedTreadmillTests {
    @Test func countsDistanceWhileRunning() async throws {
        let t = SimulatedTreadmill()
        try await t.start()
        try await t.setSpeed(kmh: 3.6)
        for _ in 0..<10 { t.advance(seconds: 1) }
        #expect(abs(t.current.totalDistanceM! - 10) < 0.01)
    }

    @Test func clampsSpeedToRange() async throws {
        let t = SimulatedTreadmill()
        try await t.start()
        try await t.setSpeed(kmh: 99)
        #expect(t.current.speedKmh == 6.0)
    }

    @Test func stopHaltsDistance() async throws {
        let t = SimulatedTreadmill()
        try await t.start()
        t.advance(seconds: 10)
        try await t.stop()
        let before = t.current.totalDistanceM
        t.advance(seconds: 10)
        #expect(t.current.speedKmh == 0)
        #expect(t.current.totalDistanceM == before)
    }

    @Test func speedChangeAloneNeverStartsBelt() async throws {
        let t = SimulatedTreadmill()
        try await t.setSpeed(kmh: 4)
        t.advance(seconds: 5)
        #expect(t.current.speedKmh == 0)
        #expect(t.current.totalDistanceM == 0)
    }
}
