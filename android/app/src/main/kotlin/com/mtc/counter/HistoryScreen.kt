package com.mtc.counter

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.Chat
import androidx.compose.material.icons.filled.Close
import androidx.compose.material.icons.filled.Delete
import androidx.compose.material.icons.filled.History
import androidx.compose.material.icons.filled.PictureAsPdf
import androidx.compose.material.icons.filled.Search
import androidx.compose.material.icons.filled.Share
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import com.mtc.counter.core.AppState
import com.mtc.counter.core.AppStore
import com.mtc.counter.core.AttendanceRecord
import com.mtc.counter.core.OffertoryMoney
import com.mtc.counter.core.shownCounts
import com.mtc.counter.core.shownDate
import com.mtc.counter.core.shownTitle
import com.mtc.counter.core.tr

@Composable
fun HistoryScreen(state: AppState, store: AppStore, start: StartOptions) {
    var search by rememberSaveable { mutableStateOf("") }
    var openId by rememberSaveable { mutableStateOf(if (start.showFirstRecord) state.records.firstOrNull()?.id else null) }
    val open = state.records.firstOrNull { it.id == openId }
    val list = rememberLazyListState() // kept here, so Back returns to the same place
    BackHandler(enabled = open != null) { openId = null }

    BoxWithConstraints(Modifier.fillMaxSize()) {
        if (maxWidth >= 840.dp) {
            Row {
                Box(Modifier.width(380.dp)) { RecordList(state, search, { search = it }, openId, list) { openId = it } }
                if (open != null) RecordDetails(open, store, onClose = null) else Hint(tr("Select a record"), tr("Choose a record from the sidebar to view details."))
            }
        } else if (open != null) {
            RecordDetails(open, store) { openId = null }
        } else {
            RecordList(state, search, { search = it }, null, list) { openId = it }
        }
    }
}

@Composable
private fun Hint(title: String, text: String) = Column(
    Modifier.fillMaxSize().padding(40.dp), verticalArrangement = Arrangement.spacedBy(12.dp, Alignment.CenterVertically),
    horizontalAlignment = Alignment.CenterHorizontally,
) {
    val faint = MaterialTheme.colorScheme.onSurfaceVariant
    Icon(Icons.Filled.History, null, Modifier.size(60.dp), tint = MaterialTheme.colorScheme.outline)
    Text(title, style = MaterialTheme.typography.titleLarge, color = faint)
    Text(text, color = faint, textAlign = TextAlign.Center)
}

@Composable
private fun RecordList(
    state: AppState, search: String, onSearch: (String) -> Unit, openId: String?,
    list: LazyListState, onOpen: (String) -> Unit,
) = Column(Modifier.fillMaxSize()) {
    Box(Modifier.padding(start = 16.dp, end = 16.dp, top = 16.dp)) { ScreenTitle(tr("History")) }
    if (state.records.isEmpty()) {
        Hint(tr("No records yet"), tr("Save your first attendance record from the Counter tab."))
        return@Column
    }
    OutlinedTextField(
        search, onSearch, Modifier.fillMaxWidth().padding(horizontal = 16.dp, vertical = 8.dp), singleLine = true, shape = RoundedCornerShape(24.dp),
        placeholder = { Text(tr("Search by date, celebrant, parish…"), maxLines = 1) }, leadingIcon = { Icon(Icons.Filled.Search, null) },
        trailingIcon = { if (search.isNotEmpty()) IconButton({ onSearch("") }) { Icon(Icons.Filled.Close, tr("Clear search")) } },
    )
    val records = state.records.filter { r ->
        search.isBlank() || listOf(r.date, r.shownDate, r.service, r.parish, r.celebrant, r.sermon, r.scripture).any { it.contains(search.trim(), ignoreCase = true) }
    }
    if (records.isEmpty()) Text(tr("No matching records."), Modifier.padding(24.dp), color = MaterialTheme.colorScheme.onSurfaceVariant)
    LazyColumn(Modifier.fillMaxSize(), list, PaddingValues(16.dp, 4.dp, 16.dp, 16.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
        items(records, key = { it.id }) { RecordRow(it, selected = it.id == openId) { onOpen(it.id) } }
    }
}

@Composable
private fun RecordRow(r: AttendanceRecord, selected: Boolean, onClick: () -> Unit) = Surface(
    color = if (selected) MaterialTheme.colorScheme.secondaryContainer else MaterialTheme.colorScheme.surfaceContainer, shape = RoundedCornerShape(16.dp),
) {
    val faint = MaterialTheme.colorScheme.onSurfaceVariant
    Row(Modifier.fillMaxWidth().clickable(onClick = onClick).padding(16.dp), verticalAlignment = Alignment.CenterVertically) {
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Text(if (r.service.isEmpty()) r.shownDate else "${r.shownDate} · ${r.service}", fontWeight = FontWeight.SemiBold)
            if (r.celebrant.isNotEmpty()) Text(r.celebrant, style = MaterialTheme.typography.bodyMedium, color = faint)
            if (r.parish.isNotEmpty()) Text(r.parish, style = MaterialTheme.typography.bodySmall, color = faint)
            Row(horizontalArrangement = Arrangement.spacedBy(14.dp)) {
                Text("${r.totalMale} ${tr("Male")}", style = MaterialTheme.typography.bodySmall, color = accents.male)
                Text("${r.totalFemale} ${tr("Female")}", style = MaterialTheme.typography.bodySmall, color = accents.female)
            }
            r.offertory?.let {
                Text("${tr("Offertory")} ${OffertoryMoney.plain(it.totalMinor, it.currencyInfo)}", style = MaterialTheme.typography.bodySmall, color = accents.good)
            }
        }
        Text("${r.total}", Modifier.padding(start = 12.dp), style = MaterialTheme.typography.headlineSmall, fontWeight = FontWeight.Bold,
            color = MaterialTheme.colorScheme.primary)
    }
}

