package com.mtc.counter.core

import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.buildJsonArray
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.put
import java.time.Instant
import java.time.LocalDate
import java.util.Locale
import java.util.UUID

data class Round(val male: Int, val female: Int, val timestamp: Instant, val id: String = UUID.randomUUID().toString()) {
    val total get() = male + female
}

data class AttendanceRecord(
    val id: String = UUID.randomUUID().toString(),
    /** Display date, e.g. "October 4, 2026". */
    val date: String,
    /** Machine-readable date "2026-10-04"; empty when a backup had only a written date. */
    val isoDate: String = "",
    /** Optional label (Morning, Evening…): several services can be recorded on one date. */
    val service: String = "",
    val parish: String = "",
    val celebrant: String = "",
    val coCelebrants: String = "",
    val sermon: String = "",
    val scripture: String = "",
    val rounds: List<Round> = emptyList(),
    val totalMale: Int,
    val totalFemale: Int,
    val notes: String = "",
    val savedAt: Instant,
    /** The offertory counting sheet, when one was counted for this service. */
    val offertory: Offertory? = null,
) {
    val total get() = totalMale + totalFemale

    /** "2026-10-04", from [isoDate] or by reading the display date; null when it can't be worked out. */
    val resolvedIsoDate: String? by lazy { isoDate.ifEmpty { null } ?: Dates.parseWritten(date)?.let(Dates::iso) }

    /** Identity used when merging backups: date + service, like the web app. */
    val mergeKey: String get() = (resolvedIsoDate ?: date) + "|" + service.trim().lowercase(Locale.ROOT)
}

/**
 * The details of the service being recorded: entered before counting starts,
 * kept while the service is in progress, and stored with the record on Save.
 */
data class ServiceDetails(
    val date: LocalDate = LocalDate.now(),
    val service: String = "",
    val parish: String = "",
    val celebrant: String = "",
    val coCelebrantsEnabled: Boolean = false,
    /** Typed names, used when there is no saved celebrant list to pick from. */
    val coCelebrantsText: String = "",
    /** Names picked from the saved celebrant list. */
    val selectedCoCelebrants: List<String> = emptyList(),
    val sermon: String = "",
    val book: String = "",
    val chapter: Int = 1,
    val verseFrom: String = "",
    val verseTo: String = "",
    val notes: String = "",
) {
    val isoDate get() = Dates.iso(date)

    /** "Matthew 6:19-34", "Psalms 23", or "" when no book is chosen. */
    val scripture: String
        get() {
            if (book.isEmpty()) return ""
            var ref = "$book $chapter"
            if (verseFrom.isNotEmpty()) {
                ref += ":$verseFrom"
                if (verseTo.isNotEmpty() && verseTo != verseFrom) ref += "-$verseTo"
            }
            return ref
        }

    /** The co-celebrants to store: picked names when there is a saved list, typed names otherwise. */
    fun coCelebrants(fromList: Boolean): String = when {
        !coCelebrantsEnabled -> ""
        fromList -> selectedCoCelebrants.sorted().joinToString(", ")
        else -> coCelebrantsText
    }

    /** One line for the Counter tab: "Tue, Nov 10 · Morning · St. Thomas · Rev. A". */
    fun recap(locale: Locale = Locale.getDefault()): String =
        listOf(Dates.withSkeleton(date, "EEEdMMM", locale), service, parish, celebrant)
            .map { it.trim() }.filter { it.isNotEmpty() }.joinToString(" · ")

    /** Fresh details for the next service, with the same parish and celebrant offered again. */
    fun nextService(on: LocalDate = LocalDate.now()) = ServiceDetails(date = on, parish = parish, celebrant = celebrant)

    fun toJson(): JsonObject = buildJsonObject {
        put("date", isoDate)
        put("service", service)
        put("parish", parish)
        put("celebrant", celebrant)
        put("coCelebrantsEnabled", coCelebrantsEnabled)
        put("coCelebrantsText", coCelebrantsText)
        put("selectedCoCelebrants", buildJsonArray { selectedCoCelebrants.forEach { add(JsonPrimitive(it)) } })
        put("sermon", sermon)
        put("book", book)
        put("chapter", chapter)
        put("verseFrom", verseFrom)
        put("verseTo", verseTo)
        put("notes", notes)
    }

    companion object {
        /** Lenient: a missing or damaged field falls back to its default. */
        fun fromJson(json: JsonElement?): ServiceDetails {
            val o = json.obj() ?: return ServiceDetails()
            fun text(key: String) = o[key].text().orEmpty()
            return ServiceDetails(
                date = Dates.parseIso(text("date")) ?: LocalDate.now(),
                service = text("service"),
                parish = text("parish"),
                celebrant = text("celebrant"),
                coCelebrantsEnabled = o["coCelebrantsEnabled"].bool(),
                coCelebrantsText = text("coCelebrantsText"),
                selectedCoCelebrants = o["selectedCoCelebrants"].names(),
                sermon = text("sermon"),
                book = text("book"),
                chapter = maxOf(1, o["chapter"].intOrNull() ?: 1),
                verseFrom = text("verseFrom"),
                verseTo = text("verseTo"),
                notes = text("notes"),
            )
        }
    }
}
