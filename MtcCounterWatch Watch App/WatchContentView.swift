import SwiftUI

struct WatchContentView: View {
    @EnvironmentObject var appState: WatchAppState
    @State private var page = 0

    /// While counting is locked the page can't change from the counter.
    private var selection: Binding<Int> {
        Binding(get: { appState.countingLocked ? 0 : page },
                set: { if !appState.countingLocked { page = $0 } })
    }

    var body: some View {
        TabView(selection: selection) {
            WatchCounterView().tag(0)
            WatchRoundsView().tag(1)
        }
        .tabViewStyle(.page)
        // Locking jumps back to the counter screen.
        .onChange(of: appState.countingLocked) { locked in
            if locked { page = 0 }
        }
    }
}
