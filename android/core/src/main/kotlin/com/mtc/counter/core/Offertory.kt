package com.mtc.counter.core

import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.buildJsonArray
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.put
import java.util.Locale
import kotlin.math.roundToInt
import kotlin.math.roundToLong

// Offertory counting sheet, laid out like the church's paper form: one row
// per note or coin and, for each column (Offertory, Birthday, Wedding,
// Special, Family Day, Upakoshanam), the number of units counted. Amounts,
// totals and the amount in words are worked out from the counts.
//
// Same rules and the same stored JSON as the web app (src/offertory.js) and
// the iPhone app (Offertory.swift). All money maths is done in whole minor
// units (fils, paise, cents) so totals are exact.

data class OffertoryCurrency(
    val code: String,
    val name: String,
    val plural: String,
    val minorName: String,
    /** Decimal places: 2 for most, 3 for KWD/BHD/OMR. */
    val decimals: Int,
    /** Notes and coins as printed, largest first ("20", "0.500"). */
    val denominations: List<String>,
) {
    /** Minor units in one major unit (1000 fils in a dinar). */
    val factor: Long = (1..decimals).fold(1L) { f, _ -> f * 10 }

    /** Value of a note or coin in minor units: "0.500" KWD is 500. */
    fun minorUnits(label: String): Long {
        val whole = label.substringBefore('.').toLongOrNull() ?: 0
        val digits = label.substringAfter('.', "").padEnd(decimals, '0').take(decimals)
        return whole * factor + (digits.toLongOrNull() ?: 0)
    }

    companion object {
        fun find(code: String?) = OffertoryData.currencies.firstOrNull { it.code == code }

        /** Kuwaiti Dinar: the church's form. */
        val fallback = find("KWD") ?: OffertoryData.currencies[0]
    }
}

enum class OffertoryColumn(val key: String, val title: String) {
    OFFERTORY("offertory", "Offertory"),
    BIRTHDAY("birthday", "Birthday"),
    WEDDING("wedding", "Wedding"),
    SPECIAL("special", "Special"),
    FAMILY_DAY("familyDay", "Family Day"),
    UPAKOSHANAM("upakoshanam", "Upakoshanam");

    /** The paper form has the first four; these two are printed only when used. */
    val isExtra get() = this == FAMILY_DAY || this == UPAKOSHANAM
}

/** A pen colour: its stored name and 0xRRGGBB. */
data class OffertoryInk(val key: String, val title: String, val rgb: Int)

/**
 * A signature is the pen strokes drawn on screen, not a picture: each stroke
 * is a flat list x1,y1,x2,y2,… of whole numbers from 0 to [GRID] across a box
 * [ASPECT] times as wide as it is tall.
 */
class OffertorySignature private constructor(val name: String, val strokes: List<List<Int>>, val color: String) {
    val isSigned get() = strokes.isNotEmpty()

    fun withName(name: String) = OffertorySignature(name.take(MAX_NAME), strokes, color)
    fun withColor(color: String) = if (isInk(color)) OffertorySignature(name, strokes, color) else this
    fun plusStroke(stroke: List<Int>) = of(name, strokes + listOf(stroke), color, tidyName = false)
    fun cleared() = OffertorySignature(name, emptyList(), color)

    override fun equals(other: Any?) =
        other is OffertorySignature && name == other.name && strokes == other.strokes && color == other.color

    override fun hashCode() = (name.hashCode() * 31 + strokes.hashCode()) * 31 + color.hashCode()

    internal fun toJson(): JsonObject = buildJsonObject {
        put("name", name)
        put("strokes", buildJsonArray {
            strokes.forEach { s -> add(buildJsonArray { s.forEach { add(JsonPrimitive(it)) } }) }
        })
        put("color", color)
    }

    companion object {
        const val GRID = 1000
        const val ASPECT = 3
        const val MAX_STROKES = 150
        const val MAX_STROKE_NUMBERS = 4000
        private const val MAX_NAME = 60

        /** Pen colours a signer can pick (the same three as the web app). */
        val inks = listOf(
            OffertoryInk("black", "Black", 0x111827),
            OffertoryInk("blue", "Blue", 0x1D4ED8),
            OffertoryInk("navy", "Dark blue", 0x1E3A8A),
        )

        fun isInk(key: String) = inks.any { it.key == key }

        /** The ink for a stored colour name; black for anything unknown. */
        fun ink(key: String) = inks.firstOrNull { it.key == key } ?: inks[0]

        /** Anything unexpected is dropped or clamped, never trusted. */
        fun of(name: String = "", strokes: List<List<Int>> = emptyList(), color: String = "black", tidyName: Boolean = true) =
            OffertorySignature(
                (if (tidyName) name.trim() else name).take(MAX_NAME),
                strokes.asSequence()
                    .map { it.take(MAX_STROKE_NUMBERS).let { s -> s.take(s.size / 2 * 2) } } // whole x,y pairs only
                    .filter { it.size >= 2 }
                    .take(MAX_STROKES)
                    .map { s -> s.map { it.coerceIn(0, GRID) } }
                    .toList(),
                if (isInk(color)) color else "black",
            )

        internal fun fromJson(json: JsonElement?): OffertorySignature {
            val o = json.obj() ?: return of()
            val strokes = o["strokes"].list().take(MAX_STROKES * 2)
                .map { s -> s.list().take(MAX_STROKE_NUMBERS).map { it.intOrNull() ?: 0 } }
            return of(o["name"].text().orEmpty(), strokes, o["color"].text() ?: "black")
        }
    }
}

