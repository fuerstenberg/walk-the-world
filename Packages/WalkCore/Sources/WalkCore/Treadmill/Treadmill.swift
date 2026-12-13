import Foundation

public struct TreadmillSample: Equatable, Sendable {
    public var speedKmh: Double
    /// Zähler des Geräts, nicht die Strecke der Session.
    public var totalDistanceM: Double?
    public var steps: Int?
    public var kcal: Double?
    public var elapsedS: Int?
    public var timestamp: Date

    public init(speedKmh: Double, totalDistanceM: Double? = nil, steps: Int? = nil,
                kcal: Double? = nil, elapsedS: Int? = nil, timestamp: Date) {
        self.speedKmh = speedKmh
        self.totalDistanceM = totalDistanceM
        self.steps = steps
        self.kcal = kcal
        self.elapsedS = elapsedS
        self.timestamp = timestamp
    }
}

public enum TreadmillStatus: Equatable, Sendable {
    case bluetoothOff, unauthorized, searching, connecting, connected(name: String), unsupported(name: String), disconnected

    public var isConnected: Bool { if case .connected = self { true } else { false } }
}

public struct SpeedRange: Equatable, Sendable {
    public var minKmh, maxKmh, stepKmh: Double
    public init(minKmh: Double, maxKmh: Double, stepKmh: Double) {
        self.minKmh = minKmh; self.maxKmh = maxKmh; self.stepKmh = stepKmh
    }
    public static let standard = SpeedRange(minKmh: 0.5, maxKmh: 6.0, stepKmh: 0.5)
    public func clamp(_ kmh: Double) -> Double { min(max(kmh, minKmh), maxKmh) }
}

@MainActor public protocol Treadmill: AnyObject {
    var status: AsyncStream<TreadmillStatus> { get }
    var samples: AsyncStream<TreadmillSample> { get }
    var speedRange: SpeedRange { get }
    func connect()
    func start() async throws
    func stop() async throws
    /// Wird auf `speedRange` begrenzt. Startet ein stehendes Band nicht.
    func setSpeed(kmh: Double) async throws
}
