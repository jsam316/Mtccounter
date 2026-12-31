package com.mtc.counter.core

import java.time.LocalDate
import java.util.Locale
import kotlin.math.floor
import kotlin.math.roundToInt

// Statistics for a period (a month, a year or all time) and a parish, and how
// they compare with earlier periods. Same rules as the web app (src/stats.js)
// and the iPhone app (Statistics.swift).

enum class PeriodKind { MONTH, YEAR, ALL }

/** [month] is 1 to 12, and matters only when [kind] is MONTH; [year] doesn't matter for ALL. */
data class StatisticsPeriod(val kind: PeriodKind, val year: Int = 0, val month: Int = 1) {
    /** An earlier period to compare with. */
    data class Comparison(val isPrevious: Boolean, val period: StatisticsPeriod) {
        /** Short label: "Oct" (previous month), "Nov 2025" (last year), "2025". */
        fun label(locale: Locale): String = period.label(if (isPrevious) "MMM" else "MMMyyyy", locale)
    }

    /** What dates in the period start with: "2026-11", "2026", or "" for all. */
    val prefix: String
        get() = when (kind) {
            PeriodKind.MONTH -> String.format(Locale.ROOT, "%04d-%02d", year, month)
            PeriodKind.YEAR -> String.format(Locale.ROOT, "%04d", year)
            PeriodKind.ALL -> ""
        }

    /** The period [by] months or years later (earlier when negative). */
    fun shifted(by: Int): StatisticsPeriod = when (kind) {
        PeriodKind.MONTH -> (year * 12 + (month - 1) + by).let { copy(year = it / 12, month = it % 12 + 1) }
        PeriodKind.YEAR -> copy(year = year + by)
        PeriodKind.ALL -> this
    }

    /** The previous month and the same month last year, or the previous year. Nothing for all time. */
    val comparisons: List<Comparison>
        get() = when (kind) {
            PeriodKind.MONTH -> listOf(Comparison(true, shifted(-1)), Comparison(false, shifted(-12)))
            PeriodKind.YEAR -> listOf(Comparison(true, shifted(-1)))
            PeriodKind.ALL -> emptyList()
        }

    /** "November 2026" or "2026"; empty for all time. */
    fun label(locale: Locale): String = label("MMMMyyyy", locale)

    private fun label(skeleton: String, locale: Locale): String = when (kind) {
        PeriodKind.MONTH -> Dates.withSkeleton(LocalDate.of(year, month, 1), skeleton, locale)
        PeriodKind.YEAR -> year.toString()
        PeriodKind.ALL -> ""
    }

    companion object {
        val ALL = StatisticsPeriod(PeriodKind.ALL)
        fun month(year: Int, month: Int) = StatisticsPeriod(PeriodKind.MONTH, year, month)
        fun year(year: Int) = StatisticsPeriod(PeriodKind.YEAR, year)

        /** The period of this kind containing [date]. */
        fun current(kind: PeriodKind, date: LocalDate = LocalDate.now()) = when (kind) {
            PeriodKind.MONTH -> month(date.year, date.monthValue)
            PeriodKind.YEAR -> year(date.year)
            PeriodKind.ALL -> ALL
        }
    }
}

/** [records] oldest first: of equal services, the earliest is the highest or lowest. */
class AttendanceSummary(records: List<AttendanceRecord>) {
    val services = records.size
    val male = records.sumOf { it.totalMale }
    val female = records.sumOf { it.totalFemale }
    val total = male + female
    val average = if (services > 0) (total.toDouble() / services).roundToInt() else 0
    val highest = records.maxByOrNull { it.total }
    val lowest = records.minByOrNull { it.total }
}

/**
 * Everything the statistics screen shows for one period and parish.
 * [currency] is the one to show when the period has it; otherwise the most used.
 */
class Statistics(all: List<AttendanceRecord>, period: StatisticsPeriod, parish: String = "", currency: String = "") {
    /** Change in the average per service since an earlier period. */
    data class Change(val comparison: StatisticsPeriod.Comparison, val percent: Int)

    class OffertoryFigures(
        val summary: OffertorySummary,
        /** ISO dates of the highest and lowest offertory. */
        val highestDate: String,
        val lowestDate: String,
        val changes: List<Change>,
    )

    val attendance: AttendanceSummary
    val attendanceChanges: List<Change>

    /** Currencies used in the period, most used first. */
    val currencies: List<String>

    /** Figures for one currency; null when no offertory was counted. */
    val offertory: OffertoryFigures?

    init {
        val records = filter(all, period, parish)
        val earlier = period.comparisons.map { it to filter(all, it.period, parish) }

        // Averages are compared, not totals: totals would mislead whenever the
        // periods have a different number of services, such as this month so far.
        fun changes(now: Long, before: (List<AttendanceRecord>) -> Long) = earlier.mapNotNull { (comparison, old) ->
            percentChange(now, before(old))?.let { Change(comparison, it) }
        }
        attendance = AttendanceSummary(records)
        attendanceChanges = changes(attendance.average.toLong()) { AttendanceSummary(it).average.toLong() }

        currencies = OffertorySummary.currencies(records.mapNotNull { it.offertory })
        val code = if (currency in currencies) currency else currencies.firstOrNull()
        offertory = code?.let {
            val money = OffertorySummary.summarize(records.mapNotNull { it.offertory }, code)
            fun dateOf(total: Long) =
                records.firstOrNull { it.offertory?.currency == code && it.offertory.totalMinor == total }?.resolvedIsoDate.orEmpty()
            OffertoryFigures(
                money, dateOf(money.highest), dateOf(money.lowest),
                changes(money.average) { old -> OffertorySummary.summarize(old.mapNotNull { it.offertory }, code).average },
            )
        }
    }

    companion object {
        /** Records in the period and parish ("" for all parishes), oldest first. */
        fun filter(records: List<AttendanceRecord>, period: StatisticsPeriod, parish: String = ""): List<AttendanceRecord> =
            records.filter { it.resolvedIsoDate.orEmpty().startsWith(period.prefix) }
                .filter { parish.isEmpty() || it.parish == parish }
                .sortedBy { it.resolvedIsoDate.orEmpty() }

        /** Parishes named in the records, sorted. "Not specified" (in either of the web app's languages) isn't one. */
        fun parishes(records: List<AttendanceRecord>): List<String> =
            (records.map { it.parish }.toSet() - setOf("", "Not specified", "വ്യക്തമാക്കിയിട്ടില്ല"))
                .sortedWith(String.CASE_INSENSITIVE_ORDER.thenBy { it })

        /** Whole-percent change; null when there is nothing to compare with. Halves round up, as in the web app: -2.5 is -2. */
        fun percentChange(current: Long, previous: Long): Int? =
            if (previous == 0L) null else floor((current - previous).toDouble() / previous * 100 + 0.5).toInt()
    }
}
