#if DEBUG
import SwiftUI
import WatchConnectivity
import UIKit

/// Debug builds only: launch options used by tools/screenshots.sh to take
/// screenshots of every screen on several iPhone and iPad simulators, with
/// sample data, so layout can be checked on each model. Not in release builds.
///
///   -mtcScreenshot           fill the app with sample data
///   -mtcTab <name>           open counter, offertory, history or settings
///   -mtcDetails              open the service details over the counter
///   -mtcLocked               turn the counting lock on
///   -mtcSave                 open the "Save this service?" question
///   -mtcBottom               scroll to the end of the screen
///   -mtcLang <en|ml>         language to show (English if not given)
///   -mtcStatsYear            show the statistics for the year, not the month
///   -mtcOffertoryStats       scroll Settings to the offertory statistics
///   -mtcLandscape            turn the screen to landscape
enum ScreenshotMode {
    private static let args = ProcessInfo.processInfo.arguments

    static var isOn: Bool { args.contains("-mtcScreenshot") }
    static var tab: String { value("-mtcTab") ?? "counter" }
    static var showDetails: Bool { isOn && args.contains("-mtcDetails") }

    static var showSave: Bool { isOn && args.contains("-mtcSave") }
    static var language: AppLanguage { value("-mtcLang").flatMap(AppLanguage.init) ?? .english }

    /// Scroll the form on screen to its end when asked.
    static func scrollToBottomIfAsked() {
        guard isOn, args.contains("-mtcBottom") else { return }
        func lists(in view: UIView) -> [UIScrollView] {
            (view is UICollectionView ? [view as! UIScrollView] : []) + view.subviews.flatMap { lists(in: $0) }
        }
        // Repeated: rows are measured as they appear, so the end moves.
        for delay in [1.5, 2.2, 2.9] {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                let windows = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap { $0.windows }
                for list in windows.flatMap({ lists(in: $0) }) {
                    let end = list.contentSize.height - list.bounds.height + list.adjustedContentInset.bottom
                    if end > 0 { list.setContentOffset(CGPoint(x: 0, y: end), animated: false) }
                }
            }
        }
    }

    static var showOffertoryStats: Bool { isOn && args.contains("-mtcOffertoryStats") }
    /// The sample data's month or year, whatever today's date is.
    static var statisticsPeriod: StatisticsPeriod? {
        guard isOn else { return nil }
        return args.contains("-mtcStatsYear") ? .year(2026) : .month(year: 2026, month: 11)
    }

    private static func value(_ key: String) -> String? {
        guard let i = args.firstIndex(of: key), i + 1 < args.count else { return nil }
        return args[i + 1]
    }

    private static func day(_ iso: String) -> Date { ISODay.date(from: iso) ?? Date() }

    /// Fill the app with a realistic service in progress and saved history.
    static func seed(_ appState: AppState) {
        guard isOn else { return }
        appState.parishes = ["St. Thomas Mar Thoma Church - Kuwait", "Ebenezer"]
        appState.celebrants = ["Rev. Thomas Mathew", "Rev. John Varghese"]

        var details = ServiceDetails()
        details.serviceDate = day("2026-11-10")
        details.service = "Morning"
        details.parish = "St. Thomas Mar Thoma Church - Kuwait"
        details.celebrant = "Rev. Thomas Mathew"
        details.sermon = "The Good Shepherd"
        details.scriptureBook = "John"
        details.scriptureChapter = 10
        details.verseFrom = "11"
        details.verseTo = "16"
        appState.details = details

        appState.rounds = [Round(male: 42, female: 51, timestamp: day("2026-11-10")),
                           Round(male: 38, female: 47, timestamp: day("2026-11-10"))]
        appState.male = 6
        appState.female = 9

        var sheet = Offertory.empty(currency: "KWD", venue: "NECK - Hall of Peace")
        sheet.specialLabel = "Harvest"
        for (label, units) in ["10": 2, "1": 36, "0.500": 23, "0.250": 18, "0.100": 1, "0.050": 2] {
            sheet.setUnits(units, .offertory, label)
        }
        sheet.setUnits(2, .birthday, "5")
        sheet.setUnits(4, .wedding, "10")
        sheet.setUnits(2, .special, "20")
        sheet.setUnits(6, .special, "10")
        appState.offertory = sheet

        func record(_ iso: String, _ m: Int, _ f: Int, _ kwd: [String: Int],
                    parish: String? = nil) -> AttendanceRecord {
            var s = Offertory.empty(currency: "KWD", venue: "NECK - Hall of Peace")
            for (label, units) in kwd { s.setUnits(units, .offertory, label) }
            s.signatures[0] = OffertorySignature(name: "Thomas Mathew",
                                                 strokes: [[80, 600, 200, 250, 330, 700, 460, 300, 600, 650, 760, 380]],
                                                 color: "navy")
            let d = day(iso)
            let f2 = DateFormatter()
            f2.dateStyle = .long
            return AttendanceRecord(date: f2.string(from: d), isoDate: iso, service: "", parish: parish ?? details.parish,
                                    celebrant: details.celebrant, sermon: "The Good Shepherd",
                                    scriptureReference: "John 10:11-16", rounds: [], totalMale: m, totalFemale: f,
                                    notes: "", savedDate: d, offertory: s)
        }
        appState.records = [
            record("2026-11-08", 31, 40, ["10": 4, "5": 3], parish: "Ebenezer"),
            record("2026-11-03", 78, 99, ["20": 4, "10": 3, "1": 12]),
            record("2026-10-27", 74, 92, ["20": 3, "10": 4, "1": 20]),
            record("2026-10-20", 80, 95, ["20": 5, "1": 9]),
            record("2025-11-04", 70, 88, ["20": 4, "1": 15]),
        ]
        appState.countingLocked = args.contains("-mtcLocked")
    }

    /// Turn the screen to landscape when asked.
    static func rotateIfAsked() {
        guard isOn, args.contains("-mtcLandscape") else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
                scene.requestGeometryUpdate(.iOS(interfaceOrientations: .landscapeRight)) { _ in }
            }
        }
    }
}

/// Debug builds only: `-mtcSync`, used by tools/sync-check.sh to drive this app
/// without touching the screen. It does what Documents/do.txt says and keeps
/// writing what it holds to Documents/state.txt.
enum SyncCheck {
    private static var timer: Timer?

    static func startIfAsked(_ appState: AppState) {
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
                case "use sheet": appState.acceptWatchOffertory()
                case "save": appState.saveCurrentRecord()
                default: break
                }
            }
            let line = "\(appState.male) \(appState.female) \(appState.rounds.count) \(appState.grandTotal) \(appState.incomingWatchOffertory?.totalMinor ?? 0) \(appState.records.first?.total ?? 0)"
            try? line.write(to: state, atomically: true, encoding: .utf8)
            let s = WCSession.default
            let link = "active \(s.activationState.rawValue) paired \(s.isPaired) installed \(s.isWatchAppInstalled) reachable \(s.isReachable) got \(s.receivedApplicationContext.keys.sorted()) \(PhoneWatchLink.shared.problem)"
            try? link.write(to: folder.appendingPathComponent("link.txt"), atomically: true, encoding: .utf8)
        }
    }
}
#endif
