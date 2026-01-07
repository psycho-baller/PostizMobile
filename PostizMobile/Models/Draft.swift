import Foundation

// MARK: - Draft Model

/// Represents a local draft for social media posts
/// Supports multiple media attachments and per-platform content customization
struct Draft: Identifiable, Codable {
    let id: UUID
    var title: String
    var defaultContent: String
    /// Platform-specific content overrides: [integrationId: customContent]
    var platformContent: [String: String]
    var mediaItems: [MediaItem]
    var selectedIntegrationIds: Set<String>
    var scheduledDate: Date?
    let createdAt: Date
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        title: String = "",
        defaultContent: String = "",
        platformContent: [String: String] = [:],
        mediaItems: [MediaItem] = [],
        selectedIntegrationIds: Set<String> = [],
        scheduledDate: Date? = nil
    ) {
        self.id = id
        self.title = title
        self.defaultContent = defaultContent
        self.platformContent = platformContent
        self.mediaItems = mediaItems
        self.selectedIntegrationIds = selectedIntegrationIds
        self.scheduledDate = scheduledDate
        self.createdAt = Date()
        self.updatedAt = Date()
    }

    /// Gets the content for a specific platform, falling back to default
    func content(for integrationId: String) -> String {
        platformContent[integrationId] ?? defaultContent
    }

    /// Sets custom content for a specific platform
    mutating func setContent(_ content: String, for integrationId: String) {
        platformContent[integrationId] = content
        updatedAt = Date()
    }

    /// Removes custom content for a platform, reverting to default
    mutating func useDefaultContent(for integrationId: String) {
        platformContent.removeValue(forKey: integrationId)
        updatedAt = Date()
    }

    /// Whether a platform has custom content
    func hasCustomContent(for integrationId: String) -> Bool {
        platformContent[integrationId] != nil
    }
}

// MARK: - Media Item

/// Represents a media attachment in a draft
struct MediaItem: Identifiable, Codable, Hashable {
    let id: UUID
    /// Local file path (relative to app container)
    var localPath: String
    /// Remote URL after upload to Postiz
    var uploadedPath: String?
    /// Remote ID after upload to Postiz
    var uploadedId: String?
    /// Cached thumbnail image data
    var thumbnailData: Data?
    var mediaType: MediaType

    init(
        id: UUID = UUID(),
        localPath: String,
        uploadedPath: String? = nil,
        uploadedId: String? = nil,
        thumbnailData: Data? = nil,
        mediaType: MediaType
    ) {
        self.id = id
        self.localPath = localPath
        self.uploadedPath = uploadedPath
        self.uploadedId = uploadedId
        self.thumbnailData = thumbnailData
        self.mediaType = mediaType
    }

    /// Whether this media has been uploaded
    var isUploaded: Bool {
        uploadedPath != nil && uploadedId != nil
    }
}

// MARK: - Media Type

enum MediaType: String, Codable {
    case image
    case video

    var iconName: String {
        switch self {
        case .image: return "photo.fill"
        case .video: return "video.fill"
        }
    }
}
