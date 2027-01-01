import SwiftUI

struct WatchContentView: View {
    @EnvironmentObject var appState: WatchAppState
    @Environment(\.scenePhase) private var scenePhase
    @State private var page = WatchContentView.firstPage

    private static var firstPage: Int {
        #if DEBUG
        return WatchScreenshotMode.page
        #else
        return 0
        #endif
    }

    /// While counting is locked the page can't change from the counter.
    private var selection: Binding<Int> {
        Binding(get: { appState.countingLocked ? 0 : page },
                set: { if !appState.countingLocked { page = $0 } })
    }

    var body: some View {
        TabView(selection: selection) {
            WatchCounterView().tag(0)
            WatchRoundsView().tag(1)
            WatchOffertoryView().tag(2)
            WatchOffertoryStatsView().tag(3)
        }
        .tabViewStyle(.page)
        .onAppear {
            WatchLink.shared.start(appState)
            #if DEBUG
            SyncCheck.startIfAsked(appState)
            #endif
        }
        // Wrist raised again: bring the iPhone up to date.
        .onChange(of: scenePhase) { if $0 == .active { WatchLink.shared.sendCount() } }
        // Locking jumps back to the counter screen.
        .onChange(of: appState.countingLocked) { locked in
            if locked { page = 0 }
        }
    }
}
