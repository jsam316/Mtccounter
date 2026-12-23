import Foundation
import WatchConnectivity

/// Receives the offertory sheet counted on the Apple Watch. The latest sheet
/// sent arrives when this app runs; the app then asks before using it.
final class PhoneWatchLink: NSObject, WCSessionDelegate {
    static let shared = PhoneWatchLink()
    private weak var appState: AppState?

    func start(_ appState: AppState) {
        self.appState = appState
        guard WCSession.isSupported() else { return }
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
        // A sheet sent while this app wasn't running is waiting here.
        if activationState == .activated { handle(session.receivedApplicationContext) }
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
