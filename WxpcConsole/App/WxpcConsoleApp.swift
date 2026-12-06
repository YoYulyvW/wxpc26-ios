import SwiftUI

@main
struct WxpcConsoleApp: App {
    @StateObject private var settings = AppSettings.shared
    @StateObject private var updater = AppUpdateManager.shared

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(settings)
                .environmentObject(updater)
        }
    }
}
