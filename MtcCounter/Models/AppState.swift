import SwiftUI
import Combine

class AppState: ObservableObject {
    static let appGroupSuite = "group.com.mtc.counter"

    // Live counts are saved on every change, so an in-progress count
    // survives the app being closed or killed mid-service.
    @Published var male: Int = 0 { didSet { countChanged() } }
    @Published var female: Int = 0 { didSet { countChanged() } }
    @Published var rounds: [Round] = []

    /// The same count in the form shared with the Watch. `male`, `female` and
    /// `rounds` show it.
    @Published private(set) var sharedCount = SharedCount()
    private var deviceID = ""
    private var showingShared = false
    @Published var records: [AttendanceRecord] = [] { didSet { datedRecords = records.map(DatedRecord.init) } }
    /// The same records with their dates worked out, for the statistics.
    private(set) var datedRecords: [DatedRecord] = []
    @Published var celebrants: [String] = []
    @Published var parishes: [String] = []

    /// Details of the service being recorded. Entered before counting, saved
    /// on every change, and stored with the record when the service is saved.
    @Published var details = ServiceDetails() { didSet { if details != oldValue { saveDetails() } } }

    /// The offertory counting sheet for the service in progress. Saved on
    /// every change, and stored with the record when the service is saved.
    @Published var offertory: Offertory = Offertory.empty() { didSet { saveOffertory() } }

    /// Counting lock: while on, only the counters and rounds respond, so a
    /// phone held in the hand or pocket can't hit Save, the tabs or the
    /// service details by accident. Not saved: the app starts unlocked.
    @Published var countingLocked = false

    /// An offertory sheet sent from the Apple Watch, waiting for the user to
    /// use it or ignore it.
    @Published var incomingWatchOffertory: Offertory?
    private var incomingWatchSentAt: Double = 0

    /// The app's language (Settings), remembered between launches.
    @Published var language: AppLanguage = .english {
        didSet {
            AppLanguage.current = language
            defaults.set(language.rawValue, forKey: "mtc_language")
        }
    }

    /// Parish and celebrant last used, offered again for the next service.
    @Published var lastParish: String = ""
    @Published var lastCelebrant: String = ""

    var total: Int { male + female }
    var roundMaleTotal: Int { rounds.reduce(0) { $0 + $1.male } }
    var roundFemaleTotal: Int { rounds.reduce(0) { $0 + $1.female } }
    var roundTotal: Int { rounds.reduce(0) { $0 + $1.total } }
    var grandMale: Int { roundMaleTotal + male }
    var grandFemale: Int { roundFemaleTotal + female }
    var grandTotal: Int { grandMale + grandFemale }

    private let defaults: UserDefaults

    init(defaults: UserDefaults? = nil) {
        self.defaults = defaults ?? UserDefaults(suiteName: AppState.appGroupSuite) ?? .standard
        loadData()
    }

    // MARK: - Round Management

    func addRound() {
        var count = sharedCount
        guard count.bank() else { return } // nothing counted: no empty round
        use(count)
    }

    func removeRound(at offsets: IndexSet) {
        removeRounds(Set(offsets.map { rounds[$0].id }))
    }

    /// Remove one round (a miscount) and keep the others.
    func removeRound(id: UUID) { removeRounds([id]) }

    private func removeRounds(_ ids: Set<UUID>) {
        var count = sharedCount
        count.remove(ids)
        use(count)
    }

    func clearRounds() {
        var count = sharedCount
        count.clear()
        use(count)
    }

    // MARK: - The count shared with the Watch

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

    // MARK: - Record Management

    func saveRecord(date: String, isoDate: String = "", service: String = "", parish: String, celebrant: String,
                    coCelebrants: String, sermon: String, scripture: String, notes: String) {
        let record = AttendanceRecord(
            date: date.isEmpty ? formattedToday() : date,
            isoDate: isoDate,
            service: service.trimmingCharacters(in: .whitespaces),
            parish: parish,
            celebrant: celebrant,
            coCelebrants: coCelebrants,
            sermon: sermon,
            scriptureReference: scripture,
            rounds: rounds,
            totalMale: grandMale,
            totalFemale: grandFemale,
            notes: notes,
            savedDate: Date(),
            offertory: offertory.isEmpty ? nil : offertory
        )
        records.insert(record, at: 0)
        clearRounds()
        clearOffertory()
        saveRecords()
        rememberLastDetails(parish: parish, celebrant: celebrant)
    }

    /// Save the service in progress using the details entered beforehand,
    /// then start fresh details for the next service.
    func saveCurrentRecord() {
        let d = details
        saveRecord(date: d.displayDate, isoDate: d.isoDate, service: d.service, parish: d.parish,
                   celebrant: d.celebrant, coCelebrants: d.coCelebrants(fromList: !celebrants.isEmpty),
                   sermon: d.sermon, scripture: d.scriptureString, notes: d.notes)
        details = d.nextService()
        prepareDetails()
    }

