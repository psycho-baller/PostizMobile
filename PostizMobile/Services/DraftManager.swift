import Foundation
import SwiftUI

/// Manages draft persistence and lifecycle
/// Stores drafts in the shared App Group container for access from main app and extension
@MainActor
final class DraftManager: ObservableObject {
    static let shared = DraftManager()

    // MARK: - Published Properties

    @Published private(set) var drafts: [Draft] = []

    // MARK: - Private Properties

    private let draftsKey = "savedDrafts"
    private let mediaDirectory = "DraftMedia"

    // MARK: - Initialization

    private init() {
        loadDrafts()
    }

    // MARK: - CRUD Operations

    /// Creates a new empty draft and returns it
    func createDraft() -> Draft {
        let draft = Draft()
        drafts.insert(draft, at: 0)
        saveDrafts()
        return draft
    }

    /// Updates an existing draft
    func updateDraft(_ draft: Draft) {
        var updatedDraft = draft
        updatedDraft.updatedAt = Date()

        if let index = drafts.firstIndex(where: { $0.id == draft.id }) {
            drafts[index] = updatedDraft
            saveDrafts()
        }
    }

    /// Deletes a draft and its associated media files
    func deleteDraft(_ draft: Draft) {
        // Delete associated media files
        for mediaItem in draft.mediaItems {
            deleteMediaFile(at: mediaItem.localPath)
        }

        drafts.removeAll { $0.id == draft.id }
        saveDrafts()
    }

    /// Gets a draft by ID
    func draft(withId id: UUID) -> Draft? {
        drafts.first { $0.id == id }
    }

    // MARK: - Media Management

    /// Saves media data to the app container and returns the local path
    func saveMedia(data: Data, fileName: String, type: MediaType) throws -> String {
        let mediaDir = try getMediaDirectory()
        let uniqueFileName = "\(UUID().uuidString)_\(fileName)"
        let fileURL = mediaDir.appendingPathComponent(uniqueFileName)

        try data.write(to: fileURL)
        return fileURL.lastPathComponent
    }

    /// Gets the full URL for a media item's local path
    func mediaURL(for localPath: String) -> URL? {
        guard let mediaDir = try? getMediaDirectory() else { return nil }
        return mediaDir.appendingPathComponent(localPath)
    }

    /// Deletes a media file
    private func deleteMediaFile(at localPath: String) {
        guard let url = mediaURL(for: localPath) else { return }
        try? FileManager.default.removeItem(at: url)
    }

    private func getMediaDirectory() throws -> URL {
        guard let containerURL = FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: Constants.appGroupIdentifier
        ) else {
            throw PostizError.appGroupNotConfigured
        }

        let mediaDir = containerURL.appendingPathComponent(mediaDirectory, isDirectory: true)
        try FileManager.default.createDirectory(at: mediaDir, withIntermediateDirectories: true)
        return mediaDir
    }

    // MARK: - Persistence

    private func loadDrafts() {
        guard let data = Constants.sharedDefaults?.data(forKey: draftsKey),
              let loadedDrafts = try? JSONDecoder().decode([Draft].self, from: data) else {
            drafts = []
            return
        }
        drafts = loadedDrafts.sorted { $0.updatedAt > $1.updatedAt }
    }

    private func saveDrafts() {
        guard let data = try? JSONEncoder().encode(drafts) else { return }
        Constants.sharedDefaults?.set(data, forKey: draftsKey)
    }

    // MARK: - Publishing

    /// Publishes a draft to the selected platforms
    func publishDraft(
        _ draft: Draft,
        integrations: [Integration],
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        Task {
            do {
                // First, upload any media that hasn't been uploaded yet
                var updatedDraft = draft
                var mediaRefs: [MediaRef] = []

                for (index, mediaItem) in draft.mediaItems.enumerated() {
                    if mediaItem.isUploaded, let id = mediaItem.uploadedId, let path = mediaItem.uploadedPath {
                        mediaRefs.append(MediaRef(id: id, path: path))
                    } else {
                        // Upload the media
                        guard let fileURL = mediaURL(for: mediaItem.localPath) else {
                            throw PostizError.uploadFailed("Could not find media file")
                        }

                        let response = try await uploadMediaFile(at: fileURL)
                        updatedDraft.mediaItems[index].uploadedId = response.id
                        updatedDraft.mediaItems[index].uploadedPath = response.path
                        mediaRefs.append(MediaRef(from: response))
                    }
                }

                // Create posts for each selected integration
                var socialPosts: [SocialPost] = []

                for integrationId in draft.selectedIntegrationIds {
                    guard let integration = integrations.first(where: { $0.id == integrationId }) else {
                        continue
                    }

                    let content = draft.content(for: integrationId)
                    let settings = PlatformSettings.defaultSettings(for: integration.identifier)
                    let post = SocialPost(
                        integrationId: integrationId,
                        content: content,
                        media: mediaRefs,
                        settings: settings
                    )
                    socialPosts.append(post)
                }

                // Build the payload
                let payload = PostizPayload(
                    type: draft.scheduledDate != nil ? .schedule : .now,
                    date: draft.scheduledDate,
                    posts: socialPosts
                )

                // Send to API
                try await PostizAPIClient.shared.createPost(payload: payload)

                // Update the draft with uploaded media info
                updateDraft(updatedDraft)

                // Optionally delete the draft after successful publish
                // deleteDraft(updatedDraft)

                await MainActor.run {
                    completion(.success(()))
                }
            } catch {
                await MainActor.run {
                    completion(.failure(error))
                }
            }
        }
    }

    /// Uploads a media file and returns the response
    private func uploadMediaFile(at url: URL) async throws -> UploadResponse {
        return try await withCheckedThrowingContinuation { continuation in
            PostizUploadManager.shared.uploadFile(at: url) { result in
                continuation.resume(with: result)
            }
        }
    }
}
