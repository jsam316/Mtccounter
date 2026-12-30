import Foundation
import Combine
import UIKit
import WatchConnectivity

/// Talks to the Apple Watch app. Receives the offertory sheet counted on the
/// watch (the app then asks before using it), and sends the watch the
/// offertory statistics worked out from this phone's saved records.
final class PhoneWatchLink: NSObject, WCSessionDelegate {
    static let shared = PhoneWatchLink()
    private weak var appState: AppState?
    private var recordsWatcher: AnyCancellable?
    private var openWatcher: AnyCancellable?

    func start(_ appState: AppState) {
        self.appState = appState
        guard WCSession.isSupported() else { return }
        // Send fresh statistics whenever the saved records change.
        recordsWatcher = appState.$records
            .debounce(for: .seconds(1), scheduler: RunLoop.main)
            .sink { [weak self] _ in self?.sendStatistics() }
        // And when the app is opened again, so "this month" is the current one.
        openWatcher = NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)
            .sink { [weak self] _ in self?.sendStatistics() }
        let session = WCSession.default
        session.delegate = self
        if session.activationState == .activated {
            handle(session.receivedApplicationContext)
        } else {
            session.activate()
        }
    }

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState,
                 error: Error?) {
        guard activationState == .activated else { return }
        // A sheet sent while this app wasn't running is waiting here.
        handle(session.receivedApplicationContext)
        DispatchQueue.main.async { [weak self] in self?.sendStatistics() }
    }

    /// Send the watch the offertory statistics from this phone's records.
    /// Only the latest report is kept, and it arrives when the watch app runs.
    func sendStatistics() {
        guard WCSession.isSupported(), let appState = appState else { return }
        let session = WCSession.default
        guard session.activationState == .activated, session.isPaired, session.isWatchAppInstalled else { return }
        let services = appState.records.compactMap { record -> (isoDate: String, sheet: Offertory)? in
            guard let sheet = record.offertory, let iso = record.resolvedISODate else { return nil }
            return (isoDate: iso, sheet: sheet)
        }
        let report = OffertoryStatsReport.make(from: services)
        guard let data = try? JSONEncoder().encode(report) else { return }
        try? session.updateApplicationContext([OffertoryStatsReport.key: data])
    }

    /// The watch app was just installed, or a watch paired, while this app was
    /// already running: nothing could be sent before now.
    func sessionWatchStateDidChange(_ session: WCSession) {
        DispatchQueue.main.async { [weak self] in self?.sendStatistics() }
    }

    func sessionDidBecomeInactive(_ session: WCSession) {}

    func sessionDidDeactivate(_ session: WCSession) {
        // Switching to another paired watch: start listening to it.
        session.activate()
    }

    func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        handle(applicationContext)
    }

    private func handle(_ context: [String: Any]) {
        guard let data = context[OffertoryTransfer.sheetKey] as? Data,
              let sentAt = context[OffertoryTransfer.sentAtKey] as? Double else { return }
        DispatchQueue.main.async { [weak self] in
            self?.appState?.receiveWatchOffertory(data, sentAt: sentAt)
        }
    }
}
