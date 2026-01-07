import Foundation

/// Builds multipart/form-data requests for file uploads
/// Writes body to a temporary file to enable streaming (avoids RAM issues)
final class MultipartFormBuilder {

    private let boundary: String
    private var bodyParts: [BodyPart] = []

    struct BodyPart {
        let name: String
        let filename: String?
        let mimeType: String?
        let data: Data?
        let fileURL: URL?
    }

    init() {
        self.boundary = "Boundary-\(UUID().uuidString)"
    }

    // MARK: - Content Type

    var contentType: String {
        "multipart/form-data; boundary=\(boundary)"
    }

    // MARK: - Adding Parts

    /// Adds a text field to the form
    func addTextField(name: String, value: String) {
        guard let data = value.data(using: .utf8) else { return }
        bodyParts.append(BodyPart(
            name: name,
            filename: nil,
            mimeType: nil,
            data: data,
            fileURL: nil
        ))
    }

    /// Adds a file from a URL to the form
    /// - Parameters:
    ///   - name: Form field name (usually "file")
    ///   - fileURL: URL to the file on disk
    ///   - mimeType: MIME type of the file (optional, will be inferred if nil)
    func addFile(name: String, fileURL: URL, mimeType: String? = nil) {
        let filename = fileURL.lastPathComponent
        let inferredMimeType = mimeType ?? Self.mimeType(for: fileURL)

        bodyParts.append(BodyPart(
            name: name,
            filename: filename,
            mimeType: inferredMimeType,
            data: nil,
            fileURL: fileURL
        ))
    }

    // MARK: - Building Request Body

    /// Writes the multipart body to a temporary file for streaming upload
    /// - Returns: URL to the temporary file containing the request body
    func writeBodyToFile() throws -> URL {
        let tempDir = FileManager.default.temporaryDirectory
        let bodyFileURL = tempDir.appendingPathComponent("upload-\(UUID().uuidString).tmp")

        FileManager.default.createFile(atPath: bodyFileURL.path, contents: nil)
        let fileHandle = try FileHandle(forWritingTo: bodyFileURL)

        defer {
            try? fileHandle.close()
        }

        for part in bodyParts {
            // Write boundary
            try fileHandle.write(contentsOf: "--\(boundary)\r\n".data(using: .utf8)!)

            // Write headers
            var disposition = "Content-Disposition: form-data; name=\"\(part.name)\""
            if let filename = part.filename {
                disposition += "; filename=\"\(filename)\""
            }
            disposition += "\r\n"
            try fileHandle.write(contentsOf: disposition.data(using: .utf8)!)

            if let mimeType = part.mimeType {
                try fileHandle.write(contentsOf: "Content-Type: \(mimeType)\r\n".data(using: .utf8)!)
            }

            // Empty line before content
            try fileHandle.write(contentsOf: "\r\n".data(using: .utf8)!)

            // Write content
            if let data = part.data {
                try fileHandle.write(contentsOf: data)
            } else if let fileURL = part.fileURL {
                // Stream file in chunks to avoid loading entire file into memory
                let inputHandle = try FileHandle(forReadingFrom: fileURL)
                defer { try? inputHandle.close() }

                let chunkSize = 1024 * 1024 // 1MB chunks
                while autoreleasepool(invoking: {
                    let chunk = inputHandle.readData(ofLength: chunkSize)
                    if chunk.isEmpty { return false }
                    try? fileHandle.write(contentsOf: chunk)
                    return true
                }) {}
            }

            // Line break after content
            try fileHandle.write(contentsOf: "\r\n".data(using: .utf8)!)
        }

        // Write closing boundary
        try fileHandle.write(contentsOf: "--\(boundary)--\r\n".data(using: .utf8)!)

        return bodyFileURL
    }

    // MARK: - MIME Type Detection

    /// Infers MIME type from file extension
    static func mimeType(for url: URL) -> String {
        let ext = url.pathExtension.lowercased()

        switch ext {
        // Images
        case "jpg", "jpeg":
            return "image/jpeg"
        case "png":
            return "image/png"
        case "gif":
            return "image/gif"
        case "heic":
            return "image/heic"
        case "webp":
            return "image/webp"

        // Videos
        case "mp4", "m4v":
            return "video/mp4"
        case "mov":
            return "video/quicktime"
        case "avi":
            return "video/x-msvideo"
        case "mkv":
            return "video/x-matroska"
        case "webm":
            return "video/webm"

        default:
            return "application/octet-stream"
        }
    }
}
