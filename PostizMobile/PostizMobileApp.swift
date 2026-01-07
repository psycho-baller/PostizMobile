import SwiftUI

@main
struct PostizMobileApp: App {
    @StateObject private var uploadManager = PostizUploadManager.shared

    init() {
        // Request notification permissions
        requestNotificationPermissions()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(uploadManager)
        }
    }

    private func requestNotificationPermissions() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound]) { granted, error in
            if let error = error {
                print("Notification permission error: \(error)")
            }
        }
    }
}

import UserNotifications
