import SwiftUI

@main
struct MtcCounterApp: App {
    @StateObject private var appState = AppState()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(appState)
                .onAppear {
                    PhoneWatchLink.shared.start(appState)
                    #if DEBUG
                    ScreenshotMode.seed(appState)
                    ScreenshotMode.rotateIfAsked()
                    ScreenshotMode.scrollToBottomIfAsked()
                    #endif
                }
        }
    }
}
