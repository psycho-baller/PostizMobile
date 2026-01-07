import Foundation

/// API client for Postiz public API
actor PostizAPIClient {
    static let shared = PostizAPIClient()

    private let session: URLSession

    private init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 30
        self.session = URLSession(configuration: config)
    }

    // MARK: - Integrations

    /// Fetches all connected social media integrations
    func fetchIntegrations() async throws -> [Integration] {
        guard let apiKey = KeychainManager.shared.getAPIKey() else {
            print("[Postiz] ERROR: No API key found")
            throw PostizError.noAPIKey
        }

        let urlString = "\(Constants.apiBaseURL)/integrations"
        print("[Postiz] Fetching integrations from: \(urlString)")
        print("[Postiz] Authorization header: \(apiKey.prefix(8))...")

        var request = URLRequest(url: URL(string: urlString)!)
        request.httpMethod = "GET"
        request.setValue(apiKey, forHTTPHeaderField: "Authorization")

        let (data, response) = try await session.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            print("[Postiz] ERROR: Invalid response type")
            throw PostizError.invalidResponse
        }

        print("[Postiz] HTTP Status: \(httpResponse.statusCode)")
        let responseBody = String(data: data, encoding: .utf8) ?? "<binary>"
        print("[Postiz] Response: \(responseBody.prefix(500))")

        if httpResponse.statusCode == 401 {
            throw PostizError.invalidAPIKey()
        }

        guard httpResponse.statusCode == 200 else {
            throw PostizError.apiError(statusCode: httpResponse.statusCode)
        }

        // Try to decode as array first, then as wrapped response
        if let integrations = try? JSONDecoder().decode([Integration].self, from: data) {
            print("[Postiz] Decoded \(integrations.count) integrations (array format)")
            return integrations
        }

        let integrationsResponse = try JSONDecoder().decode(IntegrationsResponse.self, from: data)
        print("[Postiz] Decoded \(integrationsResponse.integrations.count) integrations (wrapped format)")
        return integrationsResponse.integrations
    }

    // MARK: - Create Post

    /// Creates a new post on selected platforms
    func createPost(payload: PostizPayload) async throws {
        guard let apiKey = KeychainManager.shared.getAPIKey() else {
            throw PostizError.noAPIKey
        }

        var request = URLRequest(url: URL(string: "\(Constants.apiBaseURL)/posts")!)
        request.httpMethod = "POST"
        request.setValue(apiKey, forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let encoder = JSONEncoder()
        request.httpBody = try encoder.encode(payload)

        let (_, response) = try await session.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw PostizError.invalidResponse
        }

        if httpResponse.statusCode == 401 {
            throw PostizError.invalidAPIKey()
        }

        guard (200...299).contains(httpResponse.statusCode) else {
            throw PostizError.apiError(statusCode: httpResponse.statusCode)
        }
    }

    // MARK: - Test Connection

    /// Tests if the API key is valid by fetching integrations
    func testConnection() async throws -> Bool {
        _ = try await fetchIntegrations()
        return true
    }
}

// MARK: - Additional Errors

extension PostizError {
    static func invalidAPIKey() -> PostizError {
        .uploadFailed("Invalid API key")
    }

    static func apiError(statusCode: Int) -> PostizError {
        .uploadFailed("API error: HTTP \(statusCode)")
    }
}
