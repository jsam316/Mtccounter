import Foundation

// The count in progress, shared by the iPhone and the Apple Watch.
//
// Both apps hold a copy and send each other the whole of it (it is small).
// `merge` combines two copies so that both end up the same whatever the order
// they arrive in, however often, and after any time out of reach: taps made on
// both devices add up, and a count banked or cleared on one is not brought
// back by an older copy from the other.
//
// How: each device only ever changes its own tally. Banking a round or
// clearing doesn't zero anyone's tally, it notes how far each one had got
// (`settled`); the live count is what has been tallied since. Rounds have ids,
// and removed ones are remembered so they stay removed.
//
// Foundation only: the tests in tools/swift-tests compile this file as is.

struct SharedCount: Codable, Equatable {
    struct Tally: Codable, Equatable {
        /// Goes up with every change, so the later of two copies is known.
        var seq = 0
        var male = 0
        var female = 0

        fileprivate func later(_ other: Tally) -> Tally {
            (other.seq, other.male, other.female) > (seq, male, female) ? other : self
        }
    }

    /// Device id → everything tapped on that device.
    private(set) var tallies: [String: Tally] = [:]
    /// Device id → the part of its tally already banked or cleared.
    private(set) var settled: [String: Tally] = [:]
    /// Oldest first.
    private(set) var rounds: [Round] = []
    /// Removed rounds: id → when, in seconds.
    private(set) var removed: [String: Double] = [:]

    static let key = "sharedCount"
    static let maxBytes = 200 * 1024
    /// Removed rounds remembered; the oldest are forgotten.
    static let maxRemoved = 200

    // MARK: The count

    private var rawMale: Int { sum(\.male) }
    private var rawFemale: Int { sum(\.female) }
    private func sum(_ part: KeyPath<Tally, Int>) -> Int {
        tallies.values.reduce(0) { $0 + $1[keyPath: part] } - settled.values.reduce(0) { $0 + $1[keyPath: part] }
    }

    /// Counted since the last round. (Both devices taking off the same last
    /// person while apart would give −1; that shows as 0.)
    var male: Int { max(0, rawMale) }
    var female: Int { max(0, rawFemale) }

    // MARK: Changes made on this device

    mutating func setLive(male: Int, female: Int, device: String) {
        let addMale = max(0, male) - rawMale, addFemale = max(0, female) - rawFemale
        guard addMale != 0 || addFemale != 0 else { return }
        var mine = tallies[device] ?? Tally()
        mine.seq += 1
        mine.male += addMale
        mine.female += addFemale
        tallies[device] = mine
    }

    /// Turn the live count into a round. False when nothing is counted.
    mutating func bank(at now: Date = Date()) -> Bool {
        guard male > 0 || female > 0 else { return false }
        rounds.append(Round(male: male, female: female, timestamp: now))
        sortRounds()
        settled = tallies
        return true
    }

    /// Rounds kept before the count was shared.
    mutating func add(_ old: [Round]) {
        rounds += old.filter { r in !rounds.contains { $0.id == r.id } }
        sortRounds()
    }

    mutating func remove(_ ids: Set<UUID>, at now: Date = Date()) {
        for round in rounds where ids.contains(round.id) {
            removed[round.id.uuidString] = now.timeIntervalSince1970
        }
        tidyRemoved()
    }

    /// Everything back to zero, for the next service.
    mutating func clear(at now: Date = Date()) {
        remove(Set(rounds.map { $0.id }), at: now)
        settled = tallies
    }

    // MARK: Combining with the other device's copy

    mutating func merge(_ other: SharedCount) {
        tallies.merge(other.tallies) { $0.later($1) }
        settled.merge(other.settled) { $0.later($1) }
        removed.merge(other.removed) { max($0, $1) }
        add(other.rounds)
        tidyRemoved()
    }

    private mutating func sortRounds() {
        rounds.sort { ($0.timestamp, $0.id.uuidString) < ($1.timestamp, $1.id.uuidString) }
    }

    private mutating func tidyRemoved() {
        rounds.removeAll { removed[$0.id.uuidString] != nil }
        guard removed.count > SharedCount.maxRemoved else { return }
        // The same ones are kept on both devices, or they would trade them for ever.
        let newest = removed.sorted { ($0.value, $0.key) > ($1.value, $1.key) }.prefix(SharedCount.maxRemoved)
        removed = Dictionary(uniqueKeysWithValues: newest.map { ($0.key, $0.value) })
    }

    // MARK: Sending and saving

    func encoded() -> Data? { try? JSONEncoder().encode(self) }

    static func decode(_ data: Data) -> SharedCount? {
        guard data.count <= maxBytes else { return nil }
        return try? JSONDecoder().decode(SharedCount.self, from: data)
    }

    private static let savedKey = "mtc_shared_count"
    private static let deviceKey = "mtc_device_id"

    /// This device's name in the tallies, made up once.
    static func deviceID(_ defaults: UserDefaults) -> String {
        if let id = defaults.string(forKey: deviceKey), !id.isEmpty { return id }
        let id = String(UUID().uuidString.prefix(13))
        defaults.set(id, forKey: deviceKey)
        return id
    }

    func save(_ defaults: UserDefaults) {
        if let data = encoded() { defaults.set(data, forKey: SharedCount.savedKey) }
    }

    /// The saved count, or the one an earlier version of the app kept under
    /// these keys.
    static func load(_ defaults: UserDefaults, device: String,
                     oldMale: String, oldFemale: String, oldRounds: String) -> SharedCount {
        if let data = defaults.data(forKey: savedKey),
           let saved = try? JSONDecoder().decode(SharedCount.self, from: data) { return saved }
        var count = SharedCount()
        count.setLive(male: defaults.integer(forKey: oldMale), female: defaults.integer(forKey: oldFemale), device: device)
        if let data = defaults.data(forKey: oldRounds),
           let rounds = try? JSONDecoder().decode([Round].self, from: data) { count.add(rounds) }
        count.save(defaults)
        for key in [oldMale, oldFemale, oldRounds] { defaults.removeObject(forKey: key) }
        return count
    }
}
