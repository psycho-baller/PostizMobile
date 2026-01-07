import SwiftUI
import PhotosUI
import AVFoundation

/// SwiftUI composer view for the Share Extension
/// Provides caption input, platform selection, and post button
struct ShareComposerView: View {
    let thumbnail: UIImage?
    let fileName: String?
    let onPost: (String, Set<String>) -> Void
    let onCancel: () -> Void

    @State private var caption: String = ""
    @State private var selectedIntegrations: Set<String> = []
    @State private var isPosting: Bool = false
    @State private var hasAPIKey: Bool = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if !hasAPIKey {
                    noAPIKeyView
                } else {
                    composerContent
                }
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Share to Postiz")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        onCancel()
                    }
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        post()
                    } label: {
                        if isPosting {
                            ProgressView()
                        } else {
                            Text("Post")
                                .fontWeight(.semibold)
                        }
                    }
                    .disabled(!hasAPIKey || isPosting)
                }
            }
        }
        .onAppear {
            checkAPIKey()
        }
    }

    // MARK: - Views

    private var noAPIKeyView: some View {
        VStack(spacing: 20) {
            Image(systemName: "key.slash")
                .font(.system(size: 50))
                .foregroundStyle(.orange)

            Text("API Key Required")
                .font(.title2)
                .fontWeight(.semibold)

            Text("Please open the Postiz app and add your API key in Settings first.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var composerContent: some View {
        Form {
            // Media Preview Section
            if let thumbnail = thumbnail {
                Section {
                    HStack {
                        Image(uiImage: thumbnail)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .frame(width: 80, height: 80)
                            .clipShape(RoundedRectangle(cornerRadius: 8))

                        VStack(alignment: .leading, spacing: 4) {
                            Text(fileName ?? "Media file")
                                .font(.subheadline)
                                .fontWeight(.medium)
                                .lineLimit(2)

                            Text("Ready to upload")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }

                        Spacer()
                    }
                    .padding(.vertical, 4)
                } header: {
                    Text("Media")
                }
            }

            // Caption Section
            Section {
                TextEditor(text: $caption)
                    .frame(minHeight: 100)
                    .overlay(alignment: .topLeading) {
                        if caption.isEmpty {
                            Text("Write a caption...")
                                .foregroundStyle(.secondary)
                                .padding(.top, 8)
                                .padding(.leading, 4)
                                .allowsHitTesting(false)
                        }
                    }
            } header: {
                Text("Caption")
            }

            // Platform Selection
            Section {
                IntegrationListView(selectedIntegrations: $selectedIntegrations)
            }

            // Info Section
            Section {
                HStack {
                    Image(systemName: "info.circle")
                        .foregroundStyle(.blue)
                    Text("Upload will continue in the background even if you close this screen.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    // MARK: - Actions

    private func checkAPIKey() {
        hasAPIKey = KeychainManager.shared.hasAPIKey
    }

    private func post() {
        isPosting = true

        // Provide haptic feedback
        let generator = UIImpactFeedbackGenerator(style: .medium)
        generator.impactOccurred()

        onPost(caption, selectedIntegrations)
    }
}

// MARK: - Thumbnail Generator

enum ThumbnailGenerator {
    /// Generates a thumbnail from a video file URL
    static func generateVideoThumbnail(from url: URL) async -> UIImage? {
        return await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let asset = AVURLAsset(url: url)
                let generator = AVAssetImageGenerator(asset: asset)
                generator.appliesPreferredTrackTransform = true
                generator.maximumSize = CGSize(width: 200, height: 200)

                let time = CMTime(seconds: 0.1, preferredTimescale: 600)

                do {
                    let cgImage = try generator.copyCGImage(at: time, actualTime: nil)
                    let thumbnail = UIImage(cgImage: cgImage)
                    continuation.resume(returning: thumbnail)
                } catch {
                    print("[Postiz] Failed to generate thumbnail: \(error)")
                    continuation.resume(returning: nil)
                }
            }
        }
    }

    /// Generates a thumbnail from an image file URL
    static func generateImageThumbnail(from url: URL) async -> UIImage? {
        return await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                guard let data = try? Data(contentsOf: url),
                      let image = UIImage(data: data) else {
                    continuation.resume(returning: nil)
                    return
                }

                // Create a smaller thumbnail
                let maxSize: CGFloat = 200
                let scale = min(maxSize / image.size.width, maxSize / image.size.height, 1.0)
                let newSize = CGSize(
                    width: image.size.width * scale,
                    height: image.size.height * scale
                )

                let renderer = UIGraphicsImageRenderer(size: newSize)
                let thumbnail = renderer.image { _ in
                    image.draw(in: CGRect(origin: .zero, size: newSize))
                }

                continuation.resume(returning: thumbnail)
            }
        }
    }
}

#Preview {
    ShareComposerView(
        thumbnail: nil,
        fileName: "test_video.mp4",
        onPost: { _, _ in },
        onCancel: { }
    )
}
