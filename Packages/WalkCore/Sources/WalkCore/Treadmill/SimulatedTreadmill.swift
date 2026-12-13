import Foundation

/// Laufband ohne Gerät, zum Entwickeln und Ausprobieren.
@MainActor public final class SimulatedTreadmill: Treadmill {
    public let status: AsyncStream<TreadmillStatus>
    public let samples: AsyncStream<TreadmillSample>
    public let speedRange = SpeedRange.standard
    public private(set) var current = TreadmillSample(speedKmh: 0, totalDistanceM: 0, timestamp: .now)

    private let statusOut: AsyncStream<TreadmillStatus>.Continuation
    private let samplesOut: AsyncStream<TreadmillSample>.Continuation
    private var ticker: Task<Void, Never>?

    public init() {
        (status, statusOut) = AsyncStream.makeStream()
        (samples, samplesOut) = AsyncStream.makeStream()
    }

    public func connect() {
        guard ticker == nil else { return }
        statusOut.yield(.connected(name: "Simuliertes Band"))
        ticker = Task { [weak self] in
            var last = Date.now
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                let now = Date.now
                self?.advance(seconds: now.timeIntervalSince(last))
                last = now
            }
        }
    }

    public func start() async throws {
        if current.speedKmh == 0 { current.speedKmh = 3.5 }
    }

    public func stop() async throws { current.speedKmh = 0 }

    public func setSpeed(kmh: Double) async throws {
        guard current.speedKmh > 0 else { return }
        current.speedKmh = speedRange.clamp(kmh)
    }

    /// Lässt Zeit vergehen und meldet den neuen Stand.
    public func advance(seconds: Double) {
        current.totalDistanceM = (current.totalDistanceM ?? 0) + current.speedKmh / 3.6 * seconds
        current.timestamp = .now
        samplesOut.yield(current)
    }
}
