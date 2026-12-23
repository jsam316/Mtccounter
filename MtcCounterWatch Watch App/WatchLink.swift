import Foundation
import WatchConnectivity

/// Sends the offertory sheet counted on the Watch to the iPhone app. The
/// latest sheet sent is delivered when the iPhone app next runs, and the
/// iPhone asks before using it.
final class WatchLink: NSObject, WCSessionDelegate, ObservableObject {
    static let shared = WatchLink()

    /// What happened to the last send, shown under the button.
    @Published var status: String?

    func start() {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        session.delegate = self
        if session.activationState != .activated { session.activate() }
    }

    func send(_ sheet: Offertory) {
        guard WCSession.isSupported() else {
            status = "This watch can't talk to the iPhone."
            return
        }
        let session = WCSession.default
        guard session.activationState == .activated else {
            start()
            status = "Not connected to the iPhone yet. Try again in a moment."
            return
        }
        guard session.isCompanionAppInstalled else {
            status = "MTC Counter isn't installed on the iPhone."
            return
        }
        guard let data = OffertoryTransfer.encode(sheet) else {
            status = "Couldn't prepare the sheet to send."
            return
        }
        guard data.count <= OffertoryTransfer.maxBytes else {
            status = "The signatures are too detailed to send. Clear them and sign again."
            return
        }
        do {
            try session.updateApplicationContext([
                OffertoryTransfer.sheetKey: data,
                OffertoryTransfer.sentAtKey: Date().timeIntervalSince1970,
            ])
            status = "Sent. It appears on the iPhone when MTC Counter is open."
        } catch {
            status = "Couldn't send: \(error.localizedDescription)"
        }
    }

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState,
                 error: Error?) {}
}
