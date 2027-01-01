#if DEBUG
import SwiftUI
import WatchConnectivity

/// Debug builds only: launch options used by tools/watch-screenshots.sh to
/// photograph every Watch screen on several simulators, with sample data, so
/// the layout can be checked on each size. Not in release builds.
///
///   -mtcScreenshot      use sample data (kept apart from the real count)
///   -mtcPage <name>     open counter, rounds, offertory or statistics
///   -mtcLocked          turn the counting lock on
///   -mtcLarge           a large congregation, for the widest numbers
///   -mtcEmpty           nothing counted yet
///   -mtcOpen <name>     open units or sign over the offertory page
///   -mtcScroll <name>   scroll a list to signatures, clear, types or updated
enum WatchScreenshotMode {
    private static let args = ProcessInfo.processInfo.arguments

    static var isOn: Bool { args.contains("-mtcScreenshot") }

    static var page: Int {
        guard isOn else { return 0 }
        return ["counter": 0, "rounds": 1, "offertory": 2, "statistics": 3][value("-mtcPage") ?? ""] ?? 0
    }

    static func opens(_ name: String) -> Bool { isOn && value("-mtcOpen") == name }

    fileprivate static var scrollTarget: String? { isOn ? value("-mtcScroll") : nil }

    private static func value(_ key: String) -> String? {
        guard let i = args.firstIndex(of: key), i + 1 < args.count else { return nil }
        return args[i + 1]
    }

    private static func day(_ iso: String) -> Date {
        ISO8601DateFormatter().date(from: iso + "T09:41:00Z") ?? Date()
    }

    /// The app's state: the saved one, or a fresh sample when asked.
    static func makeState() -> WatchAppState {
        let suite = "mtc.watch.screenshots"
        guard isOn, let defaults = UserDefaults(suiteName: suite) else { return WatchAppState() }
        defaults.removePersistentDomain(forName: suite)
        let state = WatchAppState(defaults: defaults)
        state.offertory = Offertory.empty(currency: "KWD")
        guard !args.contains("-mtcEmpty") else { return state }

        let scale = args.contains("-mtcLarge") ? 12 : 1
        state.rounds = [(42, 51), (38, 47), (25, 31), (12, 18), (9, 14)].map {
            Round(male: $0.0 * scale, female: $0.1 * scale, timestamp: day("2026-11-10"))
        }
        state.male = scale == 1 ? 6 : 128
        state.female = scale == 1 ? 9 : 164

        var sheet = Offertory.empty(currency: "KWD")
        for (label, units) in ["10": 2, "1": 36, "0.500": 23, "0.250": 18, "0.100": 1, "0.050": 2] {
            sheet.setUnits(units, .offertory, label)
        }
        sheet.setUnits(2, .birthday, "5")
        sheet.setUnits(4, .wedding, "10")
        sheet.setUnits(2, .special, "20")
        // The units screen can't change a signed sheet, so show it unsigned.
        sheet.setUnits(23, .upakoshanam, "0.500")
        if !opens("units") {
            sheet.signatures[0] = OffertorySignature(name: "Thomas Mathew",
                                                     strokes: [[80, 600, 200, 250, 330, 700, 460, 300, 600, 650, 760, 380]],
                                                     color: "navy")
        }
        state.offertory = sheet

        func service(_ iso: String, _ counts: [OffertoryColumn: [String: Int]],
                     currency: String = "KWD") -> (isoDate: String, sheet: Offertory) {
            var s = Offertory.empty(currency: currency)
            for (column, row) in counts { for (label, units) in row { s.setUnits(units, column, label) } }
            return (isoDate: iso, sheet: s)
        }
        state.updateStatistics(OffertoryStatsReport.make(from: [
            service("2026-11-03", [.offertory: ["20": 40, "10": 33, "1": 12], .birthday: ["5": 3], .wedding: ["10": 4]]),
            service("2026-11-10", [.offertory: ["20": 31, "0.250": 7], .special: ["20": 6], .upakoshanam: ["5": 2]]),
            service("2026-11-10", [.offertory: ["500": 5]], currency: "INR"),
        ], now: day("2026-11-10")))
        state.countingLocked = args.contains("-mtcLocked")
        return state
    }
}

extension View {
    /// Scroll this list to the part named by -mtcScroll.
    func watchScreenshotScroll() -> some View {
        ScrollViewReader { proxy in
            self.onAppear {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
                    switch WatchScreenshotMode.scrollTarget {
                    case "signatures": proxy.scrollTo(0, anchor: .top)
                    case "types": proxy.scrollTo(OffertoryColumn.offertory, anchor: .top)
                    case let name?: proxy.scrollTo(name, anchor: .bottom)
                    case nil: break
                    }
                }
            }
        }
    }

    /// Push the units screen when -mtcOpen units is given.
    func watchScreenshotUnits() -> some View { modifier(WatchScreenshotUnits()) }
}

private struct WatchScreenshotUnits: ViewModifier {
    @State private var open = false

    func body(content: Content) -> some View {
        content
            .navigationDestination(isPresented: $open) { WatchUnitsView(column: .upakoshanam, label: "0.500") }
            .onAppear {
                guard WatchScreenshotMode.opens("units") else { return }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { open = true }
            }
    }
}

/// Debug builds only: `-mtcSync`, used by tools/sync-check.sh to drive this app
/// without touching the screen. It does what Documents/do.txt says and keeps
/// writing what it holds to Documents/state.txt.
enum SyncCheck {
    private static var timer: Timer?

    static func startIfAsked(_ appState: WatchAppState) {
        // Remembered, as the other device can open this app without the option.
        let defaults = UserDefaults.standard
        if ProcessInfo.processInfo.arguments.contains("-mtcSync") { defaults.set(true, forKey: "mtcSyncCheck") }
        guard defaults.bool(forKey: "mtcSyncCheck"), timer == nil else { return }
        let folder = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let ask = folder.appendingPathComponent("do.txt"), state = folder.appendingPathComponent("state.txt")
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        timer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { _ in
            if let what = try? String(contentsOf: ask, encoding: .utf8) {
                try? FileManager.default.removeItem(at: ask)
                switch what.trimmingCharacters(in: .whitespacesAndNewlines) {
                case "male": appState.male += 1
                case "female": appState.female += 1
                case "round": _ = appState.addRound()
                case "send sheet":
                    appState.offertory = Offertory.empty(currency: "KWD")
                    appState.offertory.setUnits(3, .offertory, "20")
                    WatchLink.shared.send(appState.offertory)
                default: break
                }
            }
            let line = "\(appState.male) \(appState.female) \(appState.rounds.count) \(appState.grandTotal) \(appState.offertoryStats?.periods.last?.figures.first?.total ?? 0)"
            try? line.write(to: state, atomically: true, encoding: .utf8)
            let s = WCSession.default
            let link = "active \(s.activationState.rawValue) companion \(s.isCompanionAppInstalled) reachable \(s.isReachable) got \(s.receivedApplicationContext.keys.sorted()) \(WatchLink.shared.problem)"
            try? link.write(to: folder.appendingPathComponent("link.txt"), atomically: true, encoding: .utf8)
        }
    }
}
#endif
