package com.mtc.counter

import android.net.Uri
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowLeft
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowRight
import androidx.compose.material.icons.filled.Business
import androidx.compose.material.icons.filled.DeleteForever
import androidx.compose.material.icons.filled.FileDownload
import androidx.compose.material.icons.filled.FileUpload
import androidx.compose.material.icons.filled.PersonAdd
import androidx.compose.material.icons.filled.PictureAsPdf
import androidx.compose.material.icons.filled.TableChart
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.SegmentedButton
import androidx.compose.material3.SegmentedButtonDefaults
import androidx.compose.material3.SingleChoiceSegmentedButtonRow
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import com.mtc.counter.core.AppLanguage
import com.mtc.counter.core.AppState
import com.mtc.counter.core.AppStore
import com.mtc.counter.core.BackupCodec
import com.mtc.counter.core.BackupTooLarge
import com.mtc.counter.core.Dates
import com.mtc.counter.core.NotAnMtcBackup
import com.mtc.counter.core.OffertoryCurrency
import com.mtc.counter.core.OffertoryMoney
import com.mtc.counter.core.PeriodKind
import com.mtc.counter.core.Statistics
import com.mtc.counter.core.StatisticsPeriod
import com.mtc.counter.core.shownDate
import com.mtc.counter.core.tr
import java.io.IOException
import java.time.LocalDate
import kotlin.math.abs

@Composable
fun SettingsScreen(state: AppState, store: AppStore, start: StartOptions) {
    val context = LocalContext.current
    val share = rememberSharing()
    var managing by rememberSaveable { mutableStateOf("") }
    var askClear by rememberSaveable { mutableStateOf(false) }
    var message by rememberSaveable { mutableStateOf<String?>(null) }

    val saveBackup = rememberLauncherForActivityResult(ActivityResultContracts.CreateDocument("application/json")) { uri: Uri? ->
        if (uri != null) message = try {
            // "wt": a longer file being replaced must not leave its end behind.
            (context.contentResolver.openOutputStream(uri, "wt") ?: throw IOException()).use { it.write(store.exportBackup().toByteArray()) }
            tr("The backup was saved.")
        } catch (e: Exception) { // each app that stores files fails in its own way
            tr("The backup couldn't be created: {error}", "error" to e.localizedMessage.orEmpty())
        }
    }
    val openBackup = rememberLauncherForActivityResult(ActivityResultContracts.OpenDocument()) { uri: Uri? ->
        if (uri != null) message = try {
            // One byte more than allowed is enough to tell that a file is too large.
            val bytes = (context.contentResolver.openInputStream(uri) ?: throw IOException()).use { it.readUpTo(BackupCodec.MAX_FILE_BYTES + 1) }
            when (val changed = store.importBackup(bytes)) {
                0 -> tr("Nothing new: everything in this backup is already here.")
                1 -> tr("Merged 1 record from the backup.")
                else -> tr("Merged {n} records from the backup.", "n" to changed)
            }
        } catch (_: BackupTooLarge) {
            tr("That file is too large to be an MTC Counter backup.")
        } catch (_: NotAnMtcBackup) {
            tr("That file isn't an MTC Counter backup.")
        } catch (e: Exception) {
            tr("The backup couldn't be read: {error}", "error" to e.localizedMessage.orEmpty())
        }
    }

    FormScreen(tr("Settings")) {
        // First, and named in both languages, so it can be found in either.
        FormSection("Language · ഭാഷ") {
            Segments(AppLanguage.entries.map { it to it.title }, state.language, store::setLanguage)
        }

        StatisticsSections(state, store, start)

        FormSection(tr("Manage")) {
            val plain = MaterialTheme.colorScheme.onSurface
            ActionRow(Icons.Filled.PersonAdd, "${tr("Manage Celebrants")} (${state.celebrants.size})", plain) { managing = "celebrants" }
            ActionRow(Icons.Filled.Business, "${tr("Manage Parishes")} (${state.parishes.size})", plain) { managing = "parishes" }
        }

        val any = state.records.isNotEmpty()
        FormSection(tr("Export")) {
            ActionRow(Icons.Filled.TableChart, tr("Export as CSV"), enabled = any) { share.csv(store.exportCsv()) }
            ActionRow(Icons.Filled.PictureAsPdf, tr("Export as PDF"), enabled = any) { share.attendancePdf(state.records) }
        }

        FormSection(
            tr("Backup"),
            note = tr("Records are kept only on this device. Export a backup now and then, and keep it somewhere else, such as Google Drive.") + "\n\n" +
                tr("Backups use the same file as the web app and the iPhone app, so you can move records between them. Importing merges: records are matched by date and service, the newer one wins, and nothing is deleted."),
        ) {
            ActionRow(Icons.Filled.FileUpload, tr("Export Backup"), enabled = any) { saveBackup.launch("MTC_Backup_${LocalDate.now()}.json") }
            // Any type: some apps don't know that a backup is a JSON file.
            ActionRow(Icons.Filled.FileDownload, tr("Import Backup")) { openBackup.launch(arrayOf("*/*")) }
        }

        FormSection(tr("Data Management")) {
            ActionRow(Icons.Filled.DeleteForever, tr("Clear All Records"), MaterialTheme.colorScheme.error, any) { askClear = true }
        }

        FormSection(tr("About")) {
            ValueRow(tr("App"), tr("MTC Counter"))
            ValueRow(tr("Version"), remember { context.packageManager.getPackageInfo(context.packageName, 0).versionName.orEmpty() })
            ValueRow(tr("Platform"), "Android")
            TextRow(tr("MarThoma Church attendance tracking app for counting service attendees."))
        }
    }

    ManageNames(managing, state, store) { managing = "" }
    if (askClear) ConfirmDialog(
        tr("Clear all records?"), tr("This will permanently delete all {n} saved attendance records.", "n" to state.records.size),
        tr("Clear All Records"), onDismiss = { askClear = false }, onConfirm = store::clearAllRecords,
    )
    message?.let { MessageDialog(tr("Backup"), it) { message = null } }
}

