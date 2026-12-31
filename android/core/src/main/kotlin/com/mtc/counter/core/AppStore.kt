package com.mtc.counter.core

import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonPrimitive
import java.time.Instant
import java.time.LocalDate
import java.util.Locale

/** Where the app keeps its data: text under a name. */
interface KeyValueStore {
    fun get(key: String): String?
    fun set(key: String, value: String)
}

/** Everything the screens show. */
data class AppState(
    val male: Int = 0,
    val female: Int = 0,
    val rounds: List<Round> = emptyList(),
    /** Newest saved first. */
    val records: List<AttendanceRecord> = emptyList(),
    val celebrants: List<String> = emptyList(),
    val parishes: List<String> = emptyList(),
    /** Details of the service being recorded. */
    val details: ServiceDetails = ServiceDetails(),
    /** The offertory counting sheet for the service in progress. */
    val offertory: Offertory = Offertory.empty(),
    /**
     * Counting lock: while on, only the counters and rounds respond, so a phone
     * held in the hand or pocket can't hit Save, the tabs or the service details
     * by accident. Not saved: the app starts unlocked.
     */
    val locked: Boolean = false,
    val language: AppLanguage = AppLanguage.ENGLISH,
    /** Parish picked for the statistics; "" for all. */
    val statisticsParish: String = "",
) {
    val roundTotal get() = rounds.sumOf { it.total }
    val grandMale get() = male + rounds.sumOf { it.male }
    val grandFemale get() = female + rounds.sumOf { it.female }
    val grandTotal get() = grandMale + grandFemale

    /** True while a service is being recorded (something counted). */
    val serviceInProgress get() = male > 0 || female > 0 || rounds.isNotEmpty() || !offertory.isEmpty
}

/**
 * The app's data and everything that can be done to it. Every change is saved
 * at once, so a count in progress survives the app being closed mid-service.
 */
