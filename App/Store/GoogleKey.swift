import Foundation
import Security

/// Der Google-Schlüssel liegt im Klartext in den Einstellungen der App. Im Schlüsselbund würde macOS nach jedem
/// Neubau nach dem Passwort fragen, weil die App nur lokal signiert ist.
enum GoogleKey {
    private static let name = "googleMapsKey"

    /// Fragt beim allerersten Mal den früheren Ablageort im Schlüsselbund, danach nie wieder.
    static func load(from defaults: UserDefaults = .standard, old: () -> String? = keychainKey) -> String? {
        if defaults.string(forKey: name) == nil { save(old() ?? "", in: defaults) }
        return defaults.string(forKey: name).flatMap { $0.isEmpty ? nil : $0 }
    }

    /// Leer heißt: kein Schlüssel.
    static func save(_ key: String, in defaults: UserDefaults = .standard) {
        defaults.set(key.trimmingCharacters(in: .whitespacesAndNewlines) as Any, forKey: name)
    }

    private static func keychainKey() -> String? {
        let query: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: "biz.fuerstenberg.WalkTheWorld",
            kSecAttrAccount: "google-maps-key",
            kSecReturnData: true,
        ]
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess, let data = item as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }
}
