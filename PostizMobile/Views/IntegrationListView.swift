import SwiftUI

struct IntegrationListView: View {
    @State private var integrations: [Integration] = []
    @State private var isLoading = false
    @State private var error: String?
    @Binding var selectedIntegrations: Set<String>

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Post to")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            if isLoading {
                ProgressView()
                    .frame(maxWidth: .infinity)
                    .padding()
            } else if let error = error {
                HStack {
                    Image(systemName: "exclamationmark.triangle")
                        .foregroundStyle(.orange)
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            } else if integrations.isEmpty {
                Text("No connected platforms found")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(integrations) { integration in
                            IntegrationToggle(
                                integration: integration,
                                isSelected: selectedIntegrations.contains(integration.id)
                            ) {
                                if selectedIntegrations.contains(integration.id) {
                                    selectedIntegrations.remove(integration.id)
                                } else {
                                    selectedIntegrations.insert(integration.id)
                                }
                            }
                        }
                    }
                }
            }
        }
        .task {
            await loadIntegrations()
        }
    }

    private func loadIntegrations() async {
        isLoading = true
        error = nil

        do {
            integrations = try await PostizAPIClient.shared.fetchIntegrations()
        } catch {
            self.error = error.localizedDescription
        }

        isLoading = false
    }
}

// MARK: - Integration Toggle

struct IntegrationToggle: View {
    let integration: Integration
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                ZStack {
                    Circle()
                        .fill(isSelected ? platformColor : Color(.systemGray5))
                        .frame(width: 50, height: 50)

                    Image(systemName: integration.iconName)
                        .font(.title2)
                        .foregroundStyle(isSelected ? .white : .primary)

                    if isSelected {
                        Circle()
                            .stroke(platformColor, lineWidth: 3)
                            .frame(width: 56, height: 56)
                    }
                }

                Text(integration.name)
                    .font(.caption2)
                    .lineLimit(1)
                    .foregroundStyle(isSelected ? .primary : .secondary)
            }
            .frame(width: 70)
        }
        .buttonStyle(.plain)
    }

    private var platformColor: Color {
        switch integration.type.lowercased() {
        case "x":
            return .black
        case "linkedin":
            return Color(red: 0.0, green: 0.47, blue: 0.71)
        case "instagram":
            return Color(red: 0.89, green: 0.25, blue: 0.55)
        case "youtube":
            return Color.red
        case "tiktok":
            return Color.black
        case "facebook":
            return Color(red: 0.23, green: 0.35, blue: 0.6)
        default:
            return .blue
        }
    }
}

#Preview {
    IntegrationListView(selectedIntegrations: .constant(Set()))
        .padding()
}
