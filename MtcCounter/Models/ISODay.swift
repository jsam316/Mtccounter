import Foundation

/// Calendar days as "2026-10-04", the form records and backups use.
enum ISODay {
    private static let formatter: DateFormatter = {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = .current
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    /// "2026-10-04" for a date in the user's time zone.
    static func string(_ date: Date) -> String { formatter.string(from: date) }

    /// Parses "2026-10-04"; nil if not in that form.
    static func date(from iso: String) -> Date? { formatter.date(from: iso) }
}
