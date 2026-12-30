import Foundation
import WatchConnectivity

/// Talks to the iPhone app. Sends the offertory sheet counted on the Watch
/// (delivered when the iPhone app next runs; it asks before using it), and
/// receives the offertory statistics worked out from the iPhone's records.
final class WatchLink: NSObject, WCSessionDelegate, ObservableObject {
    static let shared = WatchLink()
    private weak var appState: WatchAppState?

    /// What happened to the last send, shown under the button.
    @Published var status: String?

    func start(_ appState: WatchAppState) {
        self.appState = appState
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        session.delegate = self
        if session.activationState == .activated {
            receive(session.receivedApplicationContext)
        } else {
            session.activate()
        }
    }

    private func start() {
        if let appState = appState { start(appState) }
    }

    private func receive(_ context: [String: Any]) {
        guard let data = context[OffertoryStatsReport.key] as? Data,
              let report = OffertoryStatsReport.decode(data) else { return }
        DispatchQueue.main.async { [weak self] in self?.appState?.updateStatistics(report) }
    }

    func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        receive(applicationContext)
    }

    /// Hand the sheet over for delivery. False when it couldn't be, with the
    /// reason in `status`.
    @discardableResult
    func send(_ sheet: Offertory) -> Bool {
        guard WCSession.isSupported() else {
            status = "This watch can't talk to the iPhone."
            return false
        }
        let session = WCSession.default
        guard session.activationState == .activated else {
            start()
            status = "Not connected to the iPhone yet. Try again in a moment."
            return false
        }
        guard session.isCompanionAppInstalled else {
            status = "MTC Counter isn't installed on the iPhone."
            return false
        }
        guard let data = OffertoryTransfer.encode(sheet) else {
            status = "Couldn't prepare the sheet to send."
            return false
        }
        guard data.count <= OffertoryTransfer.maxBytes else {
            status = "The signatures are too detailed to send. Clear them and sign again."
            return false
        }
        do {
            try session.updateApplicationContext([
                OffertoryTransfer.sheetKey: data,
                OffertoryTransfer.sentAtKey: Date().timeIntervalSince1970,
            ])
            status = "Sent. It appears on the iPhone when MTC Counter is open."
            return true
        } catch {
            status = "Couldn't send: \(error.localizedDescription)"
            return false
        }
    }

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState,
                 error: Error?) {
        // Statistics the iPhone sent while this app wasn't running.
        if activationState == .activated { receive(session.receivedApplicationContext) }
    }
}
