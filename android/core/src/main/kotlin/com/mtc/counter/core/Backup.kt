package com.mtc.counter.core

import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.buildJsonArray
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.put
import java.time.Instant
import java.util.Locale
import java.util.UUID

// Backup file in the web app's format, so a backup made on Android can be
// restored in the web app or the iPhone app, and the other way round:
//
//   { "version": "1.0", "app": "MTC Counter", "exportedAt": "...",
//     "data": { "mtcHistory": [...], "savedCelebrants": [...], "savedParishes": [...] } }

class NotAnMtcBackup : Exception()
class BackupTooLarge : Exception()

class Backup(val records: List<AttendanceRecord>, val celebrants: List<String>, val parishes: List<String>)

object BackupCodec {
    // Limits on what a backup may contain (the same as the web app's).
    const val MAX_FILE_BYTES = 5 * 1024 * 1024
    const val MAX_RECORDS = 5000
    private const val MAX_NAMES = 500
    private const val MAX_ROUNDS = 500
    const val MAX_COUNT = 1_000_000

    private val pretty = Json { prettyPrint = true }

    /** A short piece of text from a backup: control characters removed, trimmed and capped. */
    fun cleanText(value: String?, max: Int): String =
        value.orEmpty().filter { it == '\n' || it == '\t' || !it.isISOControl() }.trim().take(max).let {
            if (it.isNotEmpty() && it.last().isHighSurrogate()) it.dropLast(1) else it // never half a character
        }

    private fun cleanCount(json: JsonElement?) = (json.intOrNull() ?: 0).coerceIn(0, MAX_COUNT)

    /** A list of names: non-empty text, no repeats, capped. */
    private fun cleanNames(json: JsonElement?) =
        json.names().map { cleanText(it, 120) }.filter { it.isNotEmpty() }.distinct().take(MAX_NAMES)

    /**
     * One text cell for a CSV file. A cell that starts with = + - @ gets a
     * leading apostrophe, so a spreadsheet shows it as text instead of running
     * it as a formula.
     */
    fun csvCell(value: String): String {
        val safe = if (value.isNotEmpty() && value[0] in "=+-@\t\r") "'$value" else value
        return "\"" + safe.replace("\"", "\"\"") + "\""
    }

    /** One record as the web app writes it. [withId] is for this app's own storage. */
    fun recordToJson(r: AttendanceRecord, withId: Boolean = false): JsonObject = buildJsonObject {
        if (withId) put("id", r.id)
        put("date", r.resolvedIsoDate ?: r.date)
        put("service", r.service)
        put("parishName", r.parish)
        put("celebrant", r.celebrant)
        put("coCelebrants", r.coCelebrants)
        put("sermon", r.sermon)
        put("scripture", r.scripture)
        put("male", r.totalMale)
        put("female", r.totalFemale)
        put("total", r.total)
        put("rounds", buildJsonArray { r.rounds.forEach { add(roundToJson(it)) } })
        put("timestamp", Dates.timestamp(r.savedAt))
        if (r.notes.isNotEmpty()) put("notes", r.notes)
        r.offertory?.let { put("offertory", it.toJson()) }
    }

    fun roundToJson(r: Round): JsonObject = buildJsonObject {
        put("male", r.male)
        put("female", r.female)
        put("total", r.total)
        put("timestamp", Dates.timestamp(r.timestamp))
    }

    fun roundsFromJson(json: JsonElement?): List<Round> = json.list().mapNotNull { e ->
        val o = e.obj() ?: return@mapNotNull null
        if (o["male"].intOrNull() == null || o["female"].intOrNull() == null) return@mapNotNull null
        Round(cleanCount(o["male"]), cleanCount(o["female"]), Dates.parseTimestamp(o["timestamp"].text()) ?: Instant.EPOCH)
    }

