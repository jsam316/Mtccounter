package com.mtc.counter

import android.content.Intent
import com.mtc.counter.core.AppLanguage
import com.mtc.counter.core.AppStore
import com.mtc.counter.core.Offertory
import com.mtc.counter.core.OffertoryColumn
import com.mtc.counter.core.OffertorySignature
import com.mtc.counter.core.StatisticsPeriod
import java.time.LocalDate

/**
 * Debug builds only: options used by android/screenshots.sh to photograph every
 * screen with sample data, which is never saved.
 *
 *   --ez sample true       fill the app with sample data
 *   --es tab <name>        open counter, offertory, history or settings
 *   --es show <name>       open details, save or record
 *   --es lang ml           Malayalam
 *   --ez locked true       turn the counting lock on
 *   --ez signed true       both people have signed the offertory
 *   --ez year true         statistics for the year, not the month
 */
fun startOptions(intent: Intent?): StartOptions {
    if (intent?.getBooleanExtra("sample", false) != true) return StartOptions()
    val show = intent.getStringExtra("show")
    return StartOptions(
        tab = Tab.entries.firstOrNull { it.name.equals(intent.getStringExtra("tab"), ignoreCase = true) } ?: Tab.COUNTER,
        showDetails = show == "details",
        showSave = show == "save",
        showFirstRecord = show == "record",
        statisticsPeriod = if (intent.getBooleanExtra("year", false)) StatisticsPeriod.year(2026) else StatisticsPeriod.month(2026, 11),
        sample = { store ->
            fillWithSampleData(store)
            if (intent.getBooleanExtra("signed", false)) for (i in 0..1) store.editOffertory { it.withSignature(i, ::sign) }
            if (intent.getStringExtra("lang") == "ml") store.setLanguage(AppLanguage.MALAYALAM)
            store.setLocked(intent.getBooleanExtra("locked", false))
        },
    )
}

private fun sign(s: OffertorySignature) = s.withName("Thomas Mathew").withColor("navy")
    .plusStroke(listOf(80, 600, 200, 250, 330, 700, 460, 300, 600, 650, 760, 380))

private const val PARISH = "St. Thomas Mar Thoma Church - Kuwait"

private fun fillWithSampleData(store: AppStore) {
    store.addParish(PARISH)
    store.addParish("Ebenezer")
    store.addCelebrant("Rev. Thomas Mathew")
    store.addCelebrant("Rev. John Varghese")

    fun service(iso: String, male: Int, female: Int, parish: String, vararg notes: Pair<String, Int>) {
        store.editDetails { it.copy(date = LocalDate.parse(iso), parish = parish, celebrant = "Rev. Thomas Mathew",
            sermon = "The Good Shepherd", book = "John", chapter = 10, verseFrom = "11", verseTo = "16") }
        store.addMale(male)
        store.addFemale(female)
        store.setOffertoryCurrency("KWD")
        store.editOffertory { sheet ->
            notes.fold(sheet.withVenue("NECK - Hall of Peace")) { s, (label, n) -> s.withUnits(n, OffertoryColumn.OFFERTORY, label) }
                .withSignature(0, ::sign)
        }
        store.saveRecord()
    }
    service("2025-11-04", 70, 88, PARISH, "20" to 4, "1" to 15)
    service("2026-10-20", 80, 95, PARISH, "20" to 5, "1" to 9)
    service("2026-10-27", 74, 92, PARISH, "20" to 3, "10" to 4, "1" to 20)
    service("2026-11-03", 78, 99, PARISH, "20" to 4, "10" to 3, "1" to 12)
    service("2026-11-08", 31, 40, "Ebenezer", "10" to 4, "5" to 3)

    store.editDetails { it.copy(date = LocalDate.of(2026, 11, 10), service = "Morning", parish = PARISH, celebrant = "Rev. Thomas Mathew",
        sermon = "The Good Shepherd", book = "John", chapter = 10, verseFrom = "11", verseTo = "16") }
    for ((male, female) in listOf(42 to 51, 38 to 47)) {
        store.addMale(male)
        store.addFemale(female)
        store.addRound()
    }
    store.addMale(6)
    store.addFemale(9)
    store.editOffertory {
        listOf("10" to 2, "1" to 36, "0.500" to 23, "0.250" to 18, "0.100" to 1, "0.050" to 2)
            .fold(Offertory.empty("KWD", "NECK - Hall of Peace")) { s, (label, n) -> s.withUnits(n, OffertoryColumn.OFFERTORY, label) }
            .withSpecialLabel("Harvest")
            .withUnits(2, OffertoryColumn.BIRTHDAY, "5").withUnits(4, OffertoryColumn.WEDDING, "10")
            .withUnits(2, OffertoryColumn.SPECIAL, "20").withUnits(6, OffertoryColumn.SPECIAL, "10")
    }
}
