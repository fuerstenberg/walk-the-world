import Foundation
import Testing
@testable import WalkCore

struct EstimatesTests {
    @Test func estimates() {
        #expect(abs(Estimates.stepLengthM(heightCm: 180) - 0.747) < 1e-9)
        #expect(Estimates.stepLengthM(heightCm: nil) == 0.70)
        #expect(Estimates.steps(distanceM: 747, heightCm: 180) == 1000)
        #expect(abs(Estimates.kcal(speedKmh: 3.5, seconds: 3600, weightKg: 80) - 280) < 1e-9)
        #expect(Estimates.kcal(speedKmh: 0, seconds: 3600, weightKg: 80) == 0)
    }
}

struct SessionTrackerTests {
    let t0 = Date(timeIntervalSince1970: 1_000_000)
    func s(_ t: Double, _ speed: Double = 3.6, _ dist: Double? = nil, steps: Int? = nil, kcal: Double? = nil) -> TreadmillSample {
        TreadmillSample(speedKmh: speed, totalDistanceM: dist, steps: steps, kcal: kcal, elapsedS: nil, timestamp: t0 + t)
    }

    @Test func countsCounterDifferences() {
        var t = SessionTracker(heightCm: nil, weightKg: nil)
        let first = t.ingest(s(0, 3.6, 100))
        #expect(first.deltaM == 0 && first.event == .started)
        #expect(t.ingest(s(10, 3.6, 110)).deltaM == 10)
        #expect(t.ingest(s(25, 3.6, 125)).deltaM == 15)
        #expect(t.totals.distanceM == 25)
        #expect(t.totals.durationS == 25)
    }

    @Test func creditsConnectionGap() {
        var t = SessionTracker(heightCm: nil, weightKg: nil)
        _ = t.ingest(s(0, 3.6, 125))
        #expect(t.ingest(s(90, 3.6, 260)).deltaM == 135)
        #expect(t.totals.durationS == 90)
    }

    @Test func counterResetIsNotNegative() {
        var t = SessionTracker(heightCm: nil, weightKg: nil)
        _ = t.ingest(s(0, 3.6, 260))
        #expect(t.ingest(s(1, 3.6, 3)).deltaM == 0)
        #expect(t.ingest(s(2, 3.6, 8)).deltaM == 5)
    }

    @Test func fallsBackToSpeedTimesTime() {
        var t = SessionTracker(heightCm: nil, weightKg: nil)
        _ = t.ingest(s(0))
        #expect(abs(t.ingest(s(1)).deltaM - 1) < 1e-9)
        #expect(abs(t.ingest(s(61)).deltaM - 5) < 1e-9)
        #expect(abs(t.totals.durationS - 6) < 1e-9)
    }

    @Test func standingBeltEndsSessionAfterThreshold() {
        var t = SessionTracker(heightCm: nil, weightKg: nil)
        _ = t.ingest(s(0, 3.6, 0)); _ = t.ingest(s(10, 3.6, 10))
        #expect(t.ingest(s(309, 0, 10)).event == nil)
        #expect(t.ingest(s(310, 3.6, 12)).event == nil)
        #expect(t.totals.distanceM == 12)
        #expect(t.ingest(s(611, 0, 12)).event == .ended)
        #expect(!t.isActive)
    }

    @Test func nextWalkStartsFromZero() {
        var t = SessionTracker(heightCm: nil, weightKg: nil)
        _ = t.ingest(s(0, 3.6, 0)); _ = t.ingest(s(10, 3.6, 10)); _ = t.ingest(s(400, 0, 10))
        #expect(t.ingest(s(500, 3.6, 10)).event == .started)
        #expect(t.totals == SessionTotals())
    }

    @Test func longGapWithoutProgressStartsNewSession() {
        var t = SessionTracker(heightCm: nil, weightKg: nil)
        _ = t.ingest(s(0, 3.6, 0)); _ = t.ingest(s(10, 3.6, 10))
        let r = t.ingest(s(1000, 3.6, 0))     // Pad war aus, Zähler zurückgesetzt
        #expect(r.event == .started)
        #expect(t.totals.distanceM == 0)
    }

    @Test func standingBeltBeforeWalkCountsNothing() {
        var t = SessionTracker(heightCm: nil, weightKg: nil)
        let r = t.ingest(s(0, 0, 50))
        #expect(r.deltaM == 0 && r.event == nil && !t.isActive)
    }

    @Test func prefersDeviceStepsAndCalories() {
        var t = SessionTracker(heightCm: nil, weightKg: nil)
        _ = t.ingest(s(0, 3.6, 0, steps: 100, kcal: 5))
        _ = t.ingest(s(10, 3.6, 10, steps: 114, kcal: 6))
        #expect(t.totals.steps == 14)
        #expect(t.totals.kcal == 1)
    }

    @Test func estimatesStepsFromManySmallDeltas() {
        var t = SessionTracker(heightCm: nil, weightKg: nil)
        for i in 0...70 { _ = t.ingest(s(Double(i), 3.6, Double(i))) }
        #expect(t.totals.steps == 100)
        #expect(t.totals.kcal > 0)
    }

    @Test func resumesEarlierTotals() {
        let old = SessionTotals(distanceM: 500, kcal: 20, durationS: 600, steps: 700)
        var t = SessionTracker(heightCm: nil, weightKg: nil, resuming: old, lastActivity: t0)
        #expect(t.isActive)
        #expect(t.ingest(s(100, 3.6, 900)).event == nil)
        _ = t.ingest(s(110, 3.6, 910))
        #expect(t.totals.distanceM == 510)
        #expect(t.totals.steps >= 713)
    }

    @Test func endOnlyOnce() {
        var t = SessionTracker(heightCm: nil, weightKg: nil)
        #expect(t.end() == nil)
        _ = t.ingest(s(0))
        #expect(t.end() == .ended)
        #expect(t.end() == nil)
    }

    @Test func resumeWindow() {
        #expect(SessionTracker.canResume(lastActivity: t0, now: t0 + 300))
        #expect(!SessionTracker.canResume(lastActivity: t0, now: t0 + 301))
    }

    @Test func gapAfterEndedSessionIsStillCredited() {
        var t = SessionTracker(heightCm: nil, weightKg: nil)
        _ = t.ingest(s(0, 3.6, 0)); _ = t.ingest(s(10, 3.6, 10))
        _ = t.end()
        let r = t.ingest(s(700, 0, 600))      // weitergelaufen, am Pad gestoppt, erst dann wieder verbunden
        #expect(r.event == .started && r.deltaM == 590)
        #expect(t.totals.distanceM == 590 && t.totals.durationS > 0 && t.totals.kcal > 0)
    }

    @Test func counterSurvivesSamplesWithoutDistance() {
        var t = SessionTracker(heightCm: nil, weightKg: nil)
        _ = t.ingest(s(0, 3.6, 100)); _ = t.ingest(s(10, 3.6, 110))
        #expect(t.ingest(s(60, 3.6, nil)).deltaM == 0)
        #expect(t.ingest(s(61, 3.6, 161)).deltaM == 51)
        #expect(t.totals.distanceM == 61)
    }
}
