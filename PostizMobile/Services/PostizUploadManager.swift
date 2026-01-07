import Foundation
import UserNotifications

/// Manages file uploads to Postiz
/// Uses foreground session with proper multipart handling
final class PostizUploadManager: NSObject, ObservableObject {
    static let shared = PostizUploadManager()

    // MARK: - Published Properties

    @Published private(set) var currentUploads: [UUID: UploadTask] = [:]
    @Published private(set) var uploadHistory: [UploadTask] = []

    // MARK: - Private Properties

    private var uploadCompletionHandlers: [Int: (Result<UploadResponse, Error>) -> Void] = [:]
    private var taskToUploadId: [Int: UUID] = [:]
    private var receivedData: [Int: Data] = [:]

    // MARK: - Session

    private lazy var session: URLSession = {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 300 // 5 minutes for large files
        config.timeoutIntervalForResource = 3600 // 1 hour
        config.allowsCellularAccess = true
        return URLSession(configuration: config, delegate: self, delegateQueue: .main)
    }()

    // MARK: - Initialization

    private override init() {
        super.init()
        loadUploadHistory()
    }

    // MARK: - Upload Methods

    /// Uploads a file to Postiz
    /// - Parameters:
    ///   - fileURL: Local URL to the file
    ///   - completion: Called when upload completes (on main queue)
    /// - Returns: Upload task ID for tracking
    @discardableResult
    func uploadFile(
        at fileURL: URL,
        completion: ((Result<UploadResponse, Error>) -> Void)? = nil
    ) -> UUID {
        guard let apiKey = KeychainManager.shared.getAPIKey() else {
            let error = PostizError.noAPIKey
            completion?(.failure(error))
            return UUID()
        }

        // Get file size
        let fileSize = (try? FileManager.default.attributesOfItem(atPath: fileURL.path)[.size] as? Int64) ?? 0

        // Create upload task record
        var uploadTask = UploadTask(fileName: fileURL.lastPathComponent, fileSize: fileSize)
        uploadTask.status = .uploading

        let uploadId = uploadTask.id
        currentUploads[uploadId] = uploadTask

        // Build multipart request
        let builder = MultipartFormBuilder()
        builder.addFile(name: "file", fileURL: fileURL)

        do {
            let bodyFileURL = try builder.writeBodyToFile()

            // Get file size of the body for Content-Length
            let bodyAttributes = try FileManager.default.attributesOfItem(atPath: bodyFileURL.path)
            let bodySize = bodyAttributes[.size] as? Int64 ?? 0

            var request = URLRequest(url: URL(string: "\(Constants.apiBaseURL)/upload")!)
            request.httpMethod = "POST"
            request.setValue(apiKey, forHTTPHeaderField: "Authorization")
            request.setValue(builder.contentType, forHTTPHeaderField: "Content-Type")
            request.setValue(String(bodySize), forHTTPHeaderField: "Content-Length")

            print("[Postiz] Starting upload to: \(Constants.apiBaseURL)/upload")
            print("[Postiz] Content-Type: \(builder.contentType)")
            print("[Postiz] File: \(fileURL.lastPathComponent), Size: \(fileSize)")

            let task = session.uploadTask(with: request, fromFile: bodyFileURL)

            // Store completion handler
            if let completion = completion {
                uploadCompletionHandlers[task.taskIdentifier] = completion
            }
            taskToUploadId[task.taskIdentifier] = uploadId
            receivedData[task.taskIdentifier] = Data()

            task.resume()

        } catch {
            print("[Postiz] Failed to build upload request: \(error)")
            var failedTask = uploadTask
            failedTask.status = .failed
            failedTask.errorMessage = error.localizedDescription
            currentUploads[uploadId] = failedTask
            completion?(.failure(error))
        }

        return uploadId
    }

    /// Copies a file to the shared App Group container for extension access
    func copyToSharedContainer(fileURL: URL) throws -> URL {
        guard let containerURL = FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: Constants.appGroupIdentifier
        ) else {
            throw PostizError.appGroupNotConfigured
        }

        let uploadsDir = containerURL.appendingPathComponent("PendingUploads", isDirectory: true)
        try FileManager.default.createDirectory(at: uploadsDir, withIntermediateDirectories: true)

        let destURL = uploadsDir.appendingPathComponent(fileURL.lastPathComponent)

        // Remove existing file if present
        try? FileManager.default.removeItem(at: destURL)

        try FileManager.default.copyItem(at: fileURL, to: destURL)
        return destURL
    }

    // MARK: - History Management

    private func loadUploadHistory() {
        guard let data = Constants.sharedDefaults?.data(forKey: "uploadHistory"),
              let history = try? JSONDecoder().decode([UploadTask].self, from: data) else {
            return
        }
        uploadHistory = history
    }

    private func saveUploadHistory() {
        guard let data = try? JSONEncoder().encode(uploadHistory) else { return }
        Constants.sharedDefaults?.set(data, forKey: "uploadHistory")
    }

    private func moveToHistory(_ task: UploadTask) {
        currentUploads.removeValue(forKey: task.id)
        uploadHistory.insert(task, at: 0)

        // Keep only last 50 uploads
        if uploadHistory.count > 50 {
            uploadHistory = Array(uploadHistory.prefix(50))
        }

        saveUploadHistory()
    }
}