    /// True while a service is being recorded (something counted).
    var serviceInProgress: Bool {
        male > 0 || female > 0 || !rounds.isEmpty || !offertory.isEmpty
    }

    /// Get the details ready to use: offer the parish and celebrant used
    /// last (if still listed).
    func prepareDetails() {
        var d = details
        if d.parish.isEmpty, parishes.contains(lastParish) { d.parish = lastParish }
        if d.celebrant.isEmpty, celebrants.contains(lastCelebrant) { d.celebrant = lastCelebrant }
        if d != details { details = d }
    }

    func rememberLastDetails(parish: String, celebrant: String) {
        if !parish.isEmpty { lastParish = parish }
        if !celebrant.isEmpty { lastCelebrant = celebrant }
        defaults.set(lastParish, forKey: "mtc_last_parish")
        defaults.set(lastCelebrant, forKey: "mtc_last_celebrant")
    }

    /// Removes every record and saves that (the list used to be emptied
    /// without saving, so the records came back on the next launch).
    func clearAllRecords() {
        records.removeAll()
        saveRecords()
    }

    func deleteRecord(id: UUID) {
        records.removeAll { $0.id == id }
        saveRecords()
    }

    // MARK: - Offertory

    /// Church name printed on the offertory sheet: the parish used last, or
    /// the only saved parish.
    var offertoryChurchName: String {
        if !details.parish.isEmpty { return details.parish }
        if !lastParish.isEmpty { return lastParish }
        return parishes.count == 1 ? parishes[0] : ""
    }

    // MARK: - Offertory from the Watch

    /// A sheet arrived from the Watch. Each sheet is offered once.
    func receiveWatchOffertory(_ data: Data, sentAt: Double) {
        guard sentAt > defaults.double(forKey: "mtc_watch_sheet_handled") else { return }
        guard let sheet = OffertoryTransfer.decode(data) else {
            defaults.set(sentAt, forKey: "mtc_watch_sheet_handled")
            return
        }
        incomingWatchSentAt = sentAt
        incomingWatchOffertory = sheet
    }

    /// Use the Watch's counts on this phone's sheet (not if it is signed).
    func acceptWatchOffertory() {
        if let incoming = incomingWatchOffertory, let adopted = offertory.adopting(incoming) {
            offertory = adopted
            defaults.set(offertory.currency, forKey: "mtc_currency")
        }
        finishWatchOffertory()
    }

    func ignoreWatchOffertory() { finishWatchOffertory() }

    private func finishWatchOffertory() {
        defaults.set(incomingWatchSentAt, forKey: "mtc_watch_sheet_handled")
        incomingWatchOffertory = nil
    }

    /// An empty sheet for the next service; the currency and venue stay.
    func clearOffertory() {
        offertory = Offertory.empty(currency: offertory.currency, venue: offertory.venue)
    }

    /// Switch the sheet's currency and remember the choice. Counts carry over
    /// only for notes and coins the new currency also has.
    func setOffertoryCurrency(_ code: String) {
        guard OffertoryCurrency.find(code) != nil, code != offertory.currency, !offertory.isReadOnly else { return }
        offertory = offertory.changingCurrency(to: code)
        defaults.set(code, forKey: "mtc_currency")
    }

    /// The currency to start with: the last one chosen, else the phone's
    /// region, else Kuwaiti Dinar (the church's form).
    private func preferredCurrency() -> String {
        if let saved = defaults.string(forKey: "mtc_currency"), OffertoryCurrency.find(saved) != nil { return saved }
        if let local = Locale.current.currency?.identifier, OffertoryCurrency.find(local) != nil { return local }
        return OffertoryCurrency.fallback.code
    }

    private func saveDetails() {
        if let data = try? JSONEncoder().encode(details) {
            defaults.set(data, forKey: "mtc_service_details")
        }
    }

    private func saveOffertory() {
        if let data = try? JSONEncoder().encode(offertory) {
            defaults.set(data, forKey: "mtc_offertory")
        }
    }

    // MARK: - Celebrant Management

    func addCelebrant(_ name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, !celebrants.contains(trimmed) else { return }
        celebrants.append(trimmed)
        celebrants.sort()
        saveCelebrants()
    }

    func deleteCelebrant(_ name: String) {
        celebrants.removeAll { $0 == name }
        saveCelebrants()
        // Don't leave a deleted name selected in the service details.
        if details.celebrant == name { details.celebrant = "" }
        details.selectedCoCelebrants.removeAll { $0 == name }
    }

    // MARK: - Parish Management

    func addParish(_ name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, !parishes.contains(trimmed) else { return }
        parishes.append(trimmed)
        parishes.sort()
        saveParishes()
    }

