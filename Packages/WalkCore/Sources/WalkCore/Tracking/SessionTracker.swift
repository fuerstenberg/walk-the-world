import Foundation

public struct SessionTotals: Equatable, Sendable {
    public var distanceM, kcal, durationS: Double
    public var steps: Int
    public init(distanceM: Double = 0, kcal: Double = 0, durationS: Double = 0, steps: Int = 0) {
        self.distanceM = distanceM; self.kcal = kcal; self.durationS = durationS; self.steps = steps
    }
}

public enum TrackerEvent: Equatable, Sendable { case started, ended }

/// Macht aus den Meldungen des Pads Sessions mit Strecke, Dauer, Schritten und Energie.
public struct SessionTracker: Sendable {
    public static let pauseThresholdS: TimeInterval = 300
    private static let maxStepS: TimeInterval = 5

    public private(set) var totals: SessionTotals
    public private(set) var isActive: Bool
    public private(set) var lastActivity: Date?

    public var heightCm, weightKg: Double?
    private var last: TreadmillSample?
    /// Letzter Zählerstand, auch wenn danach Meldungen ohne Strecke kamen.
    private var lastCounterM: Double?
    /// Anteil der Schritte aus Gerätewerten bzw. Vorlauf; der Rest wird aus `estimatedM` berechnet,
    /// damit sich bei vielen kleinen Teilstrecken keine Rundungsfehler aufsummieren.
    private var countedSteps: Int
    private var estimatedM = 0.0

    public init(heightCm: Double?, weightKg: Double?, resuming: SessionTotals? = nil, lastActivity: Date? = nil) {
        self.heightCm = heightCm
        self.weightKg = weightKg
        totals = resuming ?? SessionTotals()
        countedSteps = totals.steps
        isActive = resuming != nil
        self.lastActivity = lastActivity
    }

    public static func canResume(lastActivity: Date, now: Date) -> Bool {
        now.timeIntervalSince(lastActivity) <= pauseThresholdS
    }

    /// Liefert die neu gelaufenen Meter und ggf. ein Ereignis. `.started` bei schon aktiver Session
    /// heißt: Die alte ist zu Ende, eine neue hat begonnen.
    public mutating func ingest(_ s: TreadmillSample) -> (deltaM: Double, event: TrackerEvent?) {
        let previous = last
        last = s
        let interval = previous.map { max(0, s.timestamp.timeIntervalSince($0.timestamp)) } ?? 0

        var counted: Double?
        if let now = s.totalDistanceM {
            counted = lastCounterM.map { max(0, now - $0) } ?? 0
            lastCounterM = now
        } else if lastCounterM != nil {
            counted = 0     // das Pad zählt selbst; die Strecke kommt mit der nächsten Meldung
        }
        let standingTooLong = lastActivity.map { s.timestamp.timeIntervalSince($0) > Self.pauseThresholdS } ?? false

        var event: TrackerEvent?
        if isActive, standingTooLong, (counted ?? 0) == 0 {
            if s.speedKmh == 0 {
                isActive = false
                return (0, .ended)
            }
            begin()
            event = .started
        } else if !isActive {
            guard s.speedKmh > 0 || (counted ?? 0) > 0 else { return (0, nil) }
            begin()
            event = .started
        }

        // Das erste Sample einer Session setzt nur den Bezugspunkt für die Zeit.
        let shortInterval = event == .started ? 0 : min(interval, Self.maxStepS)
        let delta = counted ?? s.speedKmh / 3.6 * shortInterval
        var seconds = s.speedKmh > 0 ? shortInterval : 0
        var walkingSpeed = s.speedKmh
        if let counted, counted > 0 {
            // Nach einer Verbindungslücke zählt die Zeit, die für die nachgemeldete Strecke nötig war –
            // auch wenn das Band inzwischen wieder steht.
            if walkingSpeed == 0 { walkingSpeed = previous.map(\.speedKmh).flatMap { $0 > 0 ? $0 : nil } ?? 3.5 }
            seconds = min(interval, max(seconds, counted / (walkingSpeed / 3.6)))
        }

        totals.distanceM += delta
        totals.durationS += seconds
        if let a = previous?.steps, let b = s.steps {
            countedSteps += max(0, b - a)
        } else if s.steps == nil {
            estimatedM += delta
        }
        totals.steps = countedSteps + Estimates.steps(distanceM: estimatedM, heightCm: heightCm)
        if let a = previous?.kcal, let b = s.kcal {
            totals.kcal += max(0, b - a)
        } else if s.kcal == nil {
            totals.kcal += Estimates.kcal(speedKmh: walkingSpeed, seconds: seconds, weightKg: weightKg)
        }
        if s.speedKmh > 0 || delta > 0 { lastActivity = s.timestamp }
        return (delta, event)
    }

    public mutating func end() -> TrackerEvent? {
        guard isActive else { return nil }
        isActive = false
        return .ended
    }

    private mutating func begin() {
        isActive = true
        totals = SessionTotals()
        countedSteps = 0
        estimatedM = 0
    }
}
