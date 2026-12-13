import Foundation
import Testing
@testable import WalkCore

/// Pad, das Befehle aufzeichnet und je nach Einstellung antwortet.
@MainActor private final class FakePad {
    var written: [Data] = []
    var silentFor: Set<UInt8> = [], refuses: Set<UInt8> = []
    private(set) var control: FTMSControl!

    init(timeout: Duration = .milliseconds(60)) {
        control = FTMSControl(timeout: timeout) { [unowned self] data in
            written.append(data)
            let op = data[0]
            guard !silentFor.contains(op) else { return }
            let code: UInt8 = refuses.contains(op) ? 0x05 : 0x01
            Task { self.control.receive(Data([0x80, op, code])) }
        }
    }
}

@MainActor struct FTMSControlTests {
    @Test func requestsControlOnlyOnce() async throws {
        let pad = FakePad()
        try await pad.control.send(FTMSCodec.setTargetSpeed(kmh: 3))
        try await pad.control.send(FTMSCodec.setTargetSpeed(kmh: 4))
        #expect(pad.written.map { $0[0] } == [0x00, 0x02, 0x02])
    }

    @Test func stopOvertakesUnansweredAndQueuedCommands() async throws {
        let pad = FakePad(timeout: .seconds(30))
        pad.silentFor = [0x02]
        let a = Task { try await pad.control.send(FTMSCodec.setTargetSpeed(kmh: 4)) }
        let b = Task { try await pad.control.send(FTMSCodec.startOrResume) }
        while pad.written.count < 2 { await Task.yield() }
        try await pad.control.stop()
        #expect(pad.written.last == FTMSCodec.stop)
        await #expect(throws: CancellationError.self) { try await a.value }
        await #expect(throws: CancellationError.self) { try await b.value }
        #expect(!pad.written.contains(FTMSCodec.startOrResume))
    }

    @Test func stopIsWrittenEvenWithoutControl() async throws {
        let pad = FakePad()
        pad.silentFor = [0x00]
        try await pad.control.stop()
        #expect(pad.written.contains(FTMSCodec.stop))
        let refusing = FakePad()
        refusing.refuses = [0x00]
        try await refusing.control.stop()
        #expect(refusing.written.contains(FTMSCodec.stop))
    }

    @Test func unansweredStopIsRepeatedThenReported() async {
        let pad = FakePad()
        pad.silentFor = [0x00, 0x08]
        await #expect(throws: TreadmillError.noAnswer) { try await pad.control.stop() }
        #expect(pad.written.filter { $0 == FTMSCodec.stop }.count == 2)
    }

    @Test func refusalAndDisconnectAreReported() async {
        let pad = FakePad()
        pad.refuses = [0x07]
        await #expect(throws: TreadmillError.refused) { try await pad.control.send(FTMSCodec.startOrResume) }
        pad.silentFor = [0x02]
        let t = Task { try await pad.control.send(FTMSCodec.setTargetSpeed(kmh: 3)) }
        while pad.written.last?[0] != 0x02 { await Task.yield() }
        pad.control.disconnect()
        await #expect(throws: TreadmillError.notConnected) { try await t.value }
    }
}
