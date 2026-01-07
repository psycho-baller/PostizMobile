import SwiftUI

/// Main home view displaying drafts and quick actions
struct HomeView: View {
    @StateObject private var draftManager = DraftManager.shared
    @State private var showingNewDraft = false
    @State private var selectedDraft: Draft?
    @State private var integrations: [Integration] = []

    var body: some View {
        NavigationStack {
            Group {
                if draftManager.drafts.isEmpty {
                    emptyStateView
                } else {
                    draftListView
                }
            }
            .navigationTitle("Home")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button(action: createNewDraft) {
                        Image(systemName: "plus.circle.fill")
                            .font(.title2)
                    }
                }
            }
            .sheet(isPresented: $showingNewDraft) {
                if let draft = selectedDraft {
                    DraftEditorView(draft: draft, integrations: integrations)
                }
            }
            .task {
                await loadIntegrations()
            }
        }
    }

    // MARK: - Empty State

    private var emptyStateView: some View {
        VStack(spacing: 24) {
            Spacer()

            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [.blue.opacity(0.2), .purple.opacity(0.2)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 120, height: 120)

                Image(systemName: "doc.badge.plus")
                    .font(.system(size: 50, weight: .light))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [.blue, .purple],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
            }

            VStack(spacing: 8) {
                Text("No Drafts Yet")
                    .font(.title2)
                    .fontWeight(.semibold)

                Text("Create a draft to compose and schedule\nposts across multiple platforms")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

            Button(action: createNewDraft) {
                HStack(spacing: 8) {
                    Image(systemName: "plus.circle.fill")
                    Text("Create Your First Draft")
                }
                .font(.headline)
                .foregroundStyle(.white)
                .padding(.horizontal, 24)
                .padding(.vertical, 14)
                .background(
                    LinearGradient(
                        colors: [.blue, .purple],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .clipShape(Capsule())
            }
            .shadow(color: .blue.opacity(0.3), radius: 8, y: 4)

            Spacer()
        }
        .padding()
        .background(Color(.systemGroupedBackground))
    }

    // MARK: - Draft List

    private var draftListView: some View {
        List {
            ForEach(draftManager.drafts) { draft in
                DraftRowView(draft: draft, integrations: integrations)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        selectedDraft = draft
                        showingNewDraft = true
                    }
                    .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                        Button(role: .destructive) {
                            withAnimation {
                                draftManager.deleteDraft(draft)
                            }
                        } label: {
                            Label("Delete", systemImage: "trash")
                        }
                    }
            }
        }
        .listStyle(.insetGrouped)
    }

    // MARK: - Actions

    private func createNewDraft() {
        let draft = draftManager.createDraft()
        selectedDraft = draft
        showingNewDraft = true

        let generator = UIImpactFeedbackGenerator(style: .medium)
        generator.impactOccurred()
    }

    private func loadIntegrations() async {
        do {
            integrations = try await PostizAPIClient.shared.fetchIntegrations()
        } catch {
            print("[Postiz] Failed to load integrations: \(error)")
        }
    }
}

// MARK: - Draft Row View

struct DraftRowView: View {
    let draft: Draft
    let integrations: [Integration]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Title and time
            HStack {
                Text(displayTitle)
                    .font(.headline)
                    .lineLimit(1)

                Spacer()

                if draft.scheduledDate != nil {
                    Image(systemName: "calendar.badge.clock")
                        .foregroundStyle(.orange)
                        .font(.subheadline)
                }
            }

            // Content preview
            if !draft.defaultContent.isEmpty {
                Text(draft.defaultContent)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }

            // Media and platforms
            HStack(spacing: 12) {
                // Media count
                if !draft.mediaItems.isEmpty {
                    HStack(spacing: 4) {
                        Image(systemName: "photo.stack")
                        Text("\(draft.mediaItems.count)")
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }

                // Selected platforms
                if !draft.selectedIntegrationIds.isEmpty {
                    HStack(spacing: -4) {
                        ForEach(selectedPlatformIcons.prefix(4), id: \.self) { icon in
                            Image(systemName: icon)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        if draft.selectedIntegrationIds.count > 4 {
                            Text("+\(draft.selectedIntegrationIds.count - 4)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                Spacer()

                // Updated time
                Text(relativeTime)
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }

            // Scheduled date if set
            if let scheduledDate = draft.scheduledDate {
                HStack(spacing: 4) {
                    Image(systemName: "clock")
                    Text("Scheduled: \(scheduledDate.formatted(date: .abbreviated, time: .shortened))")
                }
                .font(.caption)
                .foregroundStyle(.orange)
            }
        }
        .padding(.vertical, 4)
    }

    private var displayTitle: String {
        if !draft.title.isEmpty {
            return draft.title
        }
        if !draft.defaultContent.isEmpty {
            let preview = draft.defaultContent.prefix(30)
            return preview.count < draft.defaultContent.count ? "\(preview)..." : String(preview)
        }
        return "Untitled Draft"
    }

    private var selectedPlatformIcons: [String] {
        draft.selectedIntegrationIds.compactMap { id in
            integrations.first { $0.id == id }?.iconName
        }
    }

    private var relativeTime: String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: draft.updatedAt, relativeTo: Date())
    }
}

#Preview {
    HomeView()
}