@Composable
private fun RecordDetails(r: AttendanceRecord, store: AppStore, onClose: (() -> Unit)?) {
    val share = rememberSharing()
    var askDelete by rememberSaveable(r.id) { mutableStateOf(false) }
    FormScreen(r.shownDate, onBack = onClose, action = {
        IconButton({ share.text(r) }) { Icon(Icons.Filled.Share, tr("Share as Text")) }
        IconButton({ askDelete = true }) { Icon(Icons.Filled.Delete, tr("Delete"), tint = MaterialTheme.colorScheme.error) }
    }) {
        FormSection(tr("Attendance")) {
            ValueRow(tr("Date"), r.shownDate)
            if (r.service.isNotEmpty()) ValueRow(tr("Service"), r.service)
            ValueRow(tr("Male"), "${r.totalMale}")
            ValueRow(tr("Female"), "${r.totalFemale}")
            ValueRow(tr("Total"), "${r.total}", bold = true)
        }
        val details = listOf(
            tr("Parish") to r.parish, tr("Celebrant") to r.celebrant, tr("Co-Celebrants") to r.coCelebrants,
            tr("Sermon") to r.sermon, tr("Scripture") to r.scripture,
        ).filter { it.second.isNotEmpty() }
        if (details.isNotEmpty()) FormSection(tr("Service")) { details.forEach { (name, value) -> ValueRow(name, value) } }
        if (r.rounds.isNotEmpty()) FormSection("${tr("Rounds")} (${r.rounds.size})") {
            r.rounds.forEachIndexed { i, round -> ValueRow(tr("Round {n}", "n" to i + 1), round.shownCounts) }
        }
        r.offertory?.let { sheet ->
            FormSection(tr("Offertory")) {
                if (sheet.venue.isNotEmpty()) ValueRow(tr("Venue"), sheet.venue)
                for (c in sheet.printedColumns) ValueRow(sheet.shownTitle(c), OffertoryMoney.plain(sheet.total(c), sheet.currencyInfo))
                ValueRow(tr("Total offertory"), OffertoryMoney.plain(sheet.totalMinor, sheet.currencyInfo), bold = true)
                TextRow(OffertoryMoney.inWords(sheet.totalMinor, sheet.currencyInfo))
                if (sheet.isSigned) TextRow("✓ " + tr("Signed"))
                ActionRow(Icons.Filled.PictureAsPdf, tr("Offertory PDF")) {
                    val iso = r.resolvedIsoDate.orEmpty()
                    share.offertoryPdf(sheet.report(r.parish, iso), iso)
                }
            }
        }
        if (r.notes.isNotEmpty()) FormSection(tr("Notes")) { TextRow(r.notes) }
        FormSection(tr("Share")) {
            ActionRow(Icons.AutoMirrored.Filled.Chat, tr("Share to WhatsApp"), accents.good) { share.whatsApp(r) }
            ActionRow(Icons.Filled.Share, tr("Share as Text")) { share.text(r) }
        }
    }
    if (askDelete) ConfirmDialog(
        tr("Delete this record?"), "${r.shownDate}: ${r.total}\n" + tr("It will be permanently deleted from this device."), tr("Delete"),
        onDismiss = { askDelete = false },
    ) { store.deleteRecord(r.id) }
}
