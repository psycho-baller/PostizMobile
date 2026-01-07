import SwiftUI

struct ContentView: View {
    @EnvironmentObject var uploadManager: PostizUploadManager
    @State private var selectedTab = 0

    var body: some View {
        TabView(selection: $selectedTab) {
            UploadHistoryView()
                .tabItem {
                    Label("Uploads", systemImage: "arrow.up.circle.fill")
                }
                .tag(0)

            SettingsView()
                .tabItem {
                    Label("Settings", systemImage: "gearshape.fill")
                }
                .tag(1)
        }
        .tint(.blue)
    }
}

#Preview {
    ContentView()
        .environmentObject(PostizUploadManager.shared)
}
