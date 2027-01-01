import Foundation
import Security

/// One secret in the iPhone's Keychain.
struct KeychainItem: Sendable {
    let account: String

    func read() -> Data? {
        var result: CFTypeRef?
        let search = query.merging([kSecReturnData as String: true]) { $1 }
        guard SecItemCopyMatching(search as CFDictionary, &result) == errSecSuccess else { return nil }
        return result as? Data
    }

    /// `nil` removes it.
    func write(_ data: Data?) {
        SecItemDelete(query as CFDictionary)
        guard let data else { return }
        // iOS can start an app before the iPhone is unlocked, so the item must be readable then too.
        let item = query.merging([
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock,
        ]) { $1 }
        SecItemAdd(item as CFDictionary, nil)
    }

    private var query: [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: Bundle.main.bundleIdentifier ?? "com.brickval.app",
            kSecAttrAccount as String: account,
        ]
    }
}
