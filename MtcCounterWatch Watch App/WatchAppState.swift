import Foundation
import Combine

class WatchAppState: ObservableObject {
    static let appGroupSuite = "group.com.mtc.counter"

    // Saved on every change, so a count survives the app being closed.
    @Published var male: Int = 0 { didSet { saveLiveCounts() } }
    @Published var female: Int = 0 { didSet { saveLiveCounts() } }
    @Published var rounds: [Round] = []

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
        guard male > 0 || female > 0 else { return false }
        let round = Round(male: male, female: female, timestamp: Date())
        rounds.append(round)
        male = 0
        female = 0
        saveRounds()
        return true
    }

    /// Removes one round (a miscount) and leaves the others.
    func removeRound(id: UUID) {
        rounds.removeAll { $0.id == id }
        saveRounds()
    }

    func clearRounds() {
        rounds.removeAll()
        male = 0
        female = 0
        saveRounds()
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

    private func saveLiveCounts() {
        defaults.set(male, forKey: "mtc_watch_live_male")
        defaults.set(female, forKey: "mtc_watch_live_female")
    }

    private func saveRounds() {
        if let data = try? JSONEncoder().encode(rounds) {
            defaults.set(data, forKey: "mtc_rounds")
        }
    }

    private func loadData() {
        if let data = defaults.data(forKey: "mtc_rounds"),
           let decoded = try? JSONDecoder().decode([Round].self, from: data) {
            rounds = decoded
        }
        if let data = defaults.data(forKey: "mtc_watch_stats") {
            offertoryStats = OffertoryStatsReport.decode(data)
        }
        if let data = defaults.data(forKey: "mtc_watch_offertory"),
           let decoded = try? JSONDecoder().decode(Offertory.self, from: data) {
            offertory = decoded
        } else {
            offertory = Offertory.empty(currency: preferredCurrency())
        }
        // Read both before setting either: setting one saves both.
        let savedMale = max(0, defaults.integer(forKey: "mtc_watch_live_male"))
        let savedFemale = max(0, defaults.integer(forKey: "mtc_watch_live_female"))
        male = savedMale
        female = savedFemale
    }
}
