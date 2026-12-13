import Foundation
import Security

/// Der Google-Schlüssel liegt ausschließlich im Schlüsselbund.
enum KeychainStore {
    private static let query: [CFString: Any] = [
        kSecClass: kSecClassGenericPassword,
        kSecAttrService: "biz.fuerstenberg.WalkTheWorld",
        kSecAttrAccount: "google-maps-key",
    ]

    static func googleKey() -> String? {
        var item: CFTypeRef?
        let q = query.merging([kSecReturnData: true, kSecMatchLimit: kSecMatchLimitOne]) { $1 }
        guard SecItemCopyMatching(q as CFDictionary, &item) == errSecSuccess, let data = item as? Data,
              let key = String(data: data, encoding: .utf8), !key.isEmpty else { return nil }
        return key
    }

    /// `nil` oder leer löscht den Schlüssel. Liefert, ob es geklappt hat.
    @discardableResult static func setGoogleKey(_ key: String?) -> Bool {
        let key = key?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !key.isEmpty else {
            let removed = SecItemDelete(query as CFDictionary)
            return removed == errSecSuccess || removed == errSecItemNotFound
        }
        let value = [kSecValueData: Data(key.utf8)]
        let updated = SecItemUpdate(query as CFDictionary, value as CFDictionary)
        guard updated == errSecItemNotFound else { return updated == errSecSuccess }
        return SecItemAdd(query.merging(value) { $1 } as CFDictionary, nil) == errSecSuccess
    }
}
