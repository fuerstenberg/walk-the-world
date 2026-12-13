import SwiftUI
import WalkCore

/// Zahlen in deutscher Schreibweise.
enum Format {
    private static let de = Locale(identifier: "de_DE")

    static func distance(_ m: Double) -> String {
        m < 1000 ? "\(Int(m)) m" : (m / 1000).formatted(.number.precision(.fractionLength(2)).locale(de)) + " km"
    }
    static func speed(_ kmh: Double) -> String {
        kmh.formatted(.number.precision(.fractionLength(1)).locale(de)) + " km/h"
    }
    static func duration(_ s: Double) -> String {
        let t = Int(s)
        return String(format: "%02d:%02d:%02d", t / 3600, t / 60 % 60, t % 60)
    }
    static func count(_ n: Int) -> String { n.formatted(.number.locale(de)) }
    static func energy(_ kcal: Double) -> String { count(Int(kcal)) + " kcal" }
    /// Das Land steht vorn, damit es auch bei wenig Platz lesbar bleibt.
    static func place(_ name: String?, country: String?) -> String? {
        let parts = [country, name == country ? nil : name].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
    static func date(_ d: Date) -> String {
        d.formatted(.dateTime.weekday(.abbreviated).day().month().year().hour().minute().locale(de))
    }
}

extension Color {
    init(hex: String) {
        let v = UInt32(hex.dropFirst(), radix: 16) ?? 0x888888
        self.init(red: Double(v >> 16 & 0xFF) / 255, green: Double(v >> 8 & 0xFF) / 255, blue: Double(v & 0xFF) / 255)
    }
}

extension TreadmillStatus {
    var label: String {
        switch self {
        case .bluetoothOff: "Bluetooth ist aus"
        case .unauthorized: "Zugriff auf Bluetooth fehlt"
        case .searching: "Suche Pad …"
        case .connecting: "Verbinde …"
        case .connected: "Verbunden"
        case .unsupported(let name): "\(name) wird nicht unterstützt"
        case .disconnected: "Verbindung verloren – verbinde neu …"
        }
    }
}

struct ProfileDot: View {
    let profile: Profile
    var size: CGFloat = 28
    var body: some View {
        Circle().fill(Color(hex: profile.colorHex)).frame(width: size, height: size)
            .overlay {
                Text(profile.name.prefix(1).uppercased())
                    .font(.system(size: size * 0.46, weight: .semibold)).foregroundStyle(.white)
            }
    }
}
