import Foundation

/// Platform-specific settings for social media posts
/// Each platform has unique configuration requirements
enum PlatformSettings: Codable {
    case twitter(replySettings: TwitterReplySettings)
    case linkedin(carousel: Bool)
    case instagram(postType: InstagramPostType)
    case youtube(title: String, visibility: YouTubeVisibility)
    case tiktok(privacyLevel: TikTokPrivacy, allowComments: Bool)
    case facebook
    case threads
    case pinterest(boardId: String?)
    case generic

    // MARK: - Nested Types

    enum TwitterReplySettings: String, Codable {
        case everyone = "everyone"
        case following = "following"
        case mentionedUsers = "mentioned_users"
    }

    enum InstagramPostType: String, Codable {
        case feed = "feed"
        case reel = "reel"
        case story = "story"
    }

    enum YouTubeVisibility: String, Codable {
        case `public` = "public"
        case `private` = "private"
        case unlisted = "unlisted"
    }

    enum TikTokPrivacy: String, Codable {
        case publicToEveryone = "PUBLIC_TO_EVERYONE"
        case mutualFollowFriends = "MUTUAL_FOLLOW_FRIENDS"
        case followerOfCreator = "FOLLOWER_OF_CREATOR"
        case selfOnly = "SELF_ONLY"
    }

    // MARK: - Coding Keys

    enum CodingKeys: String, CodingKey {
        case type = "__type"
        // Twitter
        case whoCanReply = "who_can_reply_post"
        // LinkedIn
        case postAsImagesCarousel = "post_as_images_carousel"
        // Instagram
        case postType = "post_type"
        // YouTube
        case title
        case visibility
        // TikTok
        case privacyLevel = "privacy_level"
        case allowComments = "allow_comments"
        // Pinterest
        case boardId = "board_id"
    }

    // MARK: - Encoding

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)

        switch self {
        case .twitter(let replySettings):
            try container.encode("x", forKey: .type)
            try container.encode(replySettings.rawValue, forKey: .whoCanReply)

        case .linkedin(let carousel):
            try container.encode("linkedin", forKey: .type)
            try container.encode(carousel, forKey: .postAsImagesCarousel)

        case .instagram(let postType):
            try container.encode("instagram", forKey: .type)
            try container.encode(postType.rawValue, forKey: .postType)

        case .youtube(let title, let visibility):
            try container.encode("youtube", forKey: .type)
            try container.encode(title, forKey: .title)
            try container.encode(visibility.rawValue, forKey: .visibility)

        case .tiktok(let privacyLevel, let allowComments):
            try container.encode("tiktok", forKey: .type)
            try container.encode(privacyLevel.rawValue, forKey: .privacyLevel)
            try container.encode(allowComments, forKey: .allowComments)

        case .facebook:
            try container.encode("facebook", forKey: .type)

        case .threads:
            try container.encode("threads", forKey: .type)

        case .pinterest(let boardId):
            try container.encode("pinterest", forKey: .type)
            if let boardId = boardId {
                try container.encode(boardId, forKey: .boardId)
            }

        case .generic:
            // No type encoding for generic/unknown platforms
            break
        }
    }

    // MARK: - Decoding

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let type = try container.decodeIfPresent(String.self, forKey: .type) ?? ""

        switch type {
        case "x":
            let reply = try container.decodeIfPresent(String.self, forKey: .whoCanReply) ?? "everyone"
            self = .twitter(replySettings: TwitterReplySettings(rawValue: reply) ?? .everyone)

        case "linkedin":
            let carousel = try container.decodeIfPresent(Bool.self, forKey: .postAsImagesCarousel) ?? false
            self = .linkedin(carousel: carousel)

        case "instagram":
            let postType = try container.decodeIfPresent(String.self, forKey: .postType) ?? "feed"
            self = .instagram(postType: InstagramPostType(rawValue: postType) ?? .feed)

        case "youtube":
            let title = try container.decode(String.self, forKey: .title)
            let visibility = try container.decodeIfPresent(String.self, forKey: .visibility) ?? "public"
            self = .youtube(title: title, visibility: YouTubeVisibility(rawValue: visibility) ?? .public)

        case "tiktok":
            let privacy = try container.decodeIfPresent(String.self, forKey: .privacyLevel) ?? "PUBLIC_TO_EVERYONE"
            let comments = try container.decodeIfPresent(Bool.self, forKey: .allowComments) ?? true
            self = .tiktok(
                privacyLevel: TikTokPrivacy(rawValue: privacy) ?? .publicToEveryone,
                allowComments: comments
            )

        case "facebook":
            self = .facebook

        case "threads":
            self = .threads

        case "pinterest":
            let boardId = try container.decodeIfPresent(String.self, forKey: .boardId)
            self = .pinterest(boardId: boardId)

        default:
            self = .generic
        }
    }

    // MARK: - Factory Methods

    /// Creates default settings for a given platform type
    static func defaultSettings(for platformType: String) -> PlatformSettings {
        switch platformType.lowercased() {
        case "x": return .twitter(replySettings: .everyone)
        case "linkedin": return .linkedin(carousel: false)
        case "instagram": return .instagram(postType: .feed)
        case "youtube": return .youtube(title: "", visibility: .public)
        case "tiktok": return .tiktok(privacyLevel: .publicToEveryone, allowComments: true)
        case "facebook": return .facebook
        case "threads": return .threads
        case "pinterest": return .pinterest(boardId: nil)
        default: return .generic
        }
    }
}
