package com.mtc.counter.core

import java.util.Locale

// The app's language. Screens write their text in English inside tr("…"); in
// Malayalam the same text is looked up in MalayalamData.kt, which is generated
// from the web app's and the iPhone app's wording (tools/generate-android-data.js).
//
// Only what is shown changes. Saved records, backups, CSV and PDF files are the
// same in both languages.

enum class AppLanguage(val code: String, val title: String) {
    ENGLISH("en", "English"),
    MALAYALAM("ml", "മലയാളം");

    /** For dates: English keeps the phone's own settings. */
    val locale: Locale get() = if (this == MALAYALAM) Locale("ml", "IN") else Locale.getDefault()

    companion object {
        /** The language on screen now. Set by AppStore, which remembers it. */
        @Volatile
        var current = ENGLISH

        fun find(code: String?) = entries.firstOrNull { it.code == code } ?: ENGLISH
    }
}

/**
 * [english] in the app's language, with each {name} replaced from [values].
 * [context] tells apart the same English word translated two ways. Text
 * without a translation is shown in English.
 */
fun tr(english: String, vararg values: Pair<String, Any>, context: String = ""): String {
    var text = english
    if (AppLanguage.current == AppLanguage.MALAYALAM) {
        text = MalayalamData.text[if (context.isEmpty()) english else "$english|$context"] ?: english
    }
    for ((name, value) in values) text = text.replace("{$name}", value.toString())
    return text
}

// Model values as shown on screen

val ServiceDetails.shownRecap: String get() = recap(AppLanguage.current.locale)

/** The record's date in the app's language. The stored date is untouched. */
val AttendanceRecord.shownDate: String
    get() {
        if (AppLanguage.current != AppLanguage.MALAYALAM) return date
        val day = resolvedIsoDate?.let(Dates::parseIso) ?: return date
        return Dates.long(day, AppLanguage.current.locale)
    }

/** "42M  51F  = 93" */
val Round.shownCounts: String get() = tr("{male}M  {female}F  = {total}", "male" to male, "female" to female, "total" to total)

/** A column's name; a special column named by the user keeps that name. */
fun Offertory.shownTitle(column: OffertoryColumn): String {
    val name = title(column)
    return if (name == column.title) tr(name) else name
}

val Offertory.shownSummaryLines: List<String> get() = summaryLines({ shownTitle(it) }, tr("Total offertory"))

/** The record as a message to share. */
val AttendanceRecord.shareText: String
    get() = buildList {
        add("${tr("MTC Attendance")} — $shownDate" + if (service.isEmpty()) "" else " ($service)")
        if (parish.isNotEmpty()) add("${tr("Parish")}: $parish")
        if (celebrant.isNotEmpty()) add("${tr("Celebrant")}: $celebrant")
        if (coCelebrants.isNotEmpty()) add("${tr("Co-Celebrants")}: $coCelebrants")
        if (sermon.isNotEmpty()) add("${tr("Sermon")}: $sermon")
        if (scripture.isNotEmpty()) add("${tr("Scripture")}: $scripture")
        add("${tr("Male")}: $totalMale  ${tr("Female")}: $totalFemale  ${tr("Total")}: $total")
        if (rounds.isNotEmpty()) add("${tr("Rounds")}: ${rounds.size}")
        if (notes.isNotEmpty()) add("${tr("Notes")}: $notes")
        offertory?.let {
            add("")
            add("${tr("Offertory")}:")
            addAll(it.shownSummaryLines)
        }
    }.joinToString("\n")
