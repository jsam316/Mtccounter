package com.mtc.counter.core

import java.time.Instant
import java.time.LocalDate
import java.time.OffsetDateTime
import java.time.ZoneOffset
import java.time.format.DateTimeFormatter
import java.time.format.DateTimeParseException
import java.time.format.FormatStyle
import java.time.temporal.ChronoUnit
import java.util.Locale

/** Calendar days as "2026-10-04", the form records and backups use, and dates as text. */
object Dates {
    /**
     * The best way to write the given parts of a date ("EEEdMMM") in a language.
     * The Android app sets this to the system's own; the default is enough for tests.
     */
    @Volatile
    var pattern: (Locale, String) -> String = { _, skeleton ->
        when (skeleton) {
            "EEEdMMM" -> "EEE, MMM d"
            "MMMMyyyy" -> "MMMM yyyy"
            "MMMyyyy" -> "MMM yyyy"
            else -> skeleton
        }
    }

    fun iso(date: LocalDate): String = date.toString()

    /** Parses "2026-10-04"; null if not in that form. */
    fun parseIso(iso: String): LocalDate? =
        if (iso.length != 10) null else try { LocalDate.parse(iso) } catch (_: DateTimeParseException) { null }

    /** "November 10, 2026" */
    fun long(date: LocalDate, locale: Locale): String =
        DateTimeFormatter.ofLocalizedDate(FormatStyle.LONG).withLocale(locale).format(date)

    /** "Nov 10, 2026" */
    fun medium(date: LocalDate, locale: Locale): String =
        DateTimeFormatter.ofLocalizedDate(FormatStyle.MEDIUM).withLocale(locale).format(date)

    fun withSkeleton(date: LocalDate, skeleton: String, locale: Locale): String =
        DateTimeFormatter.ofPattern(pattern(locale, skeleton), locale).format(date)

    /** Reads a date written out in words, as older records have it. */
    fun parseWritten(text: String): LocalDate? {
        for (style in listOf(FormatStyle.LONG, FormatStyle.MEDIUM, FormatStyle.FULL)) {
            for (locale in listOf(Locale.getDefault(), Locale.US)) {
                try {
                    return LocalDate.parse(text, DateTimeFormatter.ofLocalizedDate(style).withLocale(locale))
                } catch (_: DateTimeParseException) {
                }
            }
        }
        return null
    }

    /** "2026-10-04T12:00:00.000Z", as the web app writes it. */
    fun timestamp(at: Instant): String =
        DateTimeFormatter.ofPattern("yyyy-MM-dd'T'HH:mm:ss.SSS'Z'", Locale.ROOT).withZone(ZoneOffset.UTC)
            .format(at.truncatedTo(ChronoUnit.MILLIS))

    fun parseTimestamp(text: String?): Instant? =
        try { text?.let { OffsetDateTime.parse(it).toInstant() } } catch (_: DateTimeParseException) { null }
}
