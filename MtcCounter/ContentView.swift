import SwiftUI

struct ContentView: View {
    @EnvironmentObject var appState: AppState
    @State private var tab = ContentView.firstTab

    private static var firstTab: Tab {
        #if DEBUG
        switch ScreenshotMode.isOn ? ScreenshotMode.tab : "" {
        case "offertory": return .offertory
        case "history": return .history
        case "settings": return .settings
        default: return .counter
        }
        #else
        return .counter
        #endif
    }

    enum Tab { case counter, offertory, history, settings }

    /// While counting is locked the tab can't change (the tab bar is also
    /// hidden then, on the Counter tab).
    private var selection: Binding<Tab> {
        Binding(get: { tab }, set: { if !appState.countingLocked { tab = $0 } })
    }

    var body: some View {
        TabView(selection: selection) {
            CounterView()
                .tabItem {
                    Label("Counter", systemImage: "person.2.fill")
                }
                .tag(Tab.counter)

            OffertoryView()
                .tabItem {
                    Label("Offertory", systemImage: "banknote.fill")
                }
                .tag(Tab.offertory)

            HistoryView()
                .tabItem {
                    Label("History", systemImage: "clock.fill")
                }
                .tag(Tab.history)

            SettingsView()
                .tabItem {
                    Label("Settings", systemImage: "gear")
                }
                .tag(Tab.settings)
        }
        .accentColor(.indigo)
        .alert("Offertory from Apple Watch",
               isPresented: Binding(get: { appState.incomingWatchOffertory != nil }, set: { _ in })) {
            if appState.offertory.isSigned {
                Button("OK", role: .cancel) { appState.ignoreWatchOffertory() }
            } else {
                Button("Use it") {
                    appState.acceptWatchOffertory()
                    tab = .offertory
                }
                Button("Ignore", role: .cancel) { appState.ignoreWatchOffertory() }
            }
        } message: {
            Text(watchMessage)
        }
    }

    /// What arrived from the Watch and what using it will do.
    private var watchMessage: String {
        guard let sheet = appState.incomingWatchOffertory else { return "" }
        var text = "Counted on the watch: \(OffertoryMoney.plain(sheet.totalMinor, sheet.currencyInfo))."
        if sheet.isSigned { text += " Signed on the watch." }
        if appState.offertory.isSigned {
            text += "\n\nThis phone's sheet is signed, so it can't be changed. Clear its signatures, then send again from the watch."
        } else if appState.offertory.isEmpty {
            text += "\n\nUse it to fill this phone's Offertory sheet."
        } else {
            text += "\n\nUsing it replaces the counts on this phone's Offertory sheet."
        }
        return text
    }
}