    func deleteParish(_ name: String) {
        parishes.removeAll { $0 == name }
        saveParishes()
        if details.parish == name { details.parish = "" }
    }

    // MARK: - Persistence

    private func saveRecords() {
        if let data = try? JSONEncoder().encode(records) {
            defaults.set(data, forKey: "mtc_records")
        }
    }

    private func saveCelebrants() {
        if let data = try? JSONEncoder().encode(celebrants) {
            defaults.set(data, forKey: "mtc_celebrants")
        }
    }

    private func saveParishes() {
        if let data = try? JSONEncoder().encode(parishes) {
            defaults.set(data, forKey: "mtc_parishes")
        }
    }

    private func loadData() {
        language = AppLanguage(rawValue: defaults.string(forKey: "mtc_language") ?? "") ?? .english
        #if DEBUG
        if ScreenshotMode.isOn { language = ScreenshotMode.language }
        #endif
        if let data = defaults.data(forKey: "mtc_records"),
           let decoded = try? JSONDecoder().decode([AttendanceRecord].self, from: data) {
            records = decoded
        }
        if let data = defaults.data(forKey: "mtc_celebrants"),
           let decoded = try? JSONDecoder().decode([String].self, from: data) {
            celebrants = decoded
        }
        if let data = defaults.data(forKey: "mtc_parishes"),
           let decoded = try? JSONDecoder().decode([String].self, from: data) {
            parishes = decoded
        }
        if let data = defaults.data(forKey: "mtc_offertory"),
           let decoded = try? JSONDecoder().decode(Offertory.self, from: data) {
            offertory = decoded
        } else {
            offertory = Offertory.empty(currency: preferredCurrency())
        }
        deviceID = SharedCount.deviceID(defaults)
        sharedCount = SharedCount.load(defaults, device: deviceID, oldMale: "mtc_live_male",
                                       oldFemale: "mtc_live_female", oldRounds: "mtc_rounds")
        show(sharedCount)
        lastParish = defaults.string(forKey: "mtc_last_parish") ?? ""
        lastCelebrant = defaults.string(forKey: "mtc_last_celebrant") ?? ""

        // Service details: carry on a service that is in progress; otherwise
        // start from today with the usual parish and celebrant.
        var saved = ServiceDetails()
        if let data = defaults.data(forKey: "mtc_service_details"),
           let decoded = try? JSONDecoder().decode(ServiceDetails.self, from: data) {
            saved = decoded
        }
        if !serviceInProgress && !Calendar.current.isDateInToday(saved.serviceDate) {
            saved = saved.nextService()
        }
        details = saved
        prepareDetails()
    }

    // MARK: - Backup (web app format)

    /// JSON backup in the web app's format.
    func exportBackup() throws -> Data {
        try BackupCodec.encode(records: records, celebrants: celebrants, parishes: parishes)
    }

    /// Merges a backup file (from this app or the web app). Returns how many
    /// records were added or replaced.
    @discardableResult
    func importBackup(_ data: Data) throws -> Int {
        let backup = try BackupCodec.decode(data)
        let merged = BackupCodec.merge(local: records, localCelebrants: celebrants,
                                       localParishes: parishes, backup: backup)
        records = merged.records
        celebrants = merged.celebrants
        parishes = merged.parishes
        saveRecords()
        saveCelebrants()
        saveParishes()
        return merged.changed
    }

    // MARK: - Helpers

    private func formattedToday() -> String {
        let f = DateFormatter()
        f.dateStyle = .long
        return f.string(from: Date())
    }

    // MARK: - Export

    func exportCSV() -> String {
        let columns = OffertoryColumn.allCases
        var csv = "Date,Service,Parish,Celebrant,Co-Celebrants,Sermon,Scripture,Male,Female,Total,Rounds,Notes,"
            + "Offertory Currency," + columns.map { "Offertory: \($0.title)" }.joined(separator: ",") + ",Offertory Total\n"
        for record in records {
            // Text cells are guarded so a spreadsheet can't run them as formulas.
            let text: [String] = [
                record.date, record.service, record.parish, record.celebrant, record.coCelebrants,
                record.sermon, record.scriptureReference
            ].map { BackupCodec.csvCell($0) }
            let numbers: [String] = ["\(record.totalMale)", "\(record.totalFemale)", "\(record.total)", "\(record.rounds.count)"]
            var money: [String] = [""] + columns.map { _ in "" } + [""]
            if let sheet = record.offertory {
                let info = sheet.currencyInfo
                money = [info.code] + columns.map { OffertoryMoney.decimal(sheet.total(of: $0), info) }
                    + [OffertoryMoney.decimal(sheet.totalMinor, info)]
            }
            let cells: [String] = text + numbers + [BackupCodec.csvCell(record.notes)] + money
            csv += cells.joined(separator: ",") + "\n"
        }
        return csv
    }
}
