import SwiftUI

struct UploadHistoryView: View {
    @EnvironmentObject var uploadManager: PostizUploadManager

    var body: some View {
        NavigationStack {
            Group {
                if uploadManager.currentUploads.isEmpty && uploadManager.uploadHistory.isEmpty {
                    emptyStateView
                } else {
                    uploadListView
                }
            }
            .navigationTitle("Uploads")
        }
    }

    // MARK: - Empty State

    private var emptyStateView: some View {
        VStack(spacing: 20) {
            Image(systemName: "arrow.up.circle")
                .font(.system(size: 60))
                .foregroundStyle(.secondary)

            Text("No Uploads Yet")
                .font(.title2)
                .fontWeight(.semibold)

            Text("Share a photo or video from your library to upload it to Postiz")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)

            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Image(systemName: "photo.on.rectangle")
                        .foregroundStyle(.blue)
                    Text("Open Photos app")
                }

                HStack {
                    Image(systemName: "square.and.arrow.up")
                        .foregroundStyle(.blue)
                    Text("Tap Share")
                }

                HStack {
                    Image(systemName: "app.fill")
                        .foregroundStyle(.blue)
                    Text("Select Postiz")
                }
            }
            .font(.subheadline)
            .padding(.top, 20)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemGroupedBackground))
    }

    // MARK: - Upload List

    private var uploadListView: some View {
        List {
            // Active Uploads
            if !uploadManager.currentUploads.isEmpty {
                Section {
                    ForEach(Array(uploadManager.currentUploads.values).sorted(by: { $0.createdAt > $1.createdAt })) { upload in
                        ActiveUploadRow(upload: upload)
                    }
                } header: {
                    Text("Active")
                }
            }

            // Completed Uploads
            if !uploadManager.uploadHistory.isEmpty {
                Section {
                    ForEach(uploadManager.uploadHistory) { upload in
                        CompletedUploadRow(upload: upload)
                    }
                } header: {
                    Text("History")
                }
            }
        }
    }
}

// MARK: - Active Upload Row

struct ActiveUploadRow: View {
    let upload: UploadTask

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: iconName)
                    .foregroundStyle(.blue)

                Text(upload.fileName)
                    .fontWeight(.medium)
                    .lineLimit(1)

                Spacer()

                if upload.status == .uploading {
                    ProgressView()
                        .scaleEffect(0.8)
                }
            }

            ProgressView(value: upload.progress)
                .tint(.blue)

            HStack {
                Text(statusText)
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Spacer()

                Text(formattedFileSize)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }

    private var iconName: String {
        if upload.fileName.lowercased().contains(where: { ["mp4", "mov", "m4v"].contains(String($0)) }) {
            return "video.fill"
        }
        return "photo.fill"
    }

    private var statusText: String {
        switch upload.status {
        case .pending:
            return "Waiting..."
        case .uploading:
            return "Uploading \(Int(upload.progress * 100))%"
        case .completed:
            return "Complete"
        case .failed:
            return upload.errorMessage ?? "Failed"
        }
    }

    private var formattedFileSize: String {
        ByteCountFormatter.string(fromByteCount: upload.fileSize, countStyle: .file)
    }
}

// MARK: - Completed Upload Row

struct CompletedUploadRow: View {
    let upload: UploadTask

    var body: some View {
        HStack {
            Image(systemName: upload.status == .completed ? "checkmark.circle.fill" : "xmark.circle.fill")
                .foregroundStyle(upload.status == .completed ? .green : .red)

            VStack(alignment: .leading, spacing: 2) {
                Text(upload.fileName)
                    .fontWeight(.medium)
                    .lineLimit(1)

                HStack {
                    Text(formattedDate)

                    if upload.status == .failed, let error = upload.errorMessage {
                        Text("• \(error)")
                            .lineLimit(1)
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }

            Spacer()

            Text(formattedFileSize)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var formattedDate: String {
        guard let date = upload.completedAt else {
            return ""
        }

        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: date, relativeTo: Date())
    }

    private var formattedFileSize: String {
        ByteCountFormatter.string(fromByteCount: upload.fileSize, countStyle: .file)
    }
}

#Preview {
    UploadHistoryView()
        .environmentObject(PostizUploadManager.shared)
}
