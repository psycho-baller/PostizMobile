import Foundation
import Security

/// Manages secure storage of API keys in iOS Keychain
/// Uses App Group for sharing between main app and Share Extension
final class KeychainManager {
    static let shared = KeychainManager()

    private init() {}

    // MARK: - API Key Management

    /// Saves the API key securely to the Keychain
    /// - Parameter apiKey: The Postiz API key to store
    /// - Returns: True if save was successful
    @discardableResult
    func save(apiKey: String) -> Bool {
        // Delete existing key first
        delete()

        guard let data = apiKey.data(using: .utf8) else {
            return false
        }

        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: Constants.keychainService,
            kSecAttrAccount as String: Constants.keychainAPIKeyAccount,
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock,
            // Enable sharing via App Group
            kSecAttrAccessGroup as String: Constants.appGroupIdentifier
        ]

        let status = SecItemAdd(query as CFDictionary, nil)
        return status == errSecSuccess
    }

    /// Retrieves the API key from the Keychain
    /// - Returns: The stored API key, or nil if not found
    func getAPIKey() -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: Constants.keychainService,
            kSecAttrAccount as String: Constants.keychainAPIKeyAccount,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
            kSecAttrAccessGroup as String: Constants.appGroupIdentifier
        ]

        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)

        guard status == errSecSuccess,
              let data = result as? Data,
              let apiKey = String(data: data, encoding: .utf8) else {
            return nil
        }

        return apiKey
    }

    /// Deletes the API key from the Keychain
    /// - Returns: True if deletion was successful or key didn't exist
    @discardableResult
    func delete() -> Bool {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: Constants.keychainService,
            kSecAttrAccount as String: Constants.keychainAPIKeyAccount,
            kSecAttrAccessGroup as String: Constants.appGroupIdentifier
        ]

        let status = SecItemDelete(query as CFDictionary)
        return status == errSecSuccess || status == errSecItemNotFound
    }

    /// Checks if an API key is stored
    var hasAPIKey: Bool {
        getAPIKey() != nil
    }
}
