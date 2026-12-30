import Foundation

// Statistics for a period (a month, a year or all time) and a parish, and how
// they compare with earlier periods. Same rules as the web app (src/stats.js).
//
// Foundation only: the tests in tools/swift-tests compile this file as is.

// MARK: - Period

enum StatisticsPeriod: Equatable {
    case month(year: Int, month: Int)
    case year(Int)
    case all

    enum Kind: String, CaseIterable { case month, year, all }

    /// An earlier period to compare with.
    struct Comparison: Equatable {
        enum Kind { case previous, lastYear }
        var kind: Kind
        var period: StatisticsPeriod
    }

    /// The period of this kind containing `date`.
    static func current(_ kind: Kind, date: Date = Date(), timeZone: TimeZone = .current) -> StatisticsPeriod {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let c = calendar.dateComponents([.year, .month], from: date)
        switch kind {
        case .month: return .month(year: c.year ?? 2026, month: c.month ?? 1)
        case .year: return .year(c.year ?? 2026)
        case .all: return .all
        }
    }

    var kind: Kind {
        switch self {
        case .month: return .month
        case .year: return .year
        case .all: return .all
        }
    }

    /// What dates in the period start with: "2026-11", "2026", or "" for all.
    var prefix: String {
        switch self {
        case let .month(year, month): return String(format: "%04d-%02d", year, month)
        case let .year(year): return String(format: "%04d", year)
        case .all: return ""
        }
    }

    /// The period `delta` months or years later (earlier when negative).
    func shifted(by delta: Int) -> StatisticsPeriod {
        switch self {
        case let .month(year, month):
            let index = year * 12 + (month - 1) + delta
            return .month(year: index / 12, month: index % 12 + 1)
        case let .year(year): return .year(year + delta)
        case .all: return .all
        }
    }

    /// The previous month and the same month last year, or the previous year.
    /// Nothing for all time.
    var comparisons: [Comparison] {
        switch self {
        case .month: return [Comparison(kind: .previous, period: shifted(by: -1)),
                             Comparison(kind: .lastYear, period: shifted(by: -12))]
        case .year: return [Comparison(kind: .previous, period: shifted(by: -1))]
        case .all: return []
        }
    }

    /// "November 2026", "2026" or "All time".
    func label(locale: Locale = .current) -> String { label(template: "MMMMyyyy", locale: locale) }

    fileprivate func label(template: String, locale: Locale) -> String {
        switch self {
        case let .month(year, month):
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
            guard let date = calendar.date(from: DateComponents(year: year, month: month, day: 1)) else { return prefix }
            let f = DateFormatter()
            f.locale = locale
            f.calendar = calendar
            f.timeZone = calendar.timeZone
            f.setLocalizedDateFormatFromTemplate(template)
            return f.string(from: date)
        case let .year(year): return String(year)
        case .all: return "All time"
        }
    }
}

extension StatisticsPeriod.Comparison {
    /// Short label: "Oct" (previous month), "Nov 2025" (last year), "2025".
    func label(locale: Locale = .current) -> String {
        period.label(template: kind == .previous ? "MMM" : "MMMyyyy", locale: locale)
    }
}

// MARK: - Records

/// A saved record with its date worked out once: reading an older record's
/// display date is slow, and statistics look at every record several times.
struct DatedRecord {
    /// "2026-11-10"; empty when an old record's date can't be read. Such a
    /// record counts only towards all time.
    let isoDate: String
    let record: AttendanceRecord

    init(_ record: AttendanceRecord) {
        self.record = record
        isoDate = record.resolvedISODate ?? ""
    }
}

// MARK: - Figures

struct AttendanceSummary {
    var services = 0
    var male = 0
    var female = 0
    var highest: DatedRecord?
    var lowest: DatedRecord?

    var total: Int { male + female }
    var average: Int { Statistics.average(total, services) }
    var averageMale: Int { Statistics.average(male, services) }
    var averageFemale: Int { Statistics.average(female, services) }

    /// `records` oldest first: of equal services, the earliest is the highest or lowest.
    init(_ records: [DatedRecord]) {
        for r in records {
            services += 1
            male += r.record.totalMale
            female += r.record.totalFemale
            if highest.map({ r.record.total > $0.record.total }) ?? true { highest = r }
            if lowest.map({ r.record.total < $0.record.total }) ?? true { lowest = r }
        }
    }
}

