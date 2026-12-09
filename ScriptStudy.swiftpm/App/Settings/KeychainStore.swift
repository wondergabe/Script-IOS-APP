import Foundation
import Security

/// One secret string in the iOS Keychain. Saved as "this device only, when unlocked":
/// it is not synced to iCloud and not included in backups that restore to another device.
struct KeychainStore: Sendable {
    let service: String
    let account: String

    static let anthropicKey = KeychainStore(service: "com.wondergabe.scriptstudy", account: "anthropic-api-key")

    enum Failure: Error, Equatable {
        case status(OSStatus)
        case unreadable
    }

    private var query: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: service,
         kSecAttrAccount as String: account]
    }

    func read() throws -> String? {
        var q = query
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        let status = SecItemCopyMatching(q as CFDictionary, &item)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess else { throw Failure.status(status) }
        guard let data = item as? Data, let value = String(data: data, encoding: .utf8) else { throw Failure.unreadable }
        return value
    }

    func save(_ value: String) throws {
        try delete()
        var q = query
        q[kSecValueData as String] = Data(value.utf8)
        q[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        let status = SecItemAdd(q as CFDictionary, nil)
        guard status == errSecSuccess else { throw Failure.status(status) }
    }

    func delete() throws {
        let status = SecItemDelete(query as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else { throw Failure.status(status) }
    }
}
