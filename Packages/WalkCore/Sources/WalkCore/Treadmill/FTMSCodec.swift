import Foundation

/// Bluetooth Fitness Machine Service 1.0: Treadmill Data (2ACD), Supported Speed Range (2AD4), Control Point (2AD9).
public enum FTMSCodec {
    public static let requestControl = Data([0x00])
    public static let startOrResume = Data([0x07])
    public static let stop = Data([0x08, 0x01])

    public static func setTargetSpeed(kmh: Double) -> Data {
        let v = UInt16(max(0, min(kmh, 100)) * 100 + 0.5)
        return Data([0x02, UInt8(v & 0xFF), UInt8(v >> 8)])
    }

    /// `merging`: letzter Stand derselben Verbindung. Geräte dürfen einen Datensatz auf mehrere Pakete
    /// verteilen; fehlende Felder werden daraus übernommen. Ungültige Pakete liefern `nil`.
    public static func parseTreadmillData(_ data: Data, at: Date, merging previous: TreadmillSample? = nil) -> TreadmillSample? {
        var r = Reader(data)
        guard let flags = r.uint(2) else { return nil }
        func has(_ bit: Int) -> Bool { flags & (1 << bit) != 0 }

        var speed = previous?.speedKmh
        if !has(0) {                                    // Bit 0 gesetzt = Tempo kommt in einem anderen Paket
            guard let v = r.uint(2) else { return nil }
            speed = Double(v) / 100
        }
        guard let speed else { return nil }
        var s = TreadmillSample(speedKmh: speed, totalDistanceM: previous?.totalDistanceM, steps: previous?.steps,
                                kcal: previous?.kcal, elapsedS: previous?.elapsedS, timestamp: at)

        if has(1) { guard r.skip(2) else { return nil } }   // Durchschnittstempo
        if has(2) { guard let v = r.uint(3) else { return nil }; s.totalDistanceM = Double(v) }
        if has(3) { guard r.skip(4) else { return nil } }   // Steigung, Winkel
        if has(4) { guard r.skip(4) else { return nil } }   // Höhenmeter
        if has(5) { guard r.skip(1) else { return nil } }   // Pace
        if has(6) { guard r.skip(1) else { return nil } }   // Durchschnitts-Pace
        if has(7) {
            guard let total = r.uint(2), r.skip(3) else { return nil }
            s.kcal = total == 0xFFFF ? nil : Double(total)
        }
        if has(8) { guard r.skip(1) else { return nil } }   // Puls
        if has(9) { guard r.skip(1) else { return nil } }   // MET
        if has(10) { guard let v = r.uint(2) else { return nil }; s.elapsedS = v }
        return s
    }

    public static func parseSpeedRange(_ data: Data) -> SpeedRange? {
        var r = Reader(data)
        guard let lo = r.uint(2), let hi = r.uint(2), let step = r.uint(2), hi > lo, hi > 0 else { return nil }
        return SpeedRange(minKmh: Double(lo) / 100, maxKmh: Double(hi) / 100, stepKmh: Double(step) / 100)
    }

    public struct Response: Equatable, Sendable {
        public var opcode: UInt8
        public var success: Bool
        public init(opcode: UInt8, success: Bool) { self.opcode = opcode; self.success = success }
    }

    public static func parseResponse(_ data: Data) -> Response? {
        let b = [UInt8](data)
        guard b.count >= 3, b[0] == 0x80 else { return nil }
        return Response(opcode: b[1], success: b[2] == 0x01)
    }

    private struct Reader {
        let bytes: [UInt8]
        var pos = 0
        init(_ data: Data) { bytes = [UInt8](data) }

        mutating func uint(_ n: Int) -> Int? {
            guard pos + n <= bytes.count else { return nil }
            defer { pos += n }
            return (0..<n).reduce(0) { $0 | Int(bytes[pos + $1]) << (8 * $1) }
        }
        mutating func skip(_ n: Int) -> Bool { uint(n) != nil }
    }
}
