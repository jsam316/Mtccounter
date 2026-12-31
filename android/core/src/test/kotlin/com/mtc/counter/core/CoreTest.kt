package com.mtc.counter.core

import java.time.Instant
import java.time.LocalDate
import java.util.Locale
import kotlin.test.AfterTest
import kotlin.test.BeforeTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertFalse
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.test.assertTrue

// The same samples and expectations as the web app's tests and
// tools/swift-tests/main.swift, so the three apps agree.

private class MemoryStore : KeyValueStore {
    val values = HashMap<String, String>()
    override fun get(key: String) = values[key]
    override fun set(key: String, value: String) { values[key] = value }
}

class CoreTest {
    private val savedLocale = Locale.getDefault()

    @BeforeTest fun english() {
        Locale.setDefault(Locale.US)
        AppLanguage.current = AppLanguage.ENGLISH
    }

    @AfterTest fun restore() = Locale.setDefault(savedLocale)

    private val t0 = Instant.ofEpochSecond(1_790_000_000)
    private val kwd = OffertoryCurrency.find("KWD")!!
    private val inr = OffertoryCurrency.find("INR")!!

    private fun sheet(currency: String, vararg cells: Triple<OffertoryColumn, String, Int>, venue: String = "") =
        cells.fold(Offertory.empty(currency, venue)) { s, (c, label, n) -> s.withUnits(n, c, label) }

    /** The church's own filled-in sheet of 10 November 2026. */
    private val sample = sheet(
        "KWD",
        Triple(OffertoryColumn.OFFERTORY, "10", 2), Triple(OffertoryColumn.OFFERTORY, "1", 36),
        Triple(OffertoryColumn.OFFERTORY, "0.500", 23), Triple(OffertoryColumn.OFFERTORY, "0.250", 18),
        Triple(OffertoryColumn.OFFERTORY, "0.100", 1), Triple(OffertoryColumn.OFFERTORY, "0.050", 2),
        Triple(OffertoryColumn.BIRTHDAY, "5", 2), Triple(OffertoryColumn.WEDDING, "10", 4),
        Triple(OffertoryColumn.SPECIAL, "20", 2), Triple(OffertoryColumn.SPECIAL, "10", 6),
        venue = "NECK - Hall of Peace",
    ).withSpecialLabel("Family Day")
    private val second = sheet(
        "KWD", Triple(OffertoryColumn.OFFERTORY, "20", 3), Triple(OffertoryColumn.OFFERTORY, "0.500", 1),
        Triple(OffertoryColumn.UPAKOSHANAM, "5", 2),
    )
    private val rupees = sheet("INR", Triple(OffertoryColumn.OFFERTORY, "500", 4), Triple(OffertoryColumn.OFFERTORY, "100", 5))
    private val stroke = listOf(100, 500, 300, 200)

    private fun record(
        iso: String, male: Int, female: Int, parish: String = "St. Thomas", service: String = "",
        sheet: Offertory? = null, savedAt: Instant = t0,
    ) = AttendanceRecord(
        date = Dates.long(LocalDate.parse(iso), Locale.US), isoDate = iso, service = service, parish = parish, celebrant = "Rev. A",
        totalMale = male, totalFemale = female, savedAt = savedAt, offertory = sheet,
    )

    // Money

    @Test fun currencies() {
        assertEquals(17, OffertoryData.currencies.size)
        assertEquals(listOf(500L, 20000L, 5L), listOf("0.500", "20", "0.005").map(kwd::minorUnits))
        assertEquals(50000, inr.minorUnits("500"))
        for (c in OffertoryData.currencies) {
            val values = c.denominations.map(c::minorUnits)
            assertEquals(values.distinct().sortedDescending(), values, c.code)
            assertTrue(values.all { it > 0 }, c.code)
        }
    }

    @Test fun totals() {
        val totals = sample.printedColumns.map { OffertoryMoney.format(sample.total(it), kwd) }
        assertEquals(listOf("72.200", "10.000", "40.000", "100.000"), totals)
        assertEquals("KWD 222.200", OffertoryMoney.plain(sample.totalMinor, kwd))
        assertEquals(12, sample.totalUnits("10"))
        val huge = OffertoryColumn.entries.fold(Offertory.empty("INR")) { s, c -> s.withUnits(99999, c, "500") }
        assertEquals(6L * 99999 * 50000, huge.totalMinor, "too big for 32 bits")
    }