private fun java.io.InputStream.readUpTo(max: Int): ByteArray {
    val out = java.io.ByteArrayOutputStream()
    val buffer = ByteArray(64 * 1024)
    while (out.size() < max) {
        val n = read(buffer, 0, minOf(buffer.size, max - out.size()))
        if (n < 0) break
        out.write(buffer, 0, n)
    }
    return out.toByteArray()
}

@Composable
private fun <T> Segments(options: List<Pair<T, String>>, value: T, onPick: (T) -> Unit) =
    SingleChoiceSegmentedButtonRow(Modifier.fillMaxWidth().padding(horizontal = 16.dp, vertical = 6.dp)) {
        options.forEachIndexed { i, (option, title) ->
            SegmentedButton(option == value, { onPick(option) }, SegmentedButtonDefaults.itemShape(i, options.size), icon = {}) { Text(title, maxLines = 1) }
        }
    }

/** Attendance and offertory for a month, a year or all time, for one parish or all, compared with earlier periods. */
@Composable
private fun StatisticsSections(state: AppState, store: AppStore, start: StartOptions) {
    val first = start.statisticsPeriod ?: StatisticsPeriod.current(PeriodKind.MONTH)
    var kind by rememberSaveable { mutableStateOf(first.kind) }
    var year by rememberSaveable { mutableStateOf(first.year) }
    var month by rememberSaveable { mutableStateOf(first.month) }
    var currency by rememberSaveable { mutableStateOf("") }
    val period = StatisticsPeriod(kind, year, month)
    fun show(p: StatisticsPeriod) { kind = p.kind; year = p.year; month = p.month }

    val records = state.records
    val parishes = remember(records) { Statistics.parishes(records) }
    val parish = state.statisticsParish.takeIf { it in parishes }.orEmpty()
    val stats = remember(records, period, parish, currency) { Statistics(records, period, parish, currency) }

    FormSection(tr("Statistics")) {
        if (records.isEmpty()) {
            TextRow(tr("No saved services yet."))
            return@FormSection
        }
        Segments(listOf(PeriodKind.MONTH to tr("Month"), PeriodKind.YEAR to tr("Year"), PeriodKind.ALL to tr("All time")), kind) {
            show(StatisticsPeriod.current(it))
        }
        if (kind != PeriodKind.ALL) Row(verticalAlignment = Alignment.CenterVertically) {
            val byMonth = kind == PeriodKind.MONTH
            IconButton({ show(period.shifted(-1)) }) {
                Icon(Icons.AutoMirrored.Filled.KeyboardArrowLeft, if (byMonth) tr("Previous month") else tr("Previous year"))
            }
            Text(period.label(AppLanguage.current.locale), Modifier.weight(1f), textAlign = TextAlign.Center, fontWeight = FontWeight.SemiBold)
            IconButton({ show(period.shifted(1)) }) {
                Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, if (byMonth) tr("Next month") else tr("Next year"))
            }
        }
        if (parishes.size > 1) ChoiceRow(tr("Parish"), parish, listOf("" to tr("All parishes")) + parishes.map { it to it }, onPick = store::setStatisticsParish)

        val a = stats.attendance
        val highest = a.highest
        val lowest = a.lowest
        if (highest == null || lowest == null) {
            TextRow(tr("No records in this period."))
            return@FormSection
        }
        ValueRow(tr("Total Services"), "${a.services}")
        ValueRow(tr("Total Attendees"), "${a.total}")
        ValueRow(tr("Total Male"), "${a.male}")
        ValueRow(tr("Total Female"), "${a.female}")
        ValueRow(tr("Average Attendance"), "${a.average}", bold = true)
        ChangeRows(stats.attendanceChanges)
        ValueRow(tr("Highest Service"), tr("{n} on {date}", "n" to highest.total, "date" to highest.shownDate))
        ValueRow(tr("Lowest Service"), tr("{n} on {date}", "n" to lowest.total, "date" to lowest.shownDate))
    }

    // Shown once offertories are being recorded at all.
    if (stats.attendance.services > 0 && records.any { it.offertory != null }) {
        FormSection(tr("Offertory statistics"), note = tr("Amounts in different currencies are never added together.")) {
            val figures = stats.offertory
            if (figures == null) {
                TextRow(tr("No offertory recorded in this period."))
                return@FormSection
            }
            val s = figures.summary
            val info = OffertoryCurrency.find(s.currency) ?: OffertoryCurrency.fallback
            fun dated(amount: Long, iso: String): String {
                val day = Dates.parseIso(iso) ?: return OffertoryMoney.plain(amount, info)
                return tr("{n} on {date}", "n" to OffertoryMoney.plain(amount, info), "date" to Dates.medium(day, AppLanguage.current.locale))
            }
            if (stats.currencies.size > 1) ChoiceRow(tr("Currency"), s.currency, stats.currencies.map { it to it }) { currency = it }
            ValueRow(tr("Total offertory"), OffertoryMoney.plain(s.total, info), bold = true)
            ValueRow(tr("Services with offertory"), "${s.services}")
            ValueRow(tr("Average per service"), OffertoryMoney.plain(s.average, info))
            ChangeRows(figures.changes)
            ValueRow(tr("Highest"), dated(s.highest, figures.highestDate))
            ValueRow(tr("Lowest"), dated(s.lowest, figures.lowestDate))
            for (c in s.columnsShown) ValueRow(tr(c.title), "${OffertoryMoney.plain(s.columns[c] ?: 0, info)} (${s.share(c)}%)")
        }
    }
}

/** "Average vs Oct   ▲ 12%", one row per earlier period with figures. */
@Composable
private fun ChangeRows(changes: List<Statistics.Change>) {
    for (change in changes) {
        val n = change.percent
        val spoken = if (n > 0) tr("Up {n} percent", "n" to n) else if (n < 0) tr("Down {n} percent", "n" to -n) else tr("No change")
        Row(Modifier.fillMaxWidth().padding(horizontal = 16.dp, vertical = 10.dp).semantics(mergeDescendants = true) {}) {
            Text(tr("Average vs {period}", "period" to change.comparison.label(AppLanguage.current.locale)), Modifier.weight(1f))
            Text("${if (n > 0) "▲" else if (n < 0) "▼" else "="} ${abs(n)}%", Modifier.semantics { contentDescription = spoken },
                color = if (n > 0) accents.good else if (n < 0) MaterialTheme.colorScheme.error else MaterialTheme.colorScheme.onSurfaceVariant)
        }
    }
}
