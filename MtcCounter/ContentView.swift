import SwiftUI

struct ContentView: View {
    @EnvironmentObject var appState: AppState
    @State private var tab = Tab.counter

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
    }
}