/** An unchangeable sheet: every change gives a new one, following the signing rules. */
class Offertory private constructor(
    val currency: String,
    val venue: String,
    val specialLabel: String,
    /** column key → note or coin → units counted. Only counts above zero are kept. */
    val counts: Map<String, Map<String, Int>>,
    /** Always two. */
    val signatures: List<OffertorySignature>,
    locked: Boolean,
) {
    val isEmpty get() = counts.isEmpty()
    val isSigned get() = signatures.any { it.isSigned }

    /**
     * Set once both people have signed, and never unset: a signature can be
     * redone, but the offertory can only be replaced by a new sheet.
     */
    val locked: Boolean = counts.isNotEmpty() && (locked || signatures.all { it.isSigned })

    /** One signature locks the sheet until it is cleared; both lock it for good. */
    val isReadOnly get() = locked || isSigned

    val currencyInfo: OffertoryCurrency get() = OffertoryCurrency.find(currency) ?: OffertoryCurrency.fallback

    private fun change(
        venue: String = this.venue,
        specialLabel: String = this.specialLabel,
        counts: Map<String, Map<String, Int>> = this.counts,
        signatures: List<OffertorySignature> = this.signatures,
    ) = Offertory(currency, venue, specialLabel, counts, signatures, locked)

    // Changing the sheet

    fun withVenue(text: String) = if (isReadOnly) this else change(venue = text.take(MAX_VENUE))
    fun withSpecialLabel(text: String) = if (isReadOnly) this else change(specialLabel = text.take(MAX_LABEL))

    fun withUnits(units: Int, column: OffertoryColumn, label: String): Offertory {
        if (isReadOnly || label !in currencyInfo.denominations) return this
        val row = counts[column.key].orEmpty().toMutableMap()
        if (units > 0) row[label] = minOf(units, MAX_UNITS) else row.remove(label)
        return change(counts = if (row.isEmpty()) counts - column.key else counts + (column.key to row))
    }

    /** Change one signature. An empty sheet can't be signed. */
    fun withSignature(index: Int, edit: (OffertorySignature) -> OffertorySignature): Offertory {
        if (index !in signatures.indices) return this
        val new = edit(signatures[index])
        if (isEmpty && new.isSigned) return this
        return change(signatures = signatures.mapIndexed { i, s -> if (i == index) new else s })
    }

    /** Counts carry over only for notes and coins the new currency also has. A signed sheet stays as it is. */
    fun changingCurrency(code: String): Offertory =
        if (isReadOnly) this else of(code, venue, specialLabel, counts, signatures)

    /** True when changing to [code] would drop some counts. */
    fun losesCounts(code: String): Boolean {
        val other = OffertoryCurrency.find(code) ?: return false
        return counts.values.any { row -> row.keys.any { it !in other.denominations } }
    }

    // Figures

    fun units(column: OffertoryColumn, label: String): Int = counts[column.key]?.get(label) ?: 0

    fun total(column: OffertoryColumn): Long =
        counts[column.key].orEmpty().entries.sumOf { it.value * currencyInfo.minorUnits(it.key) }

    val totalMinor: Long get() = OffertoryColumn.entries.sumOf { total(it) }

    /** Units of one note or coin across every column (the form's Total column). */
    fun totalUnits(label: String): Int = OffertoryColumn.entries.sumOf { units(it, label) }

    fun title(column: OffertoryColumn): String =
        if (column == OffertoryColumn.SPECIAL && specialLabel.isNotBlank()) specialLabel.trim() else column.title

    /** The form's four columns, plus an extra column only when it has a count. */
    val printedColumns: List<OffertoryColumn> get() = OffertoryColumn.entries.filter { !it.isExtra || total(it) > 0 }

    /** Lines for a shared message: each printed column's total, then the total. */
    fun summaryLines(title: (OffertoryColumn) -> String = ::title, totalTitle: String = "Total offertory"): List<String> =
        printedColumns.map { "${title(it)}: ${OffertoryMoney.plain(total(it), currencyInfo)}" } +
            "$totalTitle: ${OffertoryMoney.plain(totalMinor, currencyInfo)}"

    override fun equals(other: Any?) = other is Offertory && currency == other.currency && venue == other.venue &&
        specialLabel == other.specialLabel && counts == other.counts && signatures == other.signatures && locked == other.locked

    override fun hashCode() = listOf(currency, venue, specialLabel, counts, signatures, locked).hashCode()

    /** The web app's JSON. */
    fun toJson(): JsonObject = buildJsonObject {
        put("currency", currency)
        put("venue", venue)
        put("specialLabel", specialLabel)
        put("counts", buildJsonObject {
            for (c in OffertoryColumn.entries) {
                put(c.key, buildJsonObject { counts[c.key].orEmpty().forEach { (label, units) -> put(label, units) } })
            }
        })
        put("signatures", buildJsonArray { signatures.forEach { add(it.toJson()) } })
        put("locked", locked)
        // Written for the web app's benefit; always worked out again when read.
        put("totalMinor", totalMinor)
        put("total", totalMinor.toDouble() / currencyInfo.factor)
    }

    /** Everything the PDF prints, in the paper form's layout. */
    fun report(parish: String, isoDate: String): OffertoryReport {
        val info = currencyInfo
        val cols = printedColumns
        fun cell(units: Int, amount: Long): OffertoryReport.Cell {
            if (units <= 0) return OffertoryReport.Cell()
            val (major, minor) = OffertoryMoney.split(amount, info)
            return OffertoryReport.Cell(units.toString(), major, minor)
        }
        fun totalCell(amount: Long): OffertoryReport.Cell {
            val (major, minor) = OffertoryMoney.split(amount, info)
            return OffertoryReport.Cell("", major, minor)
        }
        return OffertoryReport(
            church = parish.trim().ifEmpty { "Mar Thoma Church" }.uppercase(Locale.ROOT),
            date = Dates.parseIso(isoDate)?.let(::formDate).orEmpty(),
            venue = venue.trim(),
            columns = cols.map { title(it).uppercase(Locale.ROOT) } + "TOTAL",
            subheads = listOf("UNIT", info.code, info.minorName.uppercase(Locale.ROOT)),
            rows = info.denominations.map { label ->
                val value = info.minorUnits(label)
                OffertoryReport.Row(label, cols.map { cell(units(it, label), units(it, label) * value) } +
                    cell(totalUnits(label), totalUnits(label) * value))
            },
            totalLabel = "TOTAL ${info.code}",
            totals = cols.map { c -> total(c).let { if (it > 0) totalCell(it) else OffertoryReport.Cell() } } + totalCell(totalMinor),
            wordsLabel = "(Amount in words) ${info.name} :",
            words = OffertoryMoney.inWords(totalMinor, info),
            signatures = signatures,
        )
    }

    companion object {
        const val MAX_UNITS = 99999
        private const val MAX_VENUE = 80
        private const val MAX_LABEL = 30

        /** "10 November 2026", the way the form's date is written. */
        private fun formDate(date: java.time.LocalDate) =
            java.time.format.DateTimeFormatter.ofPattern("d MMMM yyyy", Locale.UK).format(date)

        fun empty(currency: String = OffertoryCurrency.fallback.code, venue: String = "") = of(currency, venue)

        /**
         * A safe and tidy sheet: a known currency, known columns and notes or
         * coins only, whole counts within range, exactly two signatures.
         */
        fun of(
            currency: String,
            venue: String = "",
            specialLabel: String = "",
            counts: Map<String, Map<String, Int>> = emptyMap(),
            signatures: List<OffertorySignature> = emptyList(),
            locked: Boolean = false,
        ): Offertory {
            val info = OffertoryCurrency.find(currency) ?: OffertoryCurrency.fallback
            val clean = OffertoryColumn.entries.associate { c ->
                c.key to counts[c.key].orEmpty()
                    .filter { (label, units) -> label in info.denominations && units > 0 }
                    .mapValues { minOf(it.value, MAX_UNITS) }
            }.filterValues { it.isNotEmpty() }
            return Offertory(
                info.code, venue.trim().take(MAX_VENUE), specialLabel.trim().take(MAX_LABEL), clean,
                List(2) { signatures.getOrNull(it) ?: OffertorySignature.of() }, locked,
            )
        }

        /** Lenient: a backup can be edited by hand, so nothing in it is trusted. */
        fun fromJson(json: JsonElement?): Offertory? {
            val o = json.obj() ?: return null
            return of(
                currency = o["currency"].text().orEmpty(),
                venue = o["venue"].text().orEmpty(),
                specialLabel = o["specialLabel"].text().orEmpty(),
                counts = o["counts"].obj().orEmpty().mapValues { (_, row) ->
                    row.obj().orEmpty().mapValues { it.value.intOrNull() ?: 0 }
                },
                signatures = o["signatures"].list().take(2).map(OffertorySignature::fromJson),
                locked = o["locked"].bool(),
            )
        }
    }
}

