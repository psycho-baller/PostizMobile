import Foundation

/// Shared constants between main app and Share Extension
enum Constants {
    /// App Group identifier for sharing data between targets
    static let appGroupIdentifier = "group.studio.orbitlabs.postiz"

    /// Keychain service name for API key storage
    static let keychainService = "studio.orbitlabs.postiz.keychain"

    /// Keychain account name for API key
    static let keychainAPIKeyAccount = "postiz-api-key"

    /// Default Postiz API base URL (cloud hosted)
    static let defaultDomain = "https://app.postiz.com"

    /// UserDefaults key for custom domain
    private static let customDomainKey = "customDomain"

    /// Background session identifier
    static let backgroundSessionIdentifier = "studio.orbitlabs.postiz.background-upload"

    /// UserDefaults suite name (uses App Group)
    static var sharedDefaults: UserDefaults? {
        UserDefaults(suiteName: appGroupIdentifier)
    }

    // MARK: - Domain Configuration

    /// Gets the current API base URL (custom or default)
    static var apiBaseURL: String {
        let domain = customDomain ?? defaultDomain
        // Ensure no trailing slash and add API path
        let cleanDomain = domain.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        return "\(cleanDomain)/api/public/v1"
    }

    /// Gets the current domain (custom or default)
    static var currentDomain: String {
        customDomain ?? defaultDomain
    }

    /// Gets the custom domain if set
    static var customDomain: String? {
        get {
            sharedDefaults?.string(forKey: customDomainKey)
        }
        set {
            if let value = newValue, !value.isEmpty {
                // Normalize the URL
                var normalized = value.trimmingCharacters(in: .whitespacesAndNewlines)
                // Add https:// if no protocol specified
                if !normalized.hasPrefix("http://") && !normalized.hasPrefix("https://") {
                    normalized = "https://\(normalized)"
                }
                // Remove trailing slash
                normalized = normalized.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
                sharedDefaults?.set(normalized, forKey: customDomainKey)
            } else {
                sharedDefaults?.removeObject(forKey: customDomainKey)
            }
        }
    }

    /// Whether using a custom domain (self-hosted)
    static var isUsingCustomDomain: Bool {
        customDomain != nil
    }

    /// Clears the custom domain, reverting to default
    static func clearCustomDomain() {
        sharedDefaults?.removeObject(forKey: customDomainKey)
    }
}