extension OffertorySummary {
    /// Whole-percent share of the total.
    func share(of column: OffertoryColumn) -> Int {
        total > 0 ? Int((Double(columns[column] ?? 0) / Double(total) * 100).rounded()) : 0
    }
}

/// Everything the statistics screen shows for one period and parish.
struct Statistics {
    /// Change in the average per service since an earlier period.
    struct Change: Equatable {
        var comparison: StatisticsPeriod.Comparison
        var percent: Int
    }

    struct OffertoryFigures {
        var summary: OffertorySummary
        /// ISO dates of the highest and lowest offertory.
        var highestDate: String
        var lowestDate: String
        var changes: [Change]
    }

    var attendance: AttendanceSummary
    var attendanceChanges: [Change]
    /// Currencies used in the period, most used first.
    var currencies: [String]
    /// Figures for one currency; nil when no offertory was counted.
    var offertory: OffertoryFigures?

    /// `currency` is the one to show when the period has it; otherwise the
    /// most used. Amounts in different currencies are never added together.
    init(_ all: [DatedRecord], period: StatisticsPeriod, parish: String = "", currency: String = "") {
        let records = Statistics.filter(all, period: period, parish: parish)
        let earlier = period.comparisons.map { c in
            (comparison: c, records: Statistics.filter(all, period: c.period, parish: parish))
        }

        // Averages are compared, not totals: totals would mislead whenever the
        // periods have a different number of services, such as this month so far.
        let summary = AttendanceSummary(records)
        attendance = summary
        attendanceChanges = earlier.compactMap { e in
            Statistics.percentChange(summary.average, from: AttendanceSummary(e.records).average)
                .map { Change(comparison: e.comparison, percent: $0) }
        }

        let sheets = records.compactMap { $0.record.offertory }
        let used = OffertorySummary.currencies(in: sheets).map { $0.code }
        currencies = used
        guard let code = used.contains(currency) ? currency : used.first else { return }
        let money = OffertorySummary.summarize(sheets, currency: code)
        func date(ofTotal total: Int) -> String {
            records.first { $0.record.offertory?.currency == code && $0.record.offertory?.totalMinor == total }?.isoDate ?? ""
        }
        offertory = OffertoryFigures(
            summary: money,
            highestDate: date(ofTotal: money.highest),
            lowestDate: date(ofTotal: money.lowest),
            changes: earlier.compactMap { e in
                let before = OffertorySummary.summarize(e.records.compactMap { $0.record.offertory }, currency: code)
                return Statistics.percentChange(money.average, from: before.average)
                    .map { Change(comparison: e.comparison, percent: $0) }
            }
        )
    }

    /// Records in the period and parish ("" for all parishes), oldest first.
    static func filter(_ records: [DatedRecord], period: StatisticsPeriod, parish: String = "") -> [DatedRecord] {
        let prefix = period.prefix
        return records.enumerated()
            .filter { prefix.isEmpty || $0.element.isoDate.hasPrefix(prefix) }
            .filter { parish.isEmpty || $0.element.record.parish == parish }
            .sorted { ($0.element.isoDate, $0.offset) < ($1.element.isoDate, $1.offset) }
            .map { $0.element }
    }

    /// Parishes named in the records, sorted. "Not specified" (in either of
    /// the web app's languages) isn't one.
    static func parishes(in records: [DatedRecord]) -> [String] {
        let names = Set(records.map { $0.record.parish }).subtracting(["", "Not specified", "വ്യക്തമാക്കിയിട്ടില്ല"])
        return names.sorted {
            let order = $0.localizedCaseInsensitiveCompare($1)
            return order == .orderedSame ? $0 < $1 : order == .orderedAscending
        }
    }

    /// Whole-percent change; nil when there is nothing to compare with.
    /// Halves round up, as in the web app: -2.5 is -2.
    static func percentChange(_ current: Int, from previous: Int) -> Int? {
        guard previous != 0 else { return nil }
        return Int((Double(current - previous) / Double(previous) * 100 + 0.5).rounded(.down))
    }

    static func average(_ total: Int, _ count: Int) -> Int {
        count > 0 ? Int((Double(total) / Double(count)).rounded()) : 0
    }
}