    @Test fun moneyAsText() {
        assertEquals("1,250.50", OffertoryMoney.format(125050, inr))
        assertEquals("12,345,678.90", OffertoryMoney.format(1234567890, inr))
        assertEquals("1250.50", OffertoryMoney.decimal(125050, inr))
        assertEquals("Two hundred and twenty-two Kuwaiti Dinars and 200/1000 fils", OffertoryMoney.inWords(222200, kwd))
        assertEquals("One Kuwaiti Dinar only", OffertoryMoney.inWords(1000, kwd))
        assertEquals("One thousand two hundred and fifty Indian Rupees and 50/100 paise", OffertoryMoney.inWords(125050, inr))
        assertEquals("Zero Kuwaiti Dinars and 500/1000 fils", OffertoryMoney.inWords(500, kwd))
        assertEquals("one thousand and five", OffertoryMoney.words(1005))
        assertEquals("twelve thousand three hundred and forty-five", OffertoryMoney.words(12345))
        assertEquals("two million", OffertoryMoney.words(2_000_000))
    }

    @Test fun printedSheet() {
        val r = sample.report("St. Thomas Mar Thoma Church - Kuwait", "2026-11-10")
        assertEquals("ST. THOMAS MAR THOMA CHURCH - KUWAIT", r.church)
        assertEquals("10 November 2026", r.date)
        assertEquals(listOf("OFFERTORY", "BIRTHDAY", "WEDDING", "FAMILY DAY", "TOTAL"), r.columns)
        assertEquals(listOf("UNIT", "KWD", "FILS"), r.subheads)
        assertEquals(
            OffertoryReport.Row("10", listOf(
                OffertoryReport.Cell("2", "20", "000"), OffertoryReport.Cell(), OffertoryReport.Cell("4", "40", "000"),
                OffertoryReport.Cell("6", "60", "000"), OffertoryReport.Cell("12", "120", "000"),
            )), r.rows[1])
        assertEquals(listOf("72.200", "10.000", "40.000", "100.000", "222.200"), r.totals.map { it.major + "." + it.minor })
        assertEquals("(Amount in words) Kuwaiti Dinar :", r.wordsLabel)
        assertEquals("MAR THOMA CHURCH", Offertory.empty().report("  ", "bad").church)
        val more = sample.withUnits(1, OffertoryColumn.FAMILY_DAY, "20").withUnits(4, OffertoryColumn.UPAKOSHANAM, "5")
        assertEquals(7, more.report("", "").rows[0].cells.size)
        assertEquals("Total offertory: KWD 222.200", sample.summaryLines().last())
    }

    @Test fun countingRules() {
        val s = sheet(
            "KWD", Triple(OffertoryColumn.OFFERTORY, "7", 5), Triple(OffertoryColumn.OFFERTORY, "20", -3),
            Triple(OffertoryColumn.OFFERTORY, "10", 1_000_000),
        )
        assertEquals(mapOf("offertory" to mapOf("10" to Offertory.MAX_UNITS)), s.counts)
        assertTrue(s.withUnits(0, OffertoryColumn.OFFERTORY, "10").isEmpty)
        val asInr = sample.changingCurrency("INR")
        assertEquals(listOf(2, 0), listOf("10", "0.500").map { asInr.units(OffertoryColumn.OFFERTORY, it) })
        assertTrue(sample.losesCounts("INR"))
        assertFalse(Offertory.empty().losesCounts("INR"))
    }

    // Signatures and the lock