data class OffertoryReport(
    val church: String,
    val date: String,
    val venue: String,
    val columns: List<String>,
    val subheads: List<String>,
    val rows: List<Row>,
    val totalLabel: String,
    val totals: List<Cell>,
    val wordsLabel: String,
    val words: String,
    val signatures: List<OffertorySignature>,
) {
    data class Cell(val unit: String = "", val major: String = "", val minor: String = "")
    data class Row(val label: String, val cells: List<Cell>)
}

// Money as text

object OffertoryMoney {
    /** Minor units → the form's two amount cells: 11500 fils → ("11", "500"). */
    fun split(minor: Long, c: OffertoryCurrency): Pair<String, String> =
        (minor / c.factor).toString() to (minor % c.factor).toString().padStart(c.decimals, '0')

    /** "1,234.500": thousands commas and the currency's decimals, no symbol. */
    fun format(minor: Long, c: OffertoryCurrency): String =
        split(minor, c).let { (major, rest) -> grouped(major) + "." + rest }

    /** "KWD 1,234.500". */
    fun plain(minor: Long, c: OffertoryCurrency): String = c.code + " " + format(minor, c)

    /** Plain decimal without commas, for a spreadsheet: "1234.500". */
    fun decimal(minor: Long, c: OffertoryCurrency): String = split(minor, c).let { (major, rest) -> "$major.$rest" }

