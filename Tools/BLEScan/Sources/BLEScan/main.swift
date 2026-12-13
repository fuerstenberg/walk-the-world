import CoreBluetooth
import Foundation

// Aufruf über Tools/BLEScan/scan.sh (braucht ein App-Bündel wegen der Bluetooth-Freigabe).
//   ohne Argument: nur lauschen, keine Verbindung
//   --connect:     mit dem Pad verbinden, Dienste auflisten, 10 s Rohdaten mitschneiden (keine Steuerbefehle)

let connectMode = CommandLine.arguments.contains("--connect")
let logURL = CommandLine.arguments.dropFirst().first { $0.hasPrefix("/") }.map { URL(fileURLWithPath: $0) }
if let logURL { try? Data().write(to: logURL) }

func log(_ line: String) {
    print(line)
    guard let logURL, let handle = try? FileHandle(forWritingTo: logURL) else { return }
    handle.seekToEndOfFile()
    handle.write(Data((line + "\n").utf8))
    try? handle.close()
}

final class Scanner: NSObject, CBCentralManagerDelegate, CBPeripheralDelegate {
    static let ftms = CBUUID(string: "1826")
    static let kingSmith = CBUUID(string: "FE00")
    static func isPadName(_ n: String) -> Bool {
        n.range(of: "swalk|664|^ks-|walkingpad|^fs-|sportstech", options: [.regularExpression, .caseInsensitive]) != nil
    }

    var central: CBCentralManager!
    var seen: [UUID: CBPeripheral] = [:]
    var unnamed = 0

    func begin() { central = CBCentralManager(delegate: self, queue: .main) }

    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        log("Bluetooth-Zustand: \(central.state.rawValue) (5 = an, 4 = aus, 3 = keine Freigabe)")
        guard central.state == .poweredOn else {
            if central.state != .unknown && central.state != .resetting { finish() }
            return
        }
        for (label, service) in [("FTMS 1826", Self.ftms), ("KingSmith FE00", Self.kingSmith)] {
            for p in central.retrieveConnectedPeripherals(withServices: [service]) {
                log("Bereits mit diesem Mac verbunden, Dienst \(label): \(p.name ?? "ohne Name")")
                found(p)
            }
        }
        central.scanForPeripherals(withServices: nil)
        DispatchQueue.main.asyncAfter(deadline: .now() + 15) { [self] in
            central.stopScan()
            log("Suche beendet. Passende Geräte: \(seen.count), andere: \(unnamed)")
            guard connectMode, !seen.isEmpty else { return finish() }
            seen.values.forEach { central.connect($0) }
            DispatchQueue.main.asyncAfter(deadline: .now() + 20) { self.finish() }
        }
    }

    func finish() { log("FERTIG"); exit(0) }

    func found(_ p: CBPeripheral) {
        guard seen[p.identifier] == nil else { return }
        seen[p.identifier] = p
        p.delegate = self
    }

    func centralManager(_ central: CBCentralManager, didDiscover p: CBPeripheral,
                        advertisementData ad: [String: Any], rssi: NSNumber) {
        guard seen[p.identifier] == nil else { return }
        let name = (ad[CBAdvertisementDataLocalNameKey] as? String) ?? p.name ?? ""
        let services = (ad[CBAdvertisementDataServiceUUIDsKey] as? [CBUUID]) ?? []
        guard services.contains(Self.ftms) || services.contains(Self.kingSmith)
                || Self.isPadName(name) else { unnamed += 1; return }
        log("Gefunden: \(name), Signal \(rssi), Dienste \(services.map(\.uuidString))")
        found(p)
    }

    func centralManager(_ central: CBCentralManager, didConnect p: CBPeripheral) {
        log("Verbunden: \(p.name ?? "?")")
        p.discoverServices(nil)
    }
    func centralManager(_ central: CBCentralManager, didFailToConnect p: CBPeripheral, error: Error?) {
        log("Verbindung fehlgeschlagen: \(error?.localizedDescription ?? "?")")
    }
    func peripheral(_ p: CBPeripheral, didDiscoverServices error: Error?) {
        p.services?.forEach { log("Dienst \($0.uuid.uuidString)"); p.discoverCharacteristics(nil, for: $0) }
    }
    func peripheral(_ p: CBPeripheral, didDiscoverCharacteristicsFor s: CBService, error: Error?) {
        for c in s.characteristics ?? [] {
            let props: [(CBCharacteristicProperties, String)] = [
                (.read, "read"), (.write, "write"), (.writeWithoutResponse, "writeNR"),
                (.notify, "notify"), (.indicate, "indicate"),
            ]
            let text = props.filter { c.properties.contains($0.0) }.map(\.1).joined(separator: ",")
            log("  \(s.uuid.uuidString) / \(c.uuid.uuidString) [\(text)]")
            if c.properties.contains(.read) { p.readValue(for: c) }
            if c.properties.contains(.notify) { p.setNotifyValue(true, for: c) }
        }
    }
    func peripheral(_ p: CBPeripheral, didUpdateValueFor c: CBCharacteristic, error: Error?) {
        guard let v = c.value else { return }
        log("  Daten \(c.uuid.uuidString): " + v.map { String(format: "%02X", $0) }.joined(separator: " "))
    }
}

let scanner = Scanner()
scanner.begin()
RunLoop.main.run()