    @Test fun oneSignatureLocksUntilClearedAndBothLockForGood() {
        val one = sample.withSignature(0) { it.plusStroke(stroke) }
        assertTrue(one.isReadOnly && !one.locked)
        assertEquals(sample.counts, one.withUnits(77, OffertoryColumn.OFFERTORY, "20").counts)
        assertEquals("NECK - Hall of Peace", one.withVenue("x").venue)
        val cleared = one.withSignature(0) { it.cleared() }
        assertEquals(77, cleared.withUnits(77, OffertoryColumn.OFFERTORY, "20").units(OffertoryColumn.OFFERTORY, "20"))

        val both = one.withSignature(1) { it.plusStroke(stroke) }
        assertTrue(both.locked)
        val wiped = both.withSignature(0) { it.cleared() }.withSignature(1) { it.cleared() }
        assertTrue(wiped.isReadOnly && !wiped.isSigned)
        assertEquals(sample.counts, wiped.withUnits(77, OffertoryColumn.OFFERTORY, "20").counts)
        assertEquals(wiped, wiped.changingCurrency("INR"))
        assertEquals(wiped, Offertory.fromJson(wiped.toJson()), "the lock is stored")
        assertFalse(Offertory.empty().withSignature(0) { it.plusStroke(stroke) }.isSigned, "an empty sheet can't be signed")
    }

    @Test fun badSignatureDataIsCleaned() {
        val s = OffertorySignature.of("x".repeat(100), listOf(listOf(-5, 2000, 7, 11, 9), listOf(1), emptyList(), listOf(3, 4)), "yellow")
        assertEquals(listOf(listOf(0, 1000, 7, 11), listOf(3, 4)), s.strokes)
        assertEquals("black" to 60, s.color to s.name.length)
        assertEquals(OffertorySignature.MAX_STROKES, OffertorySignature.of(strokes = List(500) { listOf(1, 2) }).strokes.size)
    }

    // Records, details and backups

    @Test fun serviceDetails() {
        val d = ServiceDetails(date = LocalDate.of(2026, 11, 10), service = " Morning ", parish = "St. Thomas", book = "Psalms", chapter = 23)
        assertEquals("Tue, Nov 10 · Morning · St. Thomas", d.recap())
        assertEquals("Psalms 23", d.scripture)
        assertEquals("Psalms 23:1", d.copy(verseFrom = "1", verseTo = "1").scripture)
        assertEquals("Psalms 23:1-6", d.copy(verseFrom = "1", verseTo = "6").scripture)
        val co = d.copy(selectedCoCelebrants = listOf("Rev. B", "Rev. A"), coCelebrantsText = "typed")
        assertEquals("", co.coCelebrants(true))
        assertEquals("Rev. A, Rev. B", co.copy(coCelebrantsEnabled = true).coCelebrants(true))
        assertEquals("typed", co.copy(coCelebrantsEnabled = true).coCelebrants(false))
        assertEquals(co, ServiceDetails.fromJson(co.toJson()))
        assertEquals(1, ServiceDetails.fromJson(kotlinx.serialization.json.Json.parseToJsonElement("""{"service":5,"chapter":-3}""")).chapter)
    }

    private fun decode(json: String) = BackupCodec.decode(json.toByteArray())

    @Test fun readsTheWebAppsBackup() {
        val local = listOf(record("2026-10-04", 40, 50, service = "Morning"), record("2026-09-06", 30, 35))
        val web = decode(
            """{"version":"1.0","exportedAt":"2026-10-08T07:00:00.000Z","app":"MTC Counter","data":{"mtcHistory":[
              {"date":"2026-10-04","service":"morning ","parishName":"St. Thomas","celebrant":"Rev. A","male":45,"female":55,"total":100,
               "rounds":[],"timestamp":"2027-10-04T12:00:00.000Z"},
              {"date":"2026-10-04","service":"Evening","male":"10","female":12,"timestamp":"2026-10-04T18:00:00.000Z"}],
              "savedCelebrants":["Rev. A","Rev. C"],"savedParishes":["Ebenezer"]}}""")
        val merged = BackupCodec.merge(local, listOf("Rev. A", "Rev. B"), listOf("St. Thomas"), web)
        assertEquals(3, merged.records.size)
        assertEquals(2, merged.changed)
        assertEquals(100, merged.records.first { it.service == "morning" }.total)
        assertEquals(22, merged.records.first { it.service == "Evening" }.total)
        assertEquals(listOf("Rev. A", "Rev. B", "Rev. C"), merged.celebrants)

        val older = decode("""{"app":"MTC Counter","data":{"mtcHistory":[{"date":"2026-10-04","service":"Morning","male":1,"female":1,"timestamp":"2020-01-01T00:00:00Z"}]}}""")
        assertEquals(0, BackupCodec.merge(local, emptyList(), emptyList(), older).changed)
    }

