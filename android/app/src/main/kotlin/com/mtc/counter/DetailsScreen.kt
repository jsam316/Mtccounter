package com.mtc.counter

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.Edit
import androidx.compose.material.icons.filled.Remove
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Checkbox
import androidx.compose.material3.DatePicker
import androidx.compose.material3.DatePickerDialog
import androidx.compose.material3.DatePickerState
import androidx.compose.material3.DisplayMode
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.mtc.counter.core.AppLanguage
import com.mtc.counter.core.AppState
import com.mtc.counter.core.AppStore
import com.mtc.counter.core.Dates
import com.mtc.counter.core.ScriptureData
import com.mtc.counter.core.ServiceDetails
import com.mtc.counter.core.tr
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneOffset

/**
 * Date, parish, celebrant, sermon and reading, filled in before counting
 * starts. Kept as they are typed, and stored with the record on Save.
 */
@Composable
fun DetailsScreen(state: AppState, store: AppStore, onDone: () -> Unit) {
    val d = state.details
    fun edit(change: ServiceDetails.() -> ServiceDetails) = store.editDetails { it.change() }
    var pickingDate by rememberSaveable { mutableStateOf(false) }
    var pickingCo by rememberSaveable { mutableStateOf(false) }
    var managing by rememberSaveable { mutableStateOf("") }
    LaunchedEffect(Unit) { store.prepareDetails() }
    BackHandler(onBack = onDone)

    FormScreen(tr("Service Details"), onBack = onDone, action = {
        TextButton(onDone) { Text(tr("Done"), fontWeight = FontWeight.Bold) }
    }) {
        FormSection {
            Row(
                Modifier.fillMaxWidth().clickable(role = Role.Button) { pickingDate = true }.heightIn(min = 48.dp).padding(horizontal = 16.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Text(tr("Date"), Modifier.weight(1f))
                Text(Dates.long(d.date, AppLanguage.current.locale), color = MaterialTheme.colorScheme.primary, fontWeight = FontWeight.SemiBold)
            }
            TextFieldRow(tr("Service (optional) — e.g. Morning, Evening"), d.service) { edit { copy(service = it) } }
            NameRow(tr("Parish"), d.parish, state.parishes, { managing = "parishes" }) { edit { copy(parish = it) } }
            NameRow(tr("Celebrant"), d.celebrant, state.celebrants, { managing = "celebrants" }) { edit { copy(celebrant = it) } }
            Row(Modifier.fillMaxWidth().padding(horizontal = 16.dp), verticalAlignment = Alignment.CenterVertically) {
                Text(tr("Co-Celebrants"), Modifier.weight(1f))
                Switch(d.coCelebrantsEnabled, { edit { copy(coCelebrantsEnabled = it) } })
            }
            if (d.coCelebrantsEnabled) {
                if (state.celebrants.isEmpty()) {
                    TextFieldRow(tr("Co-celebrant names (comma-separated)"), d.coCelebrantsText) { edit { copy(coCelebrantsText = it) } }
                } else {
                    TextButton({ pickingCo = true }, Modifier.padding(horizontal = 4.dp)) {
                        Text(d.selectedCoCelebrants.sorted().joinToString(", ").ifEmpty { tr("Select Co-Celebrants") })
                    }
                }
            }
        }

        FormSection(tr("Sermon & Scripture")) {
            TextFieldRow(tr("Sermon Title"), d.sermon) { edit { copy(sermon = it) } }
            ChoiceRow(tr("Book"), d.book, listOf("" to tr("Select Book")) + ScriptureData.books.map { it to it }) {
                edit { copy(book = it, chapter = 1, verseFrom = "", verseTo = "") }
            }
            if (d.book.isNotEmpty()) {
                fun chapter(n: Int) = edit { copy(chapter = n, verseFrom = "", verseTo = "") }
                val last = ScriptureData.chapters[d.book] ?: 1
                Row(Modifier.fillMaxWidth().padding(end = 4.dp), verticalAlignment = Alignment.CenterVertically) {
                    Box(Modifier.weight(1f)) {
                        ChoiceRow(tr("Chapter"), d.chapter.toString(), (1..last).map { it.toString() to it.toString() }, labelWeight = 3f) { chapter(it.toInt()) }
                    }
                    IconButton({ chapter(d.chapter - 1) }, enabled = d.chapter > 1) { Icon(Icons.Filled.Remove, tr("Previous chapter")) }
                    IconButton({ chapter(d.chapter + 1) }, enabled = d.chapter < last) { Icon(Icons.Filled.Add, tr("Next chapter")) }
                }
                Row {
                    TextFieldRow(tr("From verse"), d.verseFrom, Modifier.weight(1f), number = true) { edit { copy(verseFrom = verse(it)) } }
                    TextFieldRow(tr("To verse"), d.verseTo, Modifier.weight(1f), number = true) { edit { copy(verseTo = verse(it)) } }
                }
                ValueRow(tr("Reference"), d.scripture, valueColor = MaterialTheme.colorScheme.primary)
            }
        }

        FormSection(note = tr("These details are kept as you type. They are saved with the count and the offertory when you tap Save Record on the Counter tab.")) {
            TextFieldRow(tr("Notes"), d.notes, singleLine = false) { edit { copy(notes = it) } }
        }
    }

    if (pickingDate) PickDate(d.date, { pickingDate = false }) { edit { copy(date = it) } }
    if (pickingCo) PickNames(state.celebrants, d.selectedCoCelebrants, { edit { copy(selectedCoCelebrants = it.sorted()) } }) { pickingCo = false }
    ManageNames(managing, state, store) { managing = "" }
}

private fun verse(text: String) = text.filter { it in '0'..'9' }.take(3)

/** Pick from the saved names, or type one when none are saved. */
@Composable
private fun NameRow(label: String, value: String, names: List<String>, onManage: () -> Unit, onChange: (String) -> Unit) =
    Row(verticalAlignment = Alignment.CenterVertically) {
        if (names.isEmpty()) {
            TextFieldRow(label, value, Modifier.weight(1f), onChange = onChange)
            TextButton(onManage) { Text(tr("Manage")) }
        } else {
            Box(Modifier.weight(1f)) {
                ChoiceRow(label, value, listOf("" to tr("None")) + names.map { it to it }, onPick = onChange)
            }
            IconButton(onManage) { Icon(Icons.Filled.Edit, tr("Manage") + ": " + label, tint = MaterialTheme.colorScheme.primary) }
        }
    }

/** The list to manage: "parishes", "celebrants", or neither. */
@Composable
fun ManageNames(which: String, state: AppState, store: AppStore, onDone: () -> Unit) = when (which) {
    "parishes" -> ManageNamesDialog(tr("Manage Parishes"), state.parishes, store::addParish, store::deleteParish, onDone)
    "celebrants" -> ManageNamesDialog(tr("Manage Celebrants"), state.celebrants, store::addCelebrant, store::deleteCelebrant, onDone)
    else -> Unit
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun PickDate(date: LocalDate, onDismiss: () -> Unit, onPick: (LocalDate) -> Unit) {
    // The picker works in days at midnight UTC.
    val picker = remember {
        DatePickerState(AppLanguage.current.locale, date.atStartOfDay().toInstant(ZoneOffset.UTC).toEpochMilli(), initialDisplayMode = DisplayMode.Picker)
    }
    DatePickerDialog(
        onDismissRequest = onDismiss,
        confirmButton = {
            TextButton({
                picker.selectedDateMillis?.let { onPick(Instant.ofEpochMilli(it).atZone(ZoneOffset.UTC).toLocalDate()) }
                onDismiss()
            }) { Text(tr("OK")) }
        },
        dismissButton = { TextButton(onDismiss) { Text(tr("Cancel")) } },
    ) { DatePicker(picker, title = null) }
}

@Composable
private fun PickNames(names: List<String>, picked: List<String>, onChange: (List<String>) -> Unit, onDone: () -> Unit) = AlertDialog(
    onDismissRequest = onDone,
    title = { Text(tr("Co-Celebrants")) },
    text = {
        LazyColumn {
            items(names) { name ->
                Row(
                    Modifier.fillMaxWidth().clickable(role = Role.Checkbox) { onChange(if (name in picked) picked - name else picked + name) }
                        .heightIn(min = 48.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Checkbox(name in picked, onCheckedChange = null, Modifier.padding(horizontal = 8.dp))
                    Text(name, style = MaterialTheme.typography.bodyLarge)
                }
            }
        }
    },
    confirmButton = { TextButton(onDone) { Text(tr("Done")) } },
)