class AppStore(
    private val kv: KeyValueStore,
    private val today: () -> LocalDate = LocalDate::now,
    private val now: () -> Instant = Instant::now,
) {
    var state = AppState()
        private set(value) {
            field = value
            onChange(value)
        }
    var onChange: (AppState) -> Unit = {}

    /** Parish and celebrant last used, offered again for the next service. */
    private var lastParish = ""
    private var lastCelebrant = ""
    private var lastDay: LocalDate? = null

    init { load() }

    // Counting

    fun addMale(by: Int) = setLive(state.male + by, state.female)
    fun addFemale(by: Int) = setLive(state.male, state.female + by)

    private fun setLive(male: Int, female: Int) {
        state = state.copy(male = male.coerceIn(0, BackupCodec.MAX_COUNT), female = female.coerceIn(0, BackupCodec.MAX_COUNT))
        kv.set("live_male", state.male.toString())
        kv.set("live_female", state.female.toString())
    }

    fun addRound() {
        if (state.male == 0 && state.female == 0) return // nothing counted: no empty round
        setRounds(state.rounds + Round(state.male, state.female, now()))
        setLive(0, 0)
    }

    /** Remove one round (a miscount) and keep the others. */
    fun removeRound(id: String) = setRounds(state.rounds.filter { it.id != id })

    fun clearRounds() {
        setRounds(emptyList())
        setLive(0, 0)
    }

    private fun setRounds(rounds: List<Round>) {
        state = state.copy(rounds = rounds)
        kv.set("rounds", JsonArray(rounds.map(BackupCodec::roundToJson)).toString())
    }

    fun setLocked(on: Boolean) { state = state.copy(locked = on) }

    // Service details

    fun editDetails(edit: (ServiceDetails) -> ServiceDetails) {
        state = state.copy(details = edit(state.details))
        kv.set("details", state.details.toJson().toString())
    }

    /** Offer the parish and celebrant used last (if still listed). */
    fun prepareDetails() = editDetails { d ->
        d.copy(
            parish = d.parish.ifEmpty { lastParish.takeIf { it in state.parishes }.orEmpty() },
            celebrant = d.celebrant.ifEmpty { lastCelebrant.takeIf { it in state.celebrants }.orEmpty() },
        )
    }

    // Records

    /** Save the service in progress, then start fresh details for the next one. */
    fun saveRecord() {
        val d = state.details
        if (state.locked) return
        val record = AttendanceRecord(
            date = Dates.long(d.date, Locale.getDefault()), isoDate = d.isoDate, service = d.service.trim(), parish = d.parish,
            celebrant = d.celebrant, coCelebrants = d.coCelebrants(fromList = state.celebrants.isNotEmpty()), sermon = d.sermon,
            scripture = d.scripture, rounds = state.rounds, totalMale = state.grandMale, totalFemale = state.grandFemale,
            notes = d.notes, savedAt = now(), offertory = state.offertory.takeIf { !it.isEmpty },
        )
        setRecords(listOf(record) + state.records)
        clearRounds()
        newOffertorySheet()
        if (d.parish.isNotEmpty()) lastParish = d.parish
        if (d.celebrant.isNotEmpty()) lastCelebrant = d.celebrant
        kv.set("last_parish", lastParish)
        kv.set("last_celebrant", lastCelebrant)
        editDetails { it.nextService(today()) }
        prepareDetails()
    }

    fun deleteRecord(id: String) = setRecords(state.records.filter { it.id != id })
    fun clearAllRecords() = setRecords(emptyList())

    private fun setRecords(records: List<AttendanceRecord>) {
        state = state.copy(records = records)
        kv.set("records", JsonArray(records.map { BackupCodec.recordToJson(it, withId = true) }).toString())
    }

    // Offertory

    fun editOffertory(edit: (Offertory) -> Offertory) {
        state = state.copy(offertory = edit(state.offertory))
        kv.set("offertory", state.offertory.toJson().toString())
    }

    /** An empty sheet for the next service; the currency and venue stay. */
    fun newOffertorySheet() = editOffertory { Offertory.empty(it.currency, it.venue) }

    /** Switch the sheet's currency and remember the choice. */
    fun setOffertoryCurrency(code: String) {
        if (OffertoryCurrency.find(code) == null || state.offertory.isReadOnly) return
        editOffertory { it.changingCurrency(code) }
        kv.set("currency", code)
    }

    /** Church name printed on the offertory sheet: the parish used last, or the only saved parish. */
    val offertoryChurchName: String
        get() = state.details.parish.ifEmpty { lastParish.ifEmpty { state.parishes.singleOrNull().orEmpty() } }

    // Names

    fun addCelebrant(name: String) = setCelebrants(added(state.celebrants, name))
    fun addParish(name: String) = setParishes(added(state.parishes, name))

    private fun added(list: List<String>, name: String) =
        if (name.isBlank()) list else (list + name.trim()).distinct().sorted()

    fun deleteCelebrant(name: String) {
        setCelebrants(state.celebrants - name)
        // Don't leave a deleted name selected in the service details.
        editDetails {
            it.copy(celebrant = if (it.celebrant == name) "" else it.celebrant, selectedCoCelebrants = it.selectedCoCelebrants - name)
        }
    }

    fun deleteParish(name: String) {
        setParishes(state.parishes - name)
        editDetails { if (it.parish == name) it.copy(parish = "") else it }
    }

    private fun setCelebrants(names: List<String>) {
        state = state.copy(celebrants = names)
        kv.set("celebrants", namesJson(names))
    }

    private fun setParishes(names: List<String>) {
        state = state.copy(parishes = names)
        kv.set("parishes", namesJson(names))
    }

    private fun namesJson(names: List<String>) = JsonArray(names.map(::JsonPrimitive)).toString()

    // Settings

    fun setLanguage(language: AppLanguage) {
        AppLanguage.current = language
        state = state.copy(language = language)
        kv.set("language", language.code)
    }

    fun setStatisticsParish(parish: String) {
        state = state.copy(statisticsParish = parish)
        kv.set("statistics_parish", parish)
    }

    // Backup and export

    fun exportBackup(): String = BackupCodec.encode(state.records, state.celebrants, state.parishes, now())

    /** Merges a backup file (from this app, the web app or the iPhone app). Returns how many records were added or replaced. */
    fun importBackup(bytes: ByteArray): Int {
        val merged = BackupCodec.merge(state.records, state.celebrants, state.parishes, BackupCodec.decode(bytes))
        setRecords(merged.records)
        setCelebrants(merged.celebrants)
        setParishes(merged.parishes)
        return merged.changed
    }

    fun exportCsv(): String = buildString {
        val columns = OffertoryColumn.entries
        append("Date,Service,Parish,Celebrant,Co-Celebrants,Sermon,Scripture,Male,Female,Total,Rounds,Notes,")
        append("Offertory Currency,${columns.joinToString(",") { "Offertory: ${it.title}" }},Offertory Total\n")
        for (r in state.records) {
            // Text cells are guarded so a spreadsheet can't run them as formulas.
            val text = listOf(r.date, r.service, r.parish, r.celebrant, r.coCelebrants, r.sermon, r.scripture).map(BackupCodec::csvCell)
            val money = r.offertory?.let { s ->
                listOf(s.currency) + (columns.map { s.total(it) } + s.totalMinor).map { OffertoryMoney.decimal(it, s.currencyInfo) }
            } ?: List(columns.size + 2) { "" }
            append((text + listOf(r.totalMale, r.totalFemale, r.total, r.rounds.size) + BackupCodec.csvCell(r.notes) + money).joinToString(","))
            append("\n")
        }
    }

    // Loading

    private fun json(key: String): JsonElement? =
        try { kv.get(key)?.let(Json::parseToJsonElement) } catch (_: IllegalArgumentException) { null }

    private fun load() {
        val language = AppLanguage.find(kv.get("language"))
        AppLanguage.current = language
        lastParish = kv.get("last_parish").orEmpty()
        lastCelebrant = kv.get("last_celebrant").orEmpty()
        state = AppState(
            male = maxOf(0, kv.get("live_male")?.toIntOrNull() ?: 0),
            female = maxOf(0, kv.get("live_female")?.toIntOrNull() ?: 0),
            rounds = BackupCodec.roundsFromJson(json("rounds")),
            records = json("records").list().mapNotNull { BackupCodec.recordFromJson(it, own = true) },
            celebrants = json("celebrants").names(),
            parishes = json("parishes").names(),
            details = json("details")?.let(ServiceDetails::fromJson) ?: ServiceDetails(date = today()),
            offertory = Offertory.fromJson(json("offertory")) ?: Offertory.empty(preferredCurrency()),
            language = language,
            statisticsParish = kv.get("statistics_parish").orEmpty(),
        )
        startDay()
        prepareDetails()
    }

    /** The app is on screen again, perhaps days later without having been closed. */
    fun onForeground() {
        if (lastDay != today()) startDay()
    }

    /** Carry on a service that is in progress; otherwise start from today with the usual parish and celebrant. */
    private fun startDay() {
        lastDay = today()
        if (!state.serviceInProgress && state.details.date != today()) editDetails { it.nextService(today()) }
    }

    /** The currency to start with: the last one chosen, else the phone's region's, else Kuwaiti Dinar. */
    private fun preferredCurrency(): String {
        val local = try { java.util.Currency.getInstance(Locale.getDefault())?.currencyCode } catch (_: IllegalArgumentException) { null }
        return listOf(kv.get("currency"), local).firstNotNullOfOrNull(OffertoryCurrency::find)?.code ?: OffertoryCurrency.fallback.code
    }
}