    @Test fun backupRoundTrip() {
        val signed = sample.withSignature(0) { it.withName("Thomas").withColor("navy").plusStroke(stroke) }
        val r = record("2026-11-10", 86, 107, sheet = signed).copy(notes = "n", scripture = "John 10:11-16", rounds = listOf(Round(3, 4, t0)))
        val text = BackupCodec.encode(listOf(r), listOf("Rev. A"), listOf("St. Thomas"), t0)
        assertTrue("\"parishName\": \"St. Thomas\"" in text && "\"totalMinor\": 222200" in text)
        val back = decode(text).records.single()
        assertEquals(r.copy(id = back.id, rounds = back.rounds), back)
        assertEquals(3 to 4, back.rounds.single().let { it.male to it.female })
    }

    @Test fun hostileBackup() {
        val b = decode(
            """{"version":"1.0","app":"MTC Counter","data":{"mtcHistory":[
              {"date":"2026-11-17","service":{"x":1},"parishName":"=HYPERLINK(1)","celebrant":"A\u0000B\u0007C","sermon":"${"s".repeat(900)}",
               "male":"5","female":-9,"total":1e308,"rounds":[{"male":"x"},{"male":1,"female":2},7],"timestamp":"junk",
               "offertory":{"currency":"KWD","totalMinor":9e15,"locked":"yes","signatures":[{"name":"A","color":"red;x","strokes":[[1,2,99999,-5],"x",[5]]}],
                 "counts":{"offertory":{"20":3,"0.500":"3","7":99,"10":-4},"bogus":{"20":5},"wedding":7}}},
              {"date":12345}, null, "junk", {"service":"no date"}, {"date":"   ","male":1,"female":1}],
              "savedCelebrants":["Rev. A",7,null,"  ","Rev. A"],"savedParishes":"not a list"}}""")
        val r = b.records.single()
        assertEquals(listOf("", "ABC", 200), listOf(r.service, r.celebrant, r.sermon.length))
        assertEquals(listOf(5, 0, 5), listOf(r.totalMale, r.totalFemale, r.total))
        assertEquals(3, r.rounds.single().total)
        assertEquals(61500, r.offertory!!.totalMinor)
        assertEquals(listOf(listOf(1, 2, 1000, 0)), r.offertory!!.signatures[0].strokes)
        assertEquals(listOf("Rev. A") to emptyList(), b.celebrants to b.parishes)

        assertFailsWith<NotAnMtcBackup> { decode("""{"app":"Other","data":{"mtcHistory":[]}}""") }
        assertFailsWith<NotAnMtcBackup> { decode("junk {") }
        assertFailsWith<NotAnMtcBackup> { decode("[".repeat(100_000)) }
        assertFailsWith<BackupTooLarge> { BackupCodec.decode(ByteArray(BackupCodec.MAX_FILE_BYTES + 1)) }
    }

    @Test fun importKeepsTwoServicesSavedUnderOneName() {
        val two = listOf(record("2026-10-04", 1, 1), record("2026-10-04", 2, 2))
        assertEquals(2, BackupCodec.merge(two, emptyList(), emptyList(), Backup(emptyList(), emptyList(), emptyList())).records.size)
    }

    @Test fun csvCannotRunFormulas() {
        assertEquals("\"He said \"\"hi\"\"\"", BackupCodec.csvCell("He said \"hi\""))
        for (start in listOf("=", "+", "-", "@", "\t", "\r")) assertTrue(BackupCodec.csvCell(start + "cmd").startsWith("\"'"))
    }

    // Statistics

