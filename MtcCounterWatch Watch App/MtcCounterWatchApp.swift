import SwiftUI

@main
struct MtcCounterWatchApp: App {
    #if DEBUG
    @StateObject private var appState = WatchScreenshotMode.makeState()
    #else
    @StateObject private var appState = WatchAppState()
    #endif

    var body: some Scene {
        WindowGroup {
            WatchContentView()
                .environmentObject(appState)
        }
    }
}
