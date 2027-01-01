import SwiftUI

@main
struct MtcCounterApp: App {
    @StateObject private var appState: AppState

    init() {
        // Listen to the Watch from the very start: a tap there can open this
        // app in the background, where no screen ever appears.
        let state = AppState()
        _appState = StateObject(wrappedValue: state)
        PhoneWatchLink.shared.start(state)
        #if DEBUG
        SyncCheck.startIfAsked(state)
        #endif
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(appState)
                .onAppear {
                    #if DEBUG
                    ScreenshotMode.seed(appState)
                    ScreenshotMode.rotateIfAsked()
                    ScreenshotMode.scrollToBottomIfAsked()
                    #endif
                }
        }
    }
}