    /**
     * A record rebuilt with every value checked for size and range; null when
     * it has no usable date. This app's [own] records keep long text and ids.
     */
    fun recordFromJson(json: JsonElement?, own: Boolean = false): AttendanceRecord? {
        val o = json.obj() ?: return null
        fun text(key: String, max: Int) = o[key].text().let { if (own) it.orEmpty() else cleanText(it, max) }
        val date = text("date", 60)
        if (date.isEmpty()) return null
        val day = Dates.parseIso(date)
        return AttendanceRecord(
            id = (if (own) o["id"].text() else null) ?: UUID.randomUUID().toString(),
            date = day?.let { Dates.long(it, Locale.getDefault()) } ?: date,
            isoDate = if (day != null) date else "",
            service = text("service", 60),
            parish = text("parishName", 120),
            celebrant = text("celebrant", 120),
            coCelebrants = text("coCelebrants", 400),
            sermon = text("sermon", 200),
            scripture = text("scripture", 80),
            rounds = roundsFromJson(o["rounds"]).let { if (own) it else it.take(MAX_ROUNDS) },
            totalMale = cleanCount(o["male"]),
            totalFemale = cleanCount(o["female"]),
            notes = text("notes", 2000),
            savedAt = Dates.parseTimestamp(o["timestamp"].text()) ?: Instant.EPOCH,
            offertory = Offertory.fromJson(o["offertory"])?.takeIf { !it.isEmpty },
        )
    }

    fun encode(records: List<AttendanceRecord>, celebrants: List<String>, parishes: List<String>, now: Instant = Instant.now()): String {
        fun names(list: List<String>) = buildJsonArray { list.forEach { add(JsonPrimitive(it)) } }
        return pretty.encodeToString(JsonElement.serializer(), buildJsonObject {
            put("version", "1.0")
            put("exportedAt", Dates.timestamp(now))
            put("app", "MTC Counter")
            put("data", buildJsonObject {
                put("mtcHistory", buildJsonArray { records.forEach { add(recordToJson(it)) } })
                put("savedCelebrants", names(celebrants))
                put("savedParishes", names(parishes))
            })
        })
    }

    /** Lenient about what is inside: unusable records and names are skipped. */
    fun decode(bytes: ByteArray): Backup {
        // A real backup is a few hundred KB at most; refuse anything huge.
        if (bytes.size > MAX_FILE_BYTES) throw BackupTooLarge()
        val file = try {
            Json.parseToJsonElement(bytes.toString(Charsets.UTF_8).removePrefix("\uFEFF")).obj()
        } catch (_: IllegalArgumentException) { // includes SerializationException
            null
        } catch (_: StackOverflowError) { // nested thousands deep: not a backup
            null
        }
        val data = file?.get("data").obj()
        if (file?.get("app").text() != "MTC Counter" || data == null) throw NotAnMtcBackup()
        return Backup(
            data["mtcHistory"].list().take(MAX_RECORDS).mapNotNull { recordFromJson(it) },
            cleanNames(data["savedCelebrants"]), cleanNames(data["savedParishes"]),
        )
    }

    class Merged(val records: List<AttendanceRecord>, val celebrants: List<String>, val parishes: List<String>, val changed: Int)

    /**
     * Merge a backup into existing data with the web app's rules: records match
     * on date + service, the newer one wins, nothing is ever deleted, and name
     * lists are combined.
     */
    fun merge(local: List<AttendanceRecord>, celebrants: List<String>, parishes: List<String>, backup: Backup): Merged {
        // Two services saved here under one date and name are both kept; the
        // backup is compared with the newest of them.
        val records = local.toMutableList()
        val place = HashMap<String, Int>()
        local.forEachIndexed { i, r ->
            val other = place[r.mergeKey]
            if (other == null || r.savedAt > local[other].savedAt) place[r.mergeKey] = i
        }
        var changed = 0
        for (incoming in backup.records) {
            val at = place[incoming.mergeKey]
            if (at == null) {
                place[incoming.mergeKey] = records.size
                records += incoming
                changed++
            } else if (incoming.savedAt > records[at].savedAt) {
                records[at] = incoming.copy(id = records[at].id)
                changed++
            }
        }
        return Merged(
            records.sortedByDescending { it.resolvedIsoDate.orEmpty() }, // newest service first, as History shows them
            (celebrants + backup.celebrants).filter { it.isNotEmpty() }.distinct().sorted(),
            (parishes + backup.parishes).filter { it.isNotEmpty() }.distinct().sorted(),
            changed,
        )
    }
}