    @Test fun attendanceStatistics() {
        val history = listOf(
            record("2026-10-04", 40, 50), record("2026-10-04", 10, 12, service = "Evening"), record("2026-10-11", 42, 48),
            record("2026-10-11", 20, 25, parish = "Ebenezer"), record("2026-09-06", 30, 35), record("2026-09-13", 31, 36),
            record("2025-10-05", 35, 40), record("2026-03-01", 25, 30, parish = "Not specified"),
        )
        val october = StatisticsPeriod.month(2026, 10)
        assertEquals(7, Statistics.filter(history, StatisticsPeriod.year(2026)).size)
        assertEquals(8, Statistics.filter(history, StatisticsPeriod.ALL).size)
        assertEquals(listOf("Ebenezer", "St. Thomas"), Statistics.parishes(history))
        val s = Statistics(history, october, "St. Thomas")
        assertEquals(listOf(3, 202, 92, 110, 67), s.attendance.run { listOf(services, total, male, female, average) })
        assertEquals("2026-10-04" to "Evening", s.attendance.highest?.isoDate to s.attendance.lowest?.service)
        assertEquals(listOf(2, -11), s.attendanceChanges.map { it.percent })
        assertNull(s.offertory)
        assertNull(Statistics(emptyList(), october).attendance.highest)
        assertEquals(-2, Statistics.percentChange(39, 40))
        assertEquals(3, Statistics.percentChange(41, 40))
        assertNull(Statistics.percentChange(50, 0))
    }

    @Test fun periods() {
        val october = StatisticsPeriod.month(2026, 10)
        assertEquals(StatisticsPeriod.month(2025, 12), StatisticsPeriod.month(2026, 1).shifted(-1))
        assertEquals(StatisticsPeriod.month(2027, 1), StatisticsPeriod.month(2026, 12).shifted(1))
        assertEquals("October 2026", october.label(Locale.US))
        assertEquals(listOf("Sep", "Oct 2025"), october.comparisons.map { it.label(Locale.US) })
        assertTrue(StatisticsPeriod.ALL.comparisons.isEmpty())
    }

    @Test fun offertoryStatistics() {
        val october = sheet("KWD", Triple(OffertoryColumn.OFFERTORY, "20", 5))
        val history = listOf(
            record("2026-11-10", 40, 50, sheet = sample), record("2026-11-17", 40, 50, sheet = second), record("2026-11-24", 40, 50),
            record("2026-11-29", 40, 50, sheet = rupees), record("2026-10-06", 40, 50, sheet = october),
        )
        val november = StatisticsPeriod.month(2026, 11)
        val s = Statistics(history, november)
        assertEquals(listOf("KWD", "INR"), s.currencies)
        val f = assertNotNull(s.offertory)
        assertEquals(listOf(292700L, 146350L, 222200L, 70500L), f.summary.run { listOf(total, average, highest, lowest) })
        assertEquals("2026-11-10" to "2026-11-17", f.highestDate to f.lowestDate)
        assertEquals(listOf(46), f.changes.map { it.percent })
        assertEquals(45, f.summary.share(OffertoryColumn.OFFERTORY))
        assertTrue(OffertoryColumn.UPAKOSHANAM in f.summary.columnsShown && OffertoryColumn.FAMILY_DAY !in f.summary.columnsShown)
        assertEquals(250000, Statistics(history, november, currency = "INR").offertory!!.summary.total)
    }

    @Test fun olderWrittenDates() {
        val r = AttendanceRecord(date = "September 6, 2026", totalMale = 1, totalFemale = 1, savedAt = t0)
        assertEquals("2026-09-06", r.resolvedIsoDate)
        assertNull(r.copy(date = "sometime").resolvedIsoDate)
    }

    // The store

    private val monday = LocalDate.of(2026, 11, 9)

