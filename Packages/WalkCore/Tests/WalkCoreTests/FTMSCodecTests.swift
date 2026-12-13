import Foundation
import Testing
@testable import WalkCore

struct FTMSCodecTests {
    // Flags 0x0484 = Distanz + Energie + Laufzeit
    let packet = Data([0x84, 0x04, 0x5E, 0x01, 0xF8, 0x07, 0x00, 0x70, 0x00, 0x00, 0x00, 0x00, 0x7D, 0x08])

    @Test func parsesTreadmillData() throws {
        let s = try #require(FTMSCodec.parseTreadmillData(packet, at: .now))
        #expect(s.speedKmh == 3.5)
        #expect(s.totalDistanceM == 2040)
        #expect(s.kcal == 112)
        #expect(s.elapsedS == 2173)
    }

    @Test func parsesSliceWithNonZeroStartIndex() throws {
        let slice = (Data([0xAA, 0xBB]) + packet).dropFirst(2)
        #expect(FTMSCodec.parseTreadmillData(slice, at: .now)?.totalDistanceM == 2040)
    }

    @Test func everyTruncationIsRejected() {
        for n in 0..<packet.count {
            #expect(FTMSCodec.parseTreadmillData(packet.prefix(n), at: .now) == nil, "Länge \(n)")
        }
    }

    @Test func skipsOptionalFieldsBeforeDistanceAndEnergy() throws {
        // Bits 1 (Ø-Tempo), 2 (Distanz), 3 (Steigung), 4 (Höhe), 7 (Energie)
        let d = Data([0x9E, 0x00, 0x2C, 0x01, 0xFF, 0x00, 0x0A, 0x00, 0x00,
                      1, 1, 1, 1, 2, 2, 2, 2, 0x05, 0x00, 0, 0, 0])
        let s = try #require(FTMSCodec.parseTreadmillData(d, at: .now))
        #expect(s.speedKmh == 3.0)
        #expect(s.totalDistanceM == 10)
        #expect(s.kcal == 5)
    }

    @Test func unavailableEnergyIsNil() throws {
        let d = Data([0x80, 0x00, 0x2C, 0x01, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF])
        #expect(try #require(FTMSCodec.parseTreadmillData(d, at: .now)).kcal == nil)
    }

    @Test func splitPacketInheritsMissingFields() throws {
        let first = Data([0x00, 0x00, 0x5E, 0x01])                 // nur Tempo
        let second = Data([0x05, 0x00, 0x64, 0x00, 0x00])          // Bit 0: kein Tempo, dafür Distanz
        #expect(FTMSCodec.parseTreadmillData(second, at: .now) == nil)
        let a = try #require(FTMSCodec.parseTreadmillData(first, at: .now))
        let b = try #require(FTMSCodec.parseTreadmillData(second, at: .now, merging: a))
        #expect(b.speedKmh == 3.5)
        #expect(b.totalDistanceM == 100)
        #expect(FTMSCodec.parseTreadmillData(first, at: .now, merging: b)?.totalDistanceM == 100)
    }

    @Test func encodesCommands() {
        #expect(FTMSCodec.setTargetSpeed(kmh: 3.5) == Data([0x02, 0x5E, 0x01]))
        #expect(FTMSCodec.requestControl == Data([0x00]))
        #expect(FTMSCodec.startOrResume == Data([0x07]))
        #expect(FTMSCodec.stop == Data([0x08, 0x01]))
    }

    @Test func parsesSpeedRange() {
        #expect(FTMSCodec.parseSpeedRange(Data([0x32, 0x00, 0x58, 0x02, 0x0A, 0x00]))
                == SpeedRange(minKmh: 0.5, maxKmh: 6.0, stepKmh: 0.1))
        #expect(FTMSCodec.parseSpeedRange(Data([0x32, 0x00])) == nil)
        #expect(FTMSCodec.parseSpeedRange(Data([0x58, 0x02, 0x32, 0x00, 0x0A, 0x00])) == nil)
    }

    @Test func readsControlResponse() {
        #expect(FTMSCodec.parseResponse(Data([0x80, 0x02, 0x01])) == .init(opcode: 0x02, success: true))
        #expect(FTMSCodec.parseResponse(Data([0x80, 0x07, 0x05])) == .init(opcode: 0x07, success: false))
        #expect(FTMSCodec.parseResponse(Data([0x80])) == nil)
    }

    /// Echtes Paket des sWalk Fold im Stand, siehe ble-scan-result.md.
    @Test func parsesRealPadPacket() throws {
        let d = Data([0x84, 0x05] + [UInt8](repeating: 0, count: 13))
        let s = try #require(FTMSCodec.parseTreadmillData(d, at: .now))
        #expect(s.speedKmh == 0 && s.totalDistanceM == 0 && s.kcal == 0 && s.elapsedS == 0 && s.steps == nil)
        #expect(FTMSCodec.parseSpeedRange(Data([0x64, 0, 0x58, 2, 0x0A, 0])) == SpeedRange(minKmh: 1, maxKmh: 6, stepKmh: 0.1))
    }
}
