import Foundation
import Combine
import WatchConnectivity

/// Talks to the iPhone app. Keeps the count in progress the same on both
/// (SharedCount), sends the offertory sheet counted on the Watch
/// (delivered when the iPhone app next runs; it asks before using it), and
/// receives the offertory statistics worked out from the iPhone's records.
final class WatchLink: NSObject, WCSessionDelegate, ObservableObject {
    static let shared = WatchLink()
    private var appState: WatchAppState?
    private var countWatcher: AnyCancellable?
    /// The iPhone's latest copy of the count, so it isn't sent back to it.
    private var phoneCount: SharedCount?
    private var retrying = false
    /// Why the last send failed, for tools/sync-check.sh.
    private(set) var problem = ""

    /// What happened to the last send, shown under the button.
    @Published var status: String?

    func start(_ appState: WatchAppState) {
        self.appState = appState
        guard WCSession.isSupported() else { return }
        // The count, as it changes; quick taps go together.
        countWatcher = appState.$sharedCount
            .removeDuplicates()
            .throttle(for: .seconds(0.2), scheduler: RunLoop.main, latest: true)
            .sink { [weak self] in if $0 != self?.phoneCount { self?.sendCount($0) } }
        let session = WCSession.default
        session.delegate = self
        session.activate()
    }

    // MARK: The count

    /// Send the count again, in case the last one didn't get through.
    func sendCount() {
        if let count = appState?.sharedCount { sendCount(count) }
    }

    private func sendCount(_ count: SharedCount) {
        guard let data = count.encoded() else { return }
        let session = WCSession.default
        guard session.activationState == .activated else { return }
        do {
            try leave([SharedCount.key: data])
            problem = ""
        } catch { problem = "context: \(error)" }
    }

    /// Leave the latest for the iPhone to find when it next runs and, when it
    /// is in reach, also hand it over at once (which opens the app there in
    /// the background). It answers with its own count and statistics.
    private func leave(_ items: [String: Any]) throws {
        let session = WCSession.default
        // The context is replaced as a whole: keep what else is in it.
        defer { ask(items) }
        try session.updateApplicationContext(session.applicationContext.merging(items) { $1 })
    }

    private func ask(_ items: [String: Any]) {
        let session = WCSession.default
        guard session.isReachable else { return }
        session.sendMessage(items, replyHandler: { [weak self] in self?.receive($0) }, errorHandler: { [weak self] error in
            DispatchQueue.main.async {
                self?.problem = "message: \(error)"
                self?.tryAgain()
            }
        })
    }

    /// A message didn't get through: while this app stays open, try again
    /// until the iPhone has the same count.
    private func tryAgain() {
        guard !retrying else { return }
        retrying = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 5) { [weak self] in
            guard let self = self else { return }
            self.retrying = false
            if self.appState?.sharedCount != self.phoneCount { self.sendCount() }
        }
    }

    private func receive(_ items: [String: Any]) {
        let report = (items[OffertoryStatsReport.key] as? Data).flatMap(OffertoryStatsReport.decode)
        let count = (items[SharedCount.key] as? Data).flatMap(SharedCount.decode)
        DispatchQueue.main.async { [weak self] in
            guard let self = self, let appState = self.appState else { return }
            if let report = report { appState.updateStatistics(report) }
            if let count = count {
                self.phoneCount = count
                appState.receiveCount(count)
            }
        }
    }

    func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        receive(applicationContext)
    }

    func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        receive(message)
    }

    func sessionReachabilityDidChange(_ session: WCSession) {
        guard session.isReachable else { return }
        DispatchQueue.main.async { [weak self] in self?.sendCount() }
    }

    // MARK: The offertory sheet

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
            session.activate()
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
        guard data.count <= OffertoryTransfer.maxSendBytes else {
            status = "The signatures are too detailed to send. Clear them and sign again."
            return false
        }
        do {
            try leave([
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
        guard activationState == .activated else { return }
        // What the iPhone sent while this app wasn't running.
        receive(session.receivedApplicationContext)
        DispatchQueue.main.async { [weak self] in self?.sendCount() }
    }
}
