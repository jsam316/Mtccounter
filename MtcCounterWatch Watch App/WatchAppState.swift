import Foundation
import Combine

class WatchAppState: ObservableObject {
    static let appGroupSuite = "group.com.mtc.counter"

    // Saved on every change, so a count survives the app being closed.
    @Published var male: Int = 0 { didSet { countChanged() } }
    @Published var female: Int = 0 { didSet { countChanged() } }
    @Published var rounds: [Round] = []

    /// The same count in the form shared with the iPhone. `male`, `female` and
    /// `rounds` show it.
    @Published private(set) var sharedCount = SharedCount()
    private var deviceID = ""
    private var showingShared = false

    /// Counting lock: while on, the watch stays on the counter screen and
    /// only the counters and + Round respond, so a brushed screen can't page
    /// away or clear the rounds. Not saved: the app starts unlocked.
    @Published var countingLocked = false

    /// Offertory statistics from the iPhone (the watch keeps no records).
    @Published var offertoryStats: OffertoryStatsReport?

    /// The offertory counting sheet on the watch, saved on every change.
    @Published var offertory: Offertory = Offertory.empty() { didSet { saveOffertory() } }

    var total: Int { male + female }
    var roundMaleTotal: Int { rounds.reduce(0) { $0 + $1.male } }
    var roundFemaleTotal: Int { rounds.reduce(0) { $0 + $1.female } }
    var roundTotal: Int { rounds.reduce(0) { $0 + $1.total } }
    var grandTotal: Int { roundTotal + total }
    var grandMale: Int { roundMaleTotal + male }
    var grandFemale: Int { roundFemaleTotal + female }

    private let defaults: UserDefaults

    init(defaults: UserDefaults? = nil) {
        self.defaults = defaults ?? UserDefaults(suiteName: WatchAppState.appGroupSuite) ?? .standard
        loadData()
    }

    /// Banks the current count as a round. Returns false (and adds nothing)
    /// when nothing has been counted, so there are no empty rounds.
    @discardableResult
    func addRound() -> Bool {
        var count = sharedCount
        guard count.bank() else { return false }
        use(count)
        return true
    }

    /// Removes one round (a miscount) and leaves the others.
    func removeRound(id: UUID) {
        var count = sharedCount
        count.remove([id])
        use(count)
    }

    func clearRounds() {
        var count = sharedCount
        count.clear()
        use(count)
    }

    // MARK: - The count shared with the iPhone

    /// Bring in the other device's copy of the count.
    func receiveCount(_ other: SharedCount) {
        var merged = sharedCount
        merged.merge(other)
        if merged != sharedCount { use(merged) }
    }

    /// A tap on a counter here.
    private func countChanged() {
        guard !showingShared else { return }
        var count = sharedCount
        count.setLive(male: male, female: female, device: deviceID)
        guard count != sharedCount else { return }
        sharedCount = count
        count.save(defaults)
    }

    /// Save a changed count and show it.
    private func use(_ count: SharedCount) {
        sharedCount = count
        count.save(defaults)
        show(count)
    }

    private func show(_ count: SharedCount) {
        showingShared = true
        if male != count.male { male = count.male }
        if female != count.female { female = count.female }
        if rounds != count.rounds { rounds = count.rounds }
        showingShared = false
    }

    // MARK: - Offertory

    /// Empty the sheet (signatures too); the currency stays.
    func clearOffertory() {
        offertory = Offertory.empty(currency: offertory.currency)
    }

    /// Switch the sheet's currency and remember the choice. Counts carry over
    /// only for notes and coins the new currency also has.
    func setOffertoryCurrency(_ code: String) {
        guard OffertoryCurrency.find(code) != nil, code != offertory.currency, !offertory.isReadOnly else { return }
        offertory = offertory.changingCurrency(to: code)
        defaults.set(code, forKey: "mtc_watch_currency")
    }

    // MARK: - Statistics from the iPhone

    func updateStatistics(_ report: OffertoryStatsReport) {
        // Keep the newest report only.
        if let current = offertoryStats, current.generatedAt > report.generatedAt { return }
        offertoryStats = report
        if let data = try? JSONEncoder().encode(report) { defaults.set(data, forKey: "mtc_watch_stats") }
    }

    // MARK: - Signatures (the same rules as the iPhone)

    /// Add a pen stroke to a signature. An empty sheet can't be signed.
    func addSignatureStroke(_ index: Int, _ stroke: [Int]) {
        guard !offertory.isEmpty, offertory.signatures.indices.contains(index),
              offertory.signatures[index].strokes.count < OffertorySignature.maxStrokes,
              stroke.count >= 2 else { return }
        offertory.signatures[index].strokes.append(stroke)
        offertory.signatures[index].normalize()
    }

    func clearSignature(_ index: Int) {
        guard offertory.signatures.indices.contains(index) else { return }
        offertory.signatures[index].strokes = []
    }

    func setSignatureColor(_ index: Int, _ key: String) {
        guard offertory.signatures.indices.contains(index), OffertorySignature.isInk(key) else { return }
        offertory.signatures[index].color = key
    }

    func setSignatureName(_ index: Int, _ name: String) {
        guard offertory.signatures.indices.contains(index) else { return }
        offertory.signatures[index].name = String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(60))
    }

    private func preferredCurrency() -> String {
        if let saved = defaults.string(forKey: "mtc_watch_currency"), OffertoryCurrency.find(saved) != nil { return saved }
        if let local = Locale.current.currency?.identifier, OffertoryCurrency.find(local) != nil { return local }
        return OffertoryCurrency.fallback.code
    }

    private func saveOffertory() {
        if let data = try? JSONEncoder().encode(offertory) {
            defaults.set(data, forKey: "mtc_watch_offertory")
        }
    }

    private func loadData() {
        if let data = defaults.data(forKey: "mtc_watch_stats") {
            offertoryStats = OffertoryStatsReport.decode(data)
        }
        if let data = defaults.data(forKey: "mtc_watch_offertory"),
           let decoded = try? JSONDecoder().decode(Offertory.self, from: data) {
            offertory = decoded
        } else {
            offertory = Offertory.empty(currency: preferredCurrency())
        }
        deviceID = SharedCount.deviceID(defaults)
        sharedCount = SharedCount.load(defaults, device: deviceID, oldMale: "mtc_watch_live_male",
                                       oldFemale: "mtc_watch_live_female", oldRounds: "mtc_rounds")
        show(sharedCount)
    }
}