// MARK: - URLSessionDelegate

extension PostizUploadManager: URLSessionDelegate {
}

// MARK: - URLSessionTaskDelegate

extension PostizUploadManager: URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        guard let taskId = taskToUploadId[task.taskIdentifier],
              var uploadTask = currentUploads[taskId] else {
            print("[Postiz] Task completed but no matching upload found")
            return
        }

        let completion = uploadCompletionHandlers.removeValue(forKey: task.taskIdentifier)
        taskToUploadId.removeValue(forKey: task.taskIdentifier)
        let data = receivedData.removeValue(forKey: task.taskIdentifier) ?? Data()

        // Check for network error
        if let error = error {
            print("[Postiz] Upload failed with error: \(error)")
            uploadTask.status = .failed
            uploadTask.errorMessage = error.localizedDescription
            uploadTask.completedAt = Date()
            moveToHistory(uploadTask)
            completion?(.failure(error))
            sendNotification(title: "Upload Failed", body: error.localizedDescription)
            return
        }

        // Check HTTP status
        if let httpResponse = task.response as? HTTPURLResponse {
            print("[Postiz] HTTP Status: \(httpResponse.statusCode)")

            guard (200...299).contains(httpResponse.statusCode) else {
                let responseBody = String(data: data, encoding: .utf8) ?? "Unknown error"
                print("[Postiz] HTTP Error: \(responseBody)")

                uploadTask.status = .failed
                uploadTask.errorMessage = "HTTP \(httpResponse.statusCode): \(String(responseBody.prefix(100)))"
                uploadTask.completedAt = Date()
                moveToHistory(uploadTask)
                completion?(.failure(PostizError.uploadFailed(responseBody)))
                sendNotification(title: "Upload Failed", body: "HTTP \(httpResponse.statusCode)")
                return
            }
        }

        // Parse response
        let responseBody = String(data: data, encoding: .utf8) ?? "<empty>"
        print("[Postiz] Response body: \(responseBody)")

        do {
            let response = try JSONDecoder().decode(UploadResponse.self, from: data)

            uploadTask.status = .completed
            uploadTask.uploadedPath = response.path
            uploadTask.completedAt = Date()
            uploadTask.progress = 1.0

            moveToHistory(uploadTask)
            completion?(.success(response))
            sendNotification(title: "Upload Complete", body: "\(uploadTask.fileName) uploaded successfully")

        } catch {
            print("[Postiz] JSON parse error: \(error)")

            uploadTask.status = .failed
            uploadTask.errorMessage = "Parse error: \(String(responseBody.prefix(100)))"
            uploadTask.completedAt = Date()

            moveToHistory(uploadTask)
            completion?(.failure(error))
            sendNotification(title: "Upload Failed", body: "Invalid response format")
        }
    }

    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        didSendBodyData bytesSent: Int64,
        totalBytesSent: Int64,
        totalBytesExpectedToSend: Int64
    ) {
        guard let taskId = taskToUploadId[task.taskIdentifier],
              var uploadTask = currentUploads[taskId] else {
            return
        }

        let progress = Double(totalBytesSent) / Double(totalBytesExpectedToSend)
        uploadTask.progress = progress
        currentUploads[taskId] = uploadTask

        if Int(progress * 100) % 10 == 0 {
            print("[Postiz] Upload progress: \(Int(progress * 100))%")
        }
    }
}

// MARK: - URLSessionDataDelegate

extension PostizUploadManager: URLSessionDataDelegate {
    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        // Accumulate response data
        if receivedData[dataTask.taskIdentifier] != nil {
            receivedData[dataTask.taskIdentifier]?.append(data)
        } else {
            receivedData[dataTask.taskIdentifier] = data
        }
    }
}

// MARK: - Notifications

extension PostizUploadManager {
    private func sendNotification(title: String, body: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default

        let request = UNNotificationRequest(
            identifier: UUID().uuidString,
            content: content,
            trigger: nil
        )

        UNUserNotificationCenter.current().add(request)
    }
}

// MARK: - Errors

enum PostizError: LocalizedError {
    case noAPIKey
    case appGroupNotConfigured
    case uploadFailed(String)
    case invalidResponse

    var errorDescription: String? {
        switch self {
        case .noAPIKey:
            return "No API key configured. Please add your Postiz API key in Settings."
        case .appGroupNotConfigured:
            return "App Group is not properly configured."
        case .uploadFailed(let message):
            return "Upload failed: \(message)"
        case .invalidResponse:
            return "Received invalid response from server."
        }
    }
}
