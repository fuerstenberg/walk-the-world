import CoreBluetooth
import Foundation
import WalkCore

/// Walking Pad über den Bluetooth-Standard FTMS. Sendet nur auf ausdrücklichen Aufruf Steuerbefehle,
/// insbesondere nie beim (Wieder-)Verbinden.
@MainActor final class BluetoothTreadmill: NSObject, Treadmill, @preconcurrency CBCentralManagerDelegate, @preconcurrency CBPeripheralDelegate {
    static let rememberedKey = "treadmillPeripheralID"
    private static let service = CBUUID(string: "1826")
    private static let treadmillData = CBUUID(string: "2ACD")
    private static let supportedSpeed = CBUUID(string: "2AD4")
    private static let controlPoint = CBUUID(string: "2AD9")

    let status: AsyncStream<TreadmillStatus>
    let samples: AsyncStream<TreadmillSample>
    private(set) var speedRange = SpeedRange.standard

    private let statusOut: AsyncStream<TreadmillStatus>.Continuation
    private let samplesOut: AsyncStream<TreadmillSample>.Continuation
    private var central: CBCentralManager?
    private var pad: CBPeripheral?
    private var control: FTMSControl?
    private var lastSample: TreadmillSample?

    override init() {
        (status, statusOut) = AsyncStream.makeStream()
        (samples, samplesOut) = AsyncStream.makeStream()
    }

    func connect() {
        guard central == nil else { return }
        central = CBCentralManager(delegate: self, queue: .main)
    }

    /// Vergisst das gemerkte Pad und sucht neu.
    func forget() {
        UserDefaults.standard.removeObject(forKey: Self.rememberedKey)
        if let pad { central?.cancelPeripheralConnection(pad) }
        reset()
        pad = nil
        if central?.state == .poweredOn { search() }
    }

    // MARK: Steuern

    func start() async throws { try await ready().send(FTMSCodec.startOrResume) }
    func stop() async throws { try await ready().stop() }
    func setSpeed(kmh: Double) async throws { try await ready().send(FTMSCodec.setTargetSpeed(kmh: speedRange.clamp(kmh))) }

    private func ready() throws -> FTMSControl {
        guard let control, pad?.state == .connected else { throw TreadmillError.notConnected }
        return control
    }

    // MARK: Verbinden

    private func reset() {
        control?.disconnect()
        control = nil
        lastSample = nil
        speedRange = .standard
    }

    private func search() {
        guard let central else { return }
        statusOut.yield(.searching)
        if let text = UserDefaults.standard.string(forKey: Self.rememberedKey), let id = UUID(uuidString: text),
           let known = central.retrievePeripherals(withIdentifiers: [id]).first {
            attach(known)       // wartet beliebig lange, bis das Pad eingeschaltet wird
        } else if let connected = central.retrieveConnectedPeripherals(withServices: [Self.service]).first {
            attach(connected)
        } else {
            central.scanForPeripherals(withServices: nil)
        }
    }

    private func attach(_ p: CBPeripheral) {
        central?.stopScan()
        pad = p
        p.delegate = self
        central?.connect(p)
    }

    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        switch central.state {
        case .poweredOn: search()
        case .unauthorized: reset(); statusOut.yield(.unauthorized)
        case .poweredOff, .unsupported: reset(); statusOut.yield(.bluetoothOff)
        default: reset(); statusOut.yield(.searching)
        }
    }

    func centralManager(_ central: CBCentralManager, didDiscover p: CBPeripheral, advertisementData: [String: Any], rssi: NSNumber) {
        guard pad == nil || pad?.state == .disconnected else { return }
        // Das Pad nennt seinen Dienst nicht unbedingt schon in der Ankündigung.
        let services = advertisementData[CBAdvertisementDataServiceUUIDsKey] as? [CBUUID] ?? []
        let name = advertisementData[CBAdvertisementDataLocalNameKey] as? String ?? p.name ?? ""
        guard services.contains(Self.service) || name.localizedCaseInsensitiveContains("sWalk") else { return }
        attach(p)
    }

    func centralManager(_ central: CBCentralManager, didConnect p: CBPeripheral) {
        guard p === pad else { return }
        statusOut.yield(.connecting)
        p.discoverServices([Self.service])
    }

    func centralManager(_ central: CBCentralManager, didFailToConnect p: CBPeripheral, error: Error?) {
        guard p === pad else { return }
        Task {
            try? await Task.sleep(for: .seconds(3))
            if p === pad, central.state == .poweredOn { central.connect(p) }
        }
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral p: CBPeripheral, error: Error?) {
        guard p === pad else { return }
        reset()
        statusOut.yield(.disconnected)
        central.connect(p)
    }

    func peripheral(_ p: CBPeripheral, didDiscoverServices error: Error?) {
        guard let s = p.services?.first(where: { $0.uuid == Self.service }) else {
            statusOut.yield(.unsupported(name: p.name ?? "Pad"))
            return
        }
        p.discoverCharacteristics([Self.treadmillData, Self.supportedSpeed, Self.controlPoint], for: s)
    }

    func peripheral(_ p: CBPeripheral, didDiscoverCharacteristicsFor s: CBService, error: Error?) {
        for c in s.characteristics ?? [] {
            switch c.uuid {
            case Self.treadmillData: p.setNotifyValue(true, for: c)
            case Self.supportedSpeed: p.readValue(for: c)
            case Self.controlPoint:
                p.setNotifyValue(true, for: c)
                control = FTMSControl { p.writeValue($0, for: c, type: .withResponse) }
            default: break
            }
        }
        UserDefaults.standard.set(p.identifier.uuidString, forKey: Self.rememberedKey)
        statusOut.yield(.connected(name: p.name ?? "Walking Pad"))
    }

    func peripheral(_ p: CBPeripheral, didUpdateValueFor c: CBCharacteristic, error: Error?) {
        guard error == nil, let data = c.value else { return }
        switch c.uuid {
        case Self.treadmillData:
            guard let s = FTMSCodec.parseTreadmillData(data, at: .now, merging: lastSample) else { return }
            lastSample = s
            samplesOut.yield(s)
        case Self.supportedSpeed:
            if let range = FTMSCodec.parseSpeedRange(data) { speedRange = range }
        case Self.controlPoint:
            control?.receive(data)
        default: break
        }
    }
}
