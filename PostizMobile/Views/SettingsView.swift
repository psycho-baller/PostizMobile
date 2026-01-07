import SwiftUI

struct SettingsView: View {
    @State private var apiKey: String = ""
    @State private var customDomain: String = ""
    @State private var isKeyVisible: Bool = false
    @State private var isTesting: Bool = false
    @State private var testResult: TestResult?
    @State private var showingClearConfirmation = false

    private var hasStoredKey: Bool {
        KeychainManager.shared.hasAPIKey
    }

    private var hasStoredDomain: Bool {
        Constants.isUsingCustomDomain
    }

    enum TestResult {
        case success
        case failure(String)
    }

    var body: some View {
        NavigationStack {
            Form {
                // Server Domain Section (for self-hosted)
                Section {
                    TextField("https://your-postiz-instance.com", text: $customDomain)
                        .keyboardType(.URL)
                        .textContentType(.URL)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)

                    if hasStoredDomain {
                        HStack {
                            Image(systemName: "server.rack")
                                .foregroundStyle(.blue)
                            Text(Constants.currentDomain)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }

                    HStack {
                        Button {
                            saveDomain()
                        } label: {
                            Text("Save Domain")
                        }
                        .disabled(customDomain.isEmpty)

                        Spacer()

                        if hasStoredDomain {
                            Button("Use Cloud", role: .destructive) {
                                clearDomain()
                            }
                            .font(.caption)
                        }
                    }
                } header: {
                    Text("Server Domain")
                } footer: {
                    Text("For self-hosted Postiz. Leave empty to use the official cloud service (app.postiz.com).")
                }

                // API Key Section
                Section {
                    HStack {
                        if isKeyVisible {
                            TextField("Enter API Key", text: $apiKey)
                                .textContentType(.password)
                                .autocorrectionDisabled()
                                .textInputAutocapitalization(.never)
                        } else {
                            SecureField("Enter API Key", text: $apiKey)
                                .textContentType(.password)
                                .autocorrectionDisabled()
                                .textInputAutocapitalization(.never)
                        }

                        Button {
                            isKeyVisible.toggle()
                        } label: {
                            Image(systemName: isKeyVisible ? "eye.slash" : "eye")
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }

                    if hasStoredKey && apiKey.isEmpty {
                        HStack {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(.green)
                            Text("API key saved")
                                .foregroundStyle(.secondary)
                        }
                    }
                } header: {
                    Text("Postiz API Key")
                } footer: {
                    Text("Your API key is stored securely in the iOS Keychain and shared with the Share Extension.")
                }

                // Actions Section
                Section {
                    Button {
                        saveAPIKey()
                    } label: {
                        HStack {
                            Image(systemName: "key.fill")
                            Text("Save API Key")
                        }
                    }
                    .disabled(apiKey.isEmpty)

                    Button {
                        testConnection()
                    } label: {
                        HStack {
                            if isTesting {
                                ProgressView()
                                    .scaleEffect(0.8)
                            } else {
                                Image(systemName: "network")
                            }
                            Text("Test Connection")
                        }
                    }
                    .disabled(!hasStoredKey || isTesting)

                    if hasStoredKey {
                        Button(role: .destructive) {
                            showingClearConfirmation = true
                        } label: {
                            HStack {
                                Image(systemName: "trash")
                                Text("Clear API Key")
                            }
                        }
                    }
                }

                // Test Result Section
                if let result = testResult {
                    Section {
                        switch result {
                        case .success:
                            HStack {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(.green)
                                Text("Connection successful!")
                            }
                        case .failure(let error):
                            HStack {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(.red)
                                Text(error)
                            }
                        }
                    }
                }

                // Info Section
                Section {
                    Link(destination: URL(string: "https://postiz.com")!) {
                        HStack {
                            Image(systemName: "globe")
                            Text("Open Postiz Dashboard")
                            Spacer()
                            Image(systemName: "arrow.up.right")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }

                    HStack {
                        Text("App Version")
                        Spacer()
                        Text(appVersion)
                            .foregroundStyle(.secondary)
                    }
                } header: {
                    Text("About")
                }

                // How to Use Section
                Section {
                    VStack(alignment: .leading, spacing: 12) {
                        InstructionRow(number: 1, text: "Enter your Postiz API key above")
                        InstructionRow(number: 2, text: "Open Photos and select a video or image")
                        InstructionRow(number: 3, text: "Tap Share and select \"Postiz\"")
                        InstructionRow(number: 4, text: "Add a caption and select platforms")
                        InstructionRow(number: 5, text: "Tap Post - upload continues in background")
                    }
                    .padding(.vertical, 8)
                } header: {
                    Text("How to Use")
                }

                // Debug Section
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("API URL:")
                                .fontWeight(.medium)
                            Spacer()
                        }
                        Text(Constants.apiBaseURL)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .textSelection(.enabled)

                        Divider()

                        HStack {
                            Text("App Group:")
                            Spacer()
                            Text(Constants.sharedDefaults != nil ? "✓ OK" : "✗ Not configured")
                                .foregroundStyle(Constants.sharedDefaults != nil ? .green : .red)
                        }

                        HStack {
                            Text("API Key:")
                            Spacer()
                            Text(hasStoredKey ? "✓ Saved" : "✗ Not set")
                                .foregroundStyle(hasStoredKey ? .green : .red)
                        }

                        HStack {
                            Text("Custom Domain:")
                            Spacer()
                            Text(Constants.customDomain ?? "None (using cloud)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                } header: {
                    Text("Debug Info")
                }
            }
            .navigationTitle("Settings")
            .confirmationDialog(
                "Clear API Key?",
                isPresented: $showingClearConfirmation,
                titleVisibility: .visible
            ) {
                Button("Clear", role: .destructive) {
                    clearAPIKey()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This will remove your saved API key. You'll need to enter it again to use Postiz.")
            }
        }
    }

    // MARK: - Helper Views

    private var appVersion: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }

    // MARK: - Actions

    private func saveAPIKey() {
        guard !apiKey.isEmpty else { return }

        if KeychainManager.shared.save(apiKey: apiKey) {
            apiKey = ""
            testResult = nil

            // Provide haptic feedback
            let generator = UINotificationFeedbackGenerator()
            generator.notificationOccurred(.success)
        }
    }

    private func clearAPIKey() {
        KeychainManager.shared.delete()
        apiKey = ""
        testResult = nil
    }

    private func saveDomain() {
        guard !customDomain.isEmpty else { return }

        Constants.customDomain = customDomain
        customDomain = ""
        testResult = nil

        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.success)
    }

    private func clearDomain() {
        Constants.clearCustomDomain()
        customDomain = ""
        testResult = nil
    }

    private func testConnection() {
        isTesting = true
        testResult = nil

        print("[Postiz] Testing connection to: \(Constants.apiBaseURL)")
        print("[Postiz] API Key present: \(KeychainManager.shared.hasAPIKey)")

        Task {
            do {
                _ = try await PostizAPIClient.shared.testConnection()
                await MainActor.run {
                    print("[Postiz] Connection test succeeded!")
                    testResult = .success
                    isTesting = false

                    let generator = UINotificationFeedbackGenerator()
                    generator.notificationOccurred(.success)
                }
            } catch {
                await MainActor.run {
                    print("[Postiz] Connection test failed: \(error)")
                    testResult = .failure(error.localizedDescription)
                    isTesting = false

                    let generator = UINotificationFeedbackGenerator()
                    generator.notificationOccurred(.error)
                }
            }
        }
    }
}

// MARK: - Instruction Row

struct InstructionRow: View {
    let number: Int
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Text("\(number)")
                .font(.caption)
                .fontWeight(.bold)
                .foregroundStyle(.white)
                .frame(width: 20, height: 20)
                .background(Color.blue)
                .clipShape(Circle())

            Text(text)
                .font(.subheadline)
        }
    }
}

#Preview {
    SettingsView()
}
