import UIKit
import SwiftUI
import UniformTypeIdentifiers

/// Share Extension entry point
/// Hosts the SwiftUI ShareComposerView and handles file extraction
class ShareViewController: UIViewController {

    private var hostingController: UIHostingController<ShareComposerView>?
    private var extractedFileURL: URL?
    private var thumbnail: UIImage?
    private var fileName: String?

    override func viewDidLoad() {
        super.viewDidLoad()

        // Show loading state initially
        view.backgroundColor = .systemBackground

        // Extract file and generate thumbnail
        Task {
            await extractAndPrepare()
        }
    }

    private func extractAndPrepare() async {
        do {
            // Extract file URL from share context
            let (fileURL, isVideo) = try await extractFileURLWithType()

            guard let fileURL = fileURL else {
                await MainActor.run {
                    showError("Could not access shared file")
                }
                return
            }

            self.extractedFileURL = fileURL
            self.fileName = fileURL.lastPathComponent

            // Generate thumbnail
            if isVideo {
                self.thumbnail = await ThumbnailGenerator.generateVideoThumbnail(from: fileURL)
            } else {
                self.thumbnail = await ThumbnailGenerator.generateImageThumbnail(from: fileURL)
            }

            // Show the composer view
            await MainActor.run {
                showComposer()
            }

        } catch {
            await MainActor.run {
                showError(error.localizedDescription)
            }
        }
    }

    private func showComposer() {
        let composerView = ShareComposerView(
            thumbnail: thumbnail,
            fileName: fileName,
            onPost: { [weak self] caption, selectedIntegrations in
                self?.handlePost(caption: caption, integrations: selectedIntegrations)
            },
            onCancel: { [weak self] in
                self?.cancel()
            }
        )

        let hostingController = UIHostingController(rootView: composerView)
        self.hostingController = hostingController

        addChild(hostingController)
        view.addSubview(hostingController.view)
        hostingController.view.translatesAutoresizingMaskIntoConstraints = false

        NSLayoutConstraint.activate([
            hostingController.view.topAnchor.constraint(equalTo: view.topAnchor),
            hostingController.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            hostingController.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            hostingController.view.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])

        hostingController.didMove(toParent: self)
    }

    // MARK: - Actions

    private func handlePost(caption: String, integrations: Set<String>) {
        Task {
            do {
                guard let fileURL = extractedFileURL else {
                    showError("No file to upload")
                    return
                }

                // Copy file to shared container for background upload
                let sharedURL = try PostizUploadManager.shared.copyToSharedContainer(fileURL: fileURL)

                // Start background upload
                PostizUploadManager.shared.uploadFile(at: sharedURL) { result in
                    switch result {
                    case .success(let response):
                        print("[Postiz] Upload successful: \(response.path)")
                        // In Phase 2, create post with caption and integrations here
                    case .failure(let error):
                        print("[Postiz] Upload failed: \(error.localizedDescription)")
                    }
                }

                // Close extension immediately - upload continues in background
                await MainActor.run {
                    self.extensionContext?.completeRequest(returningItems: nil)
                }

            } catch {
                await MainActor.run {
                    showError(error.localizedDescription)
                }
            }
        }
    }

    private func cancel() {
        extensionContext?.cancelRequest(withError: NSError(
            domain: "PostizShare",
            code: 0,
            userInfo: [NSLocalizedDescriptionKey: "User cancelled"]
        ))
    }

    private func showError(_ message: String) {
        let alert = UIAlertController(
            title: "Error",
            message: message,
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "OK", style: .default) { [weak self] _ in
            self?.cancel()
        })
        present(alert, animated: true)
    }

    // MARK: - File Extraction

    private func extractFileURLWithType() async throws -> (URL?, Bool) {
        guard let extensionItems = extensionContext?.inputItems as? [NSExtensionItem] else {
            return (nil, false)
        }

        for item in extensionItems {
            guard let attachments = item.attachments else { continue }

            for provider in attachments {
                // Try video types first
                if provider.hasItemConformingToTypeIdentifier(UTType.movie.identifier) {
                    let url = try await loadFile(from: provider, type: UTType.movie)
                    return (url, true)
                }

                if provider.hasItemConformingToTypeIdentifier(UTType.video.identifier) {
                    let url = try await loadFile(from: provider, type: UTType.video)
                    return (url, true)
                }

                // Then image types
                if provider.hasItemConformingToTypeIdentifier(UTType.image.identifier) {
                    let url = try await loadFile(from: provider, type: UTType.image)
                    return (url, false)
                }
            }
        }

        return (nil, false)
    }

    private func loadFile(from provider: NSItemProvider, type: UTType) async throws -> URL? {
        return try await withCheckedThrowingContinuation { continuation in
            provider.loadFileRepresentation(forTypeIdentifier: type.identifier) { url, error in
                if let error = error {
                    continuation.resume(throwing: error)
                    return
                }

                guard let url = url else {
                    continuation.resume(returning: nil)
                    return
                }

                // Copy to temp location since the provided URL is only valid during this callback
                let tempDir = FileManager.default.temporaryDirectory
                let destURL = tempDir.appendingPathComponent(url.lastPathComponent)

                try? FileManager.default.removeItem(at: destURL)

                do {
                    try FileManager.default.copyItem(at: url, to: destURL)
                    continuation.resume(returning: destURL)
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }
}