    private fun grouped(digits: String) = digits.reversed().chunked(3).joinToString(",").reversed()

    private val ones = listOf(
        "zero", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve",
        "thirteen", "fourteen", "fifteen", "sixteen", "seventeen", "eighteen", "nineteen",
    )
    private val tens = listOf("", "", "twenty", "thirty", "forty", "fifty", "sixty", "seventy", "eighty", "ninety")

    /** 222 → "two hundred and twenty-two". */
    fun words(n: Long): String {
        if (n < 0) return n.toString()
        if (n < 20) return ones[n.toInt()]
        if (n < 100) return tens[(n / 10).toInt()] + if (n % 10 > 0) "-" + ones[(n % 10).toInt()] else ""
        if (n < 1000) return ones[(n / 100).toInt()] + " hundred" + if (n % 100 > 0) " and " + words(n % 100) else ""
        val (size, name) = listOf(1_000_000_000L to "billion", 1_000_000L to "million", 1_000L to "thousand").first { n >= it.first }
        val rest = n % size
        return words(n / size) + " " + name + if (rest > 0) (if (rest < 100) " and " else " ") + words(rest) else ""
    }

    /** "Two hundred and twenty-two Kuwaiti Dinars and 200/1000 fils", as written on the form. */
    fun inWords(minor: Long, c: OffertoryCurrency): String {
        val major = minor / c.factor
        val rest = minor % c.factor
        return words(major).replaceFirstChar { it.uppercaseChar() } + " " + (if (major == 1L) c.name else c.plural) +
            if (rest > 0) " and $rest/${c.factor} ${c.minorName}" else " only"
    }
}

// Statistics

/** Offertory figures for the services counted in one currency. Amounts in different currencies are never added together. */
data class OffertorySummary(
    val currency: String,
    val services: Int = 0,
    val total: Long = 0,
    val columns: Map<OffertoryColumn, Long> = emptyMap(),
    val highest: Long = 0,
    val lowest: Long = 0,
) {
    val average: Long get() = if (services > 0) (total.toDouble() / services).roundToLong() else 0

    /** The form's four columns, plus an extra column only when it was used. */
    val columnsShown get() = OffertoryColumn.entries.filter { !it.isExtra || (columns[it] ?: 0) > 0 }

    /** Whole-percent share of the total. */
    fun share(column: OffertoryColumn): Int =
        if (total > 0) ((columns[column] ?: 0).toDouble() / total * 100).roundToInt() else 0

    companion object {
        /** Currencies offertories were counted in, most used first. */
        fun currencies(sheets: List<Offertory>): List<String> =
            sheets.filter { !it.isEmpty }.groupingBy { it.currency }.eachCount().entries
                .sortedWith(compareByDescending<Map.Entry<String, Int>> { it.value }.thenBy { it.key }).map { it.key }

        fun summarize(all: List<Offertory>, currency: String): OffertorySummary {
            val sheets = all.filter { !it.isEmpty && it.currency == currency }
            val totals = sheets.map { it.totalMinor }
            return OffertorySummary(
                currency, sheets.size, totals.sum(),
                OffertoryColumn.entries.associateWith { c -> sheets.sumOf { it.total(c) } },
                totals.maxOrNull() ?: 0, totals.minOrNull() ?: 0,
            )
        }
    }
}
