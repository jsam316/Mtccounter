import Foundation

// The iPhone app's language. Screens write their text in English inside
// tr("…"); in Malayalam the same text is looked up in MalayalamData.swift,
// which is generated from the web app's wording (src/translations.js) and
// tools/ios-translations.js.
//
// Only what is shown changes. Saved records, backups, CSV and PDF files are
// the same in both languages.
//
// Foundation only: the tests in tools/swift-tests compile this file as is.

enum AppLanguage: String, CaseIterable {
    case english = "en"
    case malayalam = "ml"

    /// The language on screen now. Set by AppState, which remembers it.
    static var current: AppLanguage = .english

    /// Its own name, the same whichever language is on.
    var name: String { self == .malayalam ? "മലയാളം" : "English" }

    /// For dates: English keeps the phone's own settings, as before.
    var locale: Locale { self == .malayalam ? Locale(identifier: "ml_IN") : .current }
}

/// `english` in the app's language, with each {name} replaced from `values`.
/// `context` tells apart the same English word translated two ways. Text
/// without a translation is shown in English.
func tr(_ english: String, _ values: [String: Any] = [:], context: String = "") -> String {
    var text = english
    if AppLanguage.current == .malayalam {
        text = MalayalamData.text[context.isEmpty ? english : english + "|" + context] ?? english
    }
    for (name, value) in values {
        text = text.replacingOccurrences(of: "{" + name + "}", with: "\(value)")
    }
    return text
}

// MARK: - Model values as shown on screen

extension ServiceDetails {
    var shownRecap: String { recap(locale: AppLanguage.current.locale) }
}

extension AttendanceRecord {
    /// The record's date in the app's language. The stored date is untouched.
    var shownDate: String {
        guard AppLanguage.current == .malayalam, let iso = resolvedISODate,
              let day = Lectionary.date(fromISO: iso) else { return date }
        let f = DateFormatter()
        f.locale = AppLanguage.current.locale
        f.dateStyle = .long
        return f.string(from: day)
    }
}

extension Round {
    /// "42M  51F  = 93"
    var shownCounts: String { tr("{male}M  {female}F  = {total}", ["male": male, "female": female, "total": total]) }
}

extension Offertory {
    /// A column's name; a special column named by the user keeps that name.
    func shownTitle(of column: OffertoryColumn) -> String {
        let name = title(of: column)
        return name == column.title ? tr(name) : name
    }

    var shownSummaryLines: [String] { summaryLines(titled: { shownTitle(of: $0) }, total: tr("Total offertory")) }
}