    @Test fun aServiceSurvivesTheAppClosingAndIsSaved() {
        val kv = MemoryStore()
        val a = AppStore(kv, { monday }, { t0 })
        a.addParish(" St. Thomas "); a.addCelebrant("Rev. B"); a.addCelebrant("Rev. A"); a.addCelebrant("Rev. A")
        a.editDetails { it.copy(parish = "St. Thomas", celebrant = "Rev. A", service = "Morning", notes = "n".repeat(3000)) }
        a.addMale(1); a.addMale(1); a.addFemale(1); a.addRound(); a.addRound(); a.addMale(1); a.addFemale(-1)
        a.setOffertoryCurrency("KWD")
        a.editOffertory { it.withUnits(3, OffertoryColumn.OFFERTORY, "20").withVenue("Hall") }

        // Closed, and opened again the next day with the service still going.
        val b = AppStore(kv, { monday.plusDays(1) }, { t0 })
        assertEquals(listOf(1, 0, 4, 1), b.state.run { listOf(male, female, grandTotal, rounds.size) })
        assertEquals(monday, b.state.details.date)
        assertEquals(60000, b.state.offertory.totalMinor)
        assertEquals("St. Thomas", b.offertoryChurchName)

        b.setLocked(true); b.saveRecord()
        assertTrue(b.state.records.isEmpty(), "nothing is saved while locked")
        b.setLocked(false); b.saveRecord()
        assertEquals(0, b.state.grandTotal)
        assertTrue(b.state.offertory.isEmpty && b.state.offertory.venue == "Hall")
        assertEquals("St. Thomas" to "Rev. A", b.state.details.parish to b.state.details.celebrant)
        assertEquals("" to monday.plusDays(1), b.state.details.service to b.state.details.date)

        val c = AppStore(kv, { monday.plusDays(7) }, { t0 })
        val saved = c.state.records.single()
        assertEquals(b.state.records.single().id, saved.id)
        assertEquals(listOf("November 9, 2026", "Morning", 4, 1), saved.run { listOf(date, service, total, rounds.size) })
        assertEquals(3000, saved.notes.length, "this app's own notes are never cut")
        assertEquals(monday.plusDays(7), c.state.details.date)
        assertEquals(Offertory.empty().signatures, saved.offertory!!.signatures)

        c.deleteParish("St. Thomas"); c.deleteCelebrant("Rev. A")
        assertEquals("" to "", c.state.details.parish to c.state.details.celebrant)
        c.clearAllRecords()
        assertTrue(AppStore(kv).state.records.isEmpty())
    }

    @Test fun aNewDayStartsFreshUnlessAServiceIsInProgress() {
        var day = monday
        val a = AppStore(MemoryStore(), { day }, { t0 })
        a.editDetails { it.copy(date = monday.plusDays(6), sermon = "S") }
        a.onForeground()
        assertEquals("S", a.state.details.sermon, "coming back the same day changes nothing")
        a.addMale(1); day = monday.plusDays(1); a.onForeground()
        assertEquals("S", a.state.details.sermon, "nor does a new day while counting")
        a.addMale(-1); day = monday.plusDays(2); a.onForeground()
        assertEquals(day to "", a.state.details.date to a.state.details.sermon)
    }

    @Test fun damagedStorageStillOpens() {
        val kv = MemoryStore()
        for (k in listOf("live_male", "rounds", "records", "celebrants", "details", "offertory", "language", "currency")) kv.set(k, "{junk")
        assertEquals(0, AppStore(kv).state.grandTotal)
    }

    @Test fun csv() {
        val a = AppStore(MemoryStore(), { monday }, { t0 })
        a.setOffertoryCurrency("KWD")
        a.editDetails { it.copy(parish = "=1+1") }
        a.addMale(1)
        a.editOffertory { sample }
        a.saveRecord()
        val (head, row) = a.exportCsv().trim().lines()
        assertEquals(20, head.split(",").size)
        assertEquals("\"November 9, 2026\",\"\",\"'=1+1\",\"\",\"\",\"\",\"\",1,0,1,0,\"\",KWD,72.200,10.000,40.000,100.000,0.000,0.000,222.200", row)
    }

    @Test fun malayalamOnScreenTheSameDataUnderneath() {
        val a = AppStore(MemoryStore(), { monday }, { t0 })
        a.addMale(4); a.addFemale(5); a.saveRecord()
        val r = a.state.records.single()
        a.setLanguage(AppLanguage.MALAYALAM)
        assertEquals("പുരുഷൻ", tr("Male"))
        assertTrue(tr("Total") != tr("Total", context = "offertory"))
        assertEquals("Not translated 1", tr("Not translated {n}", "n" to 1))
        assertTrue("നവംബർ" in r.shownDate, r.shownDate)
        assertEquals("November 9, 2026", r.date)
        assertEquals("ജന്മദിനം", sample.shownTitle(OffertoryColumn.BIRTHDAY))
        assertEquals("Family Day", sample.shownTitle(OffertoryColumn.SPECIAL).let { if (it == tr("Family Day")) "Family Day" else it })
        assertTrue(r.shareText.startsWith(tr("MTC Attendance")))
    }
}
