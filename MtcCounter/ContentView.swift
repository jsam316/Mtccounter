import SwiftUI

struct ContentView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @State private var tab = ContentView.firstTab
    @State private var width: CGFloat = 0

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

    /// The Malayalam tab names are too wide for the tab bar at the top of a
    /// narrow iPad, which then hides Settings behind an arrow: show its icon.
    private var settingsTabIsIcon: Bool {
        appState.language == .malayalam && horizontalSizeClass == .regular && width < 900
    }

    var body: some View {
        TabView(selection: selection) {
            CounterView()
                .tabItem {
                    Label(tr("Counter"), systemImage: "person.2.fill")
                }
                .tag(Tab.counter)

            OffertoryView()
                .tabItem {
                    Label(tr("Offertory"), systemImage: "banknote.fill")
                }
                .tag(Tab.offertory)

            HistoryView()
                .tabItem {
                    Label(tr("History"), systemImage: "clock.fill")
                }
                .tag(Tab.history)

            SettingsView()
                .tabItem {
                    if settingsTabIsIcon {
                        Image(systemName: "gear").accessibilityLabel(tr("Settings"))
                    } else {
                        Label(tr("Settings"), systemImage: "gear")
                    }
                }
                .tag(Tab.settings)
        }
        .accentColor(.indigo)
        .background(GeometryReader { geo in
            Color.clear
                .onAppear { width = geo.size.width }
                .onChange(of: geo.size.width) { width = $0 }
        })
        // Redraw every screen when the language changes; the tab stays put.
        .id(appState.language)
        // Dates and the date picker follow the app's language too.
        .environment(\.locale, appState.language.locale)
        .alert(tr("Offertory from Apple Watch"),
               isPresented: Binding(get: { appState.incomingWatchOffertory != nil }, set: { _ in })) {
            if appState.offertory.isReadOnly {
                Button(tr("OK"), role: .cancel) { appState.ignoreWatchOffertory() }
            } else {
                Button(tr("Use it")) {
                    appState.acceptWatchOffertory()
                    tab = .offertory
                }
                Button(tr("Ignore"), role: .cancel) { appState.ignoreWatchOffertory() }
            }
        } message: {
            Text(watchMessage)
        }
    }

    /// What arrived from the Watch and what using it will do.
    private var watchMessage: String {
        guard let sheet = appState.incomingWatchOffertory else { return "" }
        var text = tr("Counted on the watch: {amount}.", ["amount": OffertoryMoney.plain(sheet.totalMinor, sheet.currencyInfo)])
        if sheet.isSigned { text += " " + tr("Signed on the watch.") }
        if appState.offertory.locked {
            text += "\n\n" + tr("The signatures on this phone's sheet are done, so it can't be changed. Save the record or start a new sheet, then send again from the watch.")
        } else if appState.offertory.isSigned {
            text += "\n\n" + tr("This phone's sheet is signed, so it can't be changed. Clear its signatures, then send again from the watch.")
        } else if appState.offertory.isEmpty {
            text += "\n\n" + tr("Use it to fill this phone's Offertory sheet.")
        } else {
            text += "\n\n" + tr("Using it replaces the counts on this phone's Offertory sheet.")
        }
        return text
    }
}

// MARK: - iPad reading width

/// On iPad, keeps a form or list to a comfortable width in the middle of the
/// screen instead of stretching each row from edge to edge, where a count and
/// its amount end up far apart. Phones are unchanged.
struct ReadableWidth: ViewModifier {
    @Environment(\.horizontalSizeClass) private var sizeClass
    var maxWidth: CGFloat
    @State private var width: CGFloat = 0

    private var margin: CGFloat {
        sizeClass == .regular ? max(0, (width - maxWidth) / 2) : 0
    }

    func body(content: Content) -> some View {
        Group {
            if #available(iOS 17.0, *) {
                content.contentMargins(.horizontal, margin, for: .scrollContent)
            } else {
                content
                    .scrollContentBackground(.hidden)
                    .padding(.horizontal, margin)
                    .background(Color(.systemGroupedBackground))
            }
        }
        .background(GeometryReader { geo in
            Color.clear
                .onAppear { width = geo.size.width }
                .onChange(of: geo.size.width) { width = $0 }
        })
    }
}

extension View {
    func readableWidth(_ maxWidth: CGFloat = 720) -> some View {
        modifier(ReadableWidth(maxWidth: maxWidth))
    }
}
