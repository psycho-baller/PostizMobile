import Foundation

// MARK: - Upload Response

/// Response from POST /api/public/v1/upload
struct UploadResponse: Codable {
    /// URL path to the uploaded file
    let path: String
    /// Unique identifier for the upload
    let id: String
    /// Original filename
    let name: String
}

// MARK: - Integration (Connected Platform)

/// A connected social media platform
struct Integration: Codable, Identifiable, Hashable {
    let id: String
    let name: String
    /// Platform identifier: "x", "linkedin", "instagram", "youtube", "tiktok", etc.
    let identifier: String
    /// Profile picture URL
    let picture: String?
    /// Whether the integration is disabled
    let disabled: Bool?
    /// Profile username/handle
    let profile: String?

    /// Computed property for backward compatibility
    var type: String { identifier }

    /// Display name for the platform type
    var platformDisplayName: String {
        switch identifier.lowercased() {
        case "x": return "X (Twitter)"
        case "linkedin": return "LinkedIn"
        case "instagram": return "Instagram"
        case "youtube": return "YouTube"
        case "tiktok": return "TikTok"
        case "facebook": return "Facebook"
        case "threads": return "Threads"
        case "pinterest": return "Pinterest"
        default: return identifier.capitalized
        }
    }

    /// SF Symbol name for the platform
    var iconName: String {
        switch identifier.lowercased() {
        case "x": return "x.circle.fill"
        case "linkedin": return "l.circle.fill"
        case "instagram": return "camera.circle.fill"
        case "youtube": return "play.rectangle.fill"
        case "tiktok": return "music.note.list"
        case "facebook": return "f.circle.fill"
        default: return "globe"
        }
    }
}

/// Response from GET /api/public/v1/integrations
struct IntegrationsResponse: Codable {
    let integrations: [Integration]
}

// MARK: - Post Creation

/// Payload for POST /api/public/v1/posts
/// Matches the official Postiz API structure
struct PostizPayload: Codable {
    /// "schedule" or "now"
    let type: String
    /// ISO 8601 date string (required if type is "schedule")
    let date: String?
    /// Whether to use short links
    let shortLink: Bool
    /// Tags for the post
    let tags: [String]
    /// Array of platform-specific post configurations
    let posts: [SocialPost]

    init(
        type: PostType = .now,
        date: Date? = nil,
        shortLink: Bool = false,
        tags: [String] = [],
        posts: [SocialPost]
    ) {
        self.type = type.rawValue
        if let date = date, type == .schedule {
            let formatter = ISO8601DateFormatter()
            formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            self.date = formatter.string(from: date)
        } else {
            self.date = nil
        }
        self.shortLink = shortLink
        self.tags = tags
        self.posts = posts
    }
}

enum PostType: String, Codable {
    case now = "now"
    case schedule = "schedule"
}

/// A single post configuration for a specific platform
/// Uses the official Postiz API structure with integration.id and value[]
struct SocialPost: Codable {
    /// Integration reference containing the ID
    let integration: IntegrationRef
    /// Content values (supports multiple for threads/carousels)
    let value: [PostValue]
    /// Platform-specific settings
    let settings: PlatformSettings

    /// Convenience initializer from draft data
    init(integrationId: String, content: String, media: [MediaRef], settings: PlatformSettings) {
        self.integration = IntegrationRef(id: integrationId)
        self.value = [PostValue(content: content, image: media)]
        self.settings = settings
    }
}

/// Reference to an integration (platform connection)
struct IntegrationRef: Codable {
    let id: String
}

/// Content value for a post
struct PostValue: Codable {
    /// Text content of the post
    let content: String
    /// Media attachments
    let image: [MediaRef]
}

/// Reference to uploaded media
struct MediaRef: Codable {
    /// Upload ID from the upload response
    let id: String
    /// URL path to the uploaded file
    let path: String

    /// Create from an upload response
    init(from response: UploadResponse) {
        self.id = response.id
        self.path = response.path
    }

    init(id: String, path: String) {
        self.id = id
        self.path = path
    }
}

// MARK: - Upload Task

/// Represents an upload task for tracking progress and history
struct UploadTask: Identifiable, Codable {
    let id: UUID
    let fileName: String
    let fileSize: Int64
    var status: UploadStatus
    var progress: Double
    var uploadedPath: String?
    var errorMessage: String?
    let createdAt: Date
    var completedAt: Date?

    init(fileName: String, fileSize: Int64) {
        self.id = UUID()
        self.fileName = fileName
        self.fileSize = fileSize
        self.status = .pending
        self.progress = 0
        self.createdAt = Date()
    }
}

enum UploadStatus: String, Codable {
    case pending
    case uploading
    case completed
    case failed
}
