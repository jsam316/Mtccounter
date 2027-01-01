import Foundation
import Combine
import UIKit
import WatchConnectivity

/// Talks to the Apple Watch app. Keeps the count in progress the same on both
/// (SharedCount), receives the offertory sheet counted on the watch (the app
/// then asks before using it), and sends the watch the offertory statistics
/// worked out from this phone's saved records.
final class PhoneWatchLink: NSObject, WCSessionDelegate {
    static let shared = PhoneWatchLink()
    private var appState: AppState?
    private var watchers: Set<AnyCancellable> = []
    /// The watch's latest copy of the count, so it isn't sent back to it.
    private var watchCount: SharedCount?
    /// Why the last send failed, for tools/sync-check.sh.
    private(set) var problem = ""

    func start(_ appState: AppState) {
        self.appState = appState
        guard WCSession.isSupported() else { return }
        // Send fresh statistics whenever the saved records change.
        appState.$records
            .debounce(for: .seconds(1), scheduler: RunLoop.main)
            .sink { [weak self] _ in self?.sendStatistics() }
            .store(in: &watchers)
        // The count, as it changes; quick taps go together.
        appState.$sharedCount
            .removeDuplicates()
            .throttle(for: .seconds(0.2), scheduler: RunLoop.main, latest: true)
            .sink { [weak self] in if $0 != self?.watchCount { self?.sendCount($0) } }
            .store(in: &watchers)
        // And when the app is opened again, so "this month" is the current one.
        NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)
            .sink { [weak self] _ in self?.sendAll() }
            .store(in: &watchers)
        let session = WCSession.default
        session.delegate = self
        session.activate()
    }

    // MARK: Sending

    private func sendAll() {
        sendStatistics()
        if let count = appState?.sharedCount { sendCount(count) }
    }

    /// Send the watch the offertory statistics from this phone's records.
    func sendStatistics() { send(statistics()) }

    private func statistics() -> [String: Any] {
        guard let appState = appState else { return [:] }
        let services = appState.records.compactMap { record -> (isoDate: String, sheet: Offertory)? in
            guard let sheet = record.offertory, let iso = record.resolvedISODate else { return nil }
            return (isoDate: iso, sheet: sheet)
        }
        let report = OffertoryStatsReport.make(from: services)
        guard let data = try? JSONEncoder().encode(report) else { return [:] }
        return [OffertoryStatsReport.key: data]
    }

    private func sendCount(_ count: SharedCount) {
        guard let data = count.encoded() else { return }
        send([SharedCount.key: data])
    }

    /// Leave the latest for the watch to find when it next runs and, when it
    /// is running now, also hand it over at once.
    private func send(_ items: [String: Any]) {
        let session = WCSession.default
        guard session.activationState == .activated, !items.isEmpty else { return }
        // Without a watch, or the app on it, this fails and nothing is lost:
        // it is sent again when that changes, and when the watch app asks.
        do {
            // The context is replaced as a whole: keep what else is in it.
            try session.updateApplicationContext(session.applicationContext.merging(items) { $1 })
            problem = ""
        } catch { problem = "context: \(error)" }
        guard session.isReachable else { return }
        session.sendMessage(items, replyHandler: nil, errorHandler: { [weak self] error in
            DispatchQueue.main.async { self?.problem = "message: \(error)" }
        })
    }

    // MARK: Receiving

    private func handle(_ items: [String: Any], then finish: (() -> Void)? = nil) {
        let count = (items[SharedCount.key] as? Data).flatMap(SharedCount.decode)
        let sheet = items[OffertoryTransfer.sheetKey] as? Data
        let sentAt = items[OffertoryTransfer.sentAtKey] as? Double
        DispatchQueue.main.async { [weak self] in
            guard let self = self, let appState = self.appState else { return }
            if let count = count {
                self.watchCount = count
                appState.receiveCount(count)
            }
            if let sheet = sheet, let sentAt = sentAt { appState.receiveWatchOffertory(sheet, sentAt: sentAt) }
            finish?()
        }
    }

    func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        handle(applicationContext)
    }

    func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        handle(message)
    }

    /// The watch wants an answer: the count with its own included, and the
    /// statistics. This is how a watch app just opened gets up to date.
    func session(_ session: WCSession, didReceiveMessage message: [String: Any],
                 replyHandler: @escaping ([String: Any]) -> Void) {
        handle(message) { [weak self] in
            var answer = self?.statistics() ?? [:]
            if let count = self?.appState?.sharedCount.encoded() { answer[SharedCount.key] = count }
            replyHandler(answer)
        }
    }

    // MARK: Connection

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState,
                 error: Error?) {
        guard activationState == .activated else { return }
        // What the watch sent while this app wasn't running is waiting here.
        handle(session.receivedApplicationContext)
        DispatchQueue.main.async { [weak self] in self?.sendAll() }
    }

    /// The watch app was just installed, or a watch paired, while this app was
    /// already running: nothing could be sent before now.
    func sessionWatchStateDidChange(_ session: WCSession) {
        DispatchQueue.main.async { [weak self] in self?.sendAll() }
    }

    func sessionReachabilityDidChange(_ session: WCSession) {
        guard session.isReachable else { return }
        DispatchQueue.main.async { [weak self] in self?.sendAll() }
    }

    func sessionDidBecomeInactive(_ session: WCSession) {}

    func sessionDidDeactivate(_ session: WCSession) {
        // Switching to another paired watch: start listening to it. It hasn't
        // seen this count yet.
        DispatchQueue.main.async { [weak self] in
            self?.watchCount = nil
            session.activate()
        }
    }
}
