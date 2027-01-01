package com.mtc.counter

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.NoteAdd
import androidx.compose.material.icons.filled.PictureAsPdf
import androidx.compose.material3.FilterChip
import androidx.compose.material3.FilterChipDefaults
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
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
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import com.mtc.counter.core.AppState
import com.mtc.counter.core.AppStore
import com.mtc.counter.core.Offertory
import com.mtc.counter.core.OffertoryColumn
import com.mtc.counter.core.OffertoryCurrency
import com.mtc.counter.core.OffertoryData
import com.mtc.counter.core.OffertoryInk
import com.mtc.counter.core.OffertoryMoney
import com.mtc.counter.core.OffertorySignature
import com.mtc.counter.core.shownRecap
import com.mtc.counter.core.shownTitle
import com.mtc.counter.core.tr
import kotlinx.coroutines.delay

/**
 * The offertory counting sheet for the service in progress, laid out like the
 * church's paper form: pick a column, then enter how many of each note or coin
 * were counted. Amounts, totals and the amount in words follow.
 */
@Composable
fun OffertoryScreen(state: AppState, store: AppStore) {
    val sheet = state.offertory
    val info = sheet.currencyInfo
    val signed = sheet.isReadOnly
    var column by rememberSaveable { mutableStateOf<OffertoryColumn?>(OffertoryColumn.OFFERTORY) } // null: the Total column
    var newCurrency by rememberSaveable { mutableStateOf<String?>(null) }
    var askNewSheet by rememberSaveable { mutableStateOf(false) }
    val share = rememberSharing()

    FormScreen(tr("Offertory")) {
        FormSection(
            tr("Sheet"),
            note = when {
                sheet.locked -> "🔒 " + tr("Signatures done. The offertory can no longer be changed.")
                signed -> "🔒 " + tr("Signed. Clear the signatures to change the counts.")
                else -> tr("The date and church name on the sheet come from Service details on the Counter tab.")
            },
            noteColor = if (signed) accents.warning else Color.Unspecified,
        ) {
            ChoiceRow(tr("Currency"), sheet.currency, OffertoryData.currencies.map { it.code to "${it.code} – ${it.name}" }, !signed) {
                if (it == sheet.currency) Unit else if (sheet.losesCounts(it)) newCurrency = it else store.setOffertoryCurrency(it)
            }
            TextFieldRow(tr("Venue (e.g. Hall of Peace)"), sheet.venue, enabled = !signed) { t -> store.editOffertory { it.withVenue(t) } }
            TextFieldRow(tr("Special column name (e.g. Harvest Festival)"), sheet.specialLabel, enabled = !signed) { t ->
                store.editOffertory { it.withSpecialLabel(t) }
            }
            ValueRow(tr("Service"), state.details.shownRecap)
        }

        Row(Modifier.horizontalScroll(rememberScrollState()), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            for (c in OffertoryColumn.entries + null) FilterChip(
                selected = c == column, onClick = { column = c },
                label = { Text(c?.let(sheet::shownTitle) ?: tr("Total", context = "offertory"), fontWeight = FontWeight.SemiBold) },
                colors = FilterChipDefaults.filterChipColors(
                    selectedContainerColor = MaterialTheme.colorScheme.primary, selectedLabelColor = MaterialTheme.colorScheme.onPrimary),
            )
        }

        Units(sheet, info, column, signed) { label, n -> column?.let { c -> store.editOffertory { it.withUnits(n, c, label) } } }

        FormSection(tr("Totals")) {
            for (c in OffertoryColumn.entries) ValueRow(sheet.shownTitle(c), OffertoryMoney.format(sheet.total(c), info))
            RowDivider()
            ValueRow("${tr("Total", context = "offertory")} ${info.code}", OffertoryMoney.format(sheet.totalMinor, info), bold = true)
            if (!sheet.isEmpty) Column(Modifier.padding(horizontal = 16.dp, vertical = 8.dp)) {
                Text(tr("Amount in words"), style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                Text(OffertoryMoney.inWords(sheet.totalMinor, info))
            }
        }

        FormSection(
            tr("Signatures"),
            note = if (sheet.isEmpty) tr("Count the offertory first, then sign.")
            else tr("Sign with a finger. The first signature locks the counts. After both, they can no longer be changed."),
        ) {
            sheet.signatures.forEachIndexed { i, signature ->
                if (i > 0) RowDivider()
                SignatureBox(i, signature, enabled = !sheet.isEmpty) { edit -> store.editOffertory { it.withSignature(i, edit) } }
            }
            if (sheet.locked) ActionRow(Icons.AutoMirrored.Filled.NoteAdd, tr("Start a new sheet"), MaterialTheme.colorScheme.error) { askNewSheet = true }
        }

        FormSection(note = tr("The sheet is saved with the service when you save the record on the Counter tab.")) {
            ActionRow(Icons.Filled.PictureAsPdf, tr("Offertory PDF"), enabled = !sheet.isEmpty) {
                share.offertoryPdf(sheet.report(store.offertoryChurchName, state.details.isoDate), state.details.isoDate)
            }
        }
    }

    newCurrency?.let { code ->
        ConfirmDialog(
            tr("Change currency?"), tr("Some notes or coins you counted don't exist in the new currency. Their counts will be removed."),
            tr("Change and drop those counts"), onDismiss = { newCurrency = null },
        ) { store.setOffertoryCurrency(code) }
    }
    if (askNewSheet) ConfirmDialog(
        tr("Start a new sheet?"), tr("The signed sheet's counts and signatures will be removed. To keep them, save the record first."),
        tr("Start a new sheet"), onDismiss = { askNewSheet = false }, onConfirm = store::newOffertorySheet,
    )
}

/** One row per note or coin: how many, and what they come to. */
@Composable
private fun Units(sheet: Offertory, info: OffertoryCurrency, column: OffertoryColumn?, signed: Boolean, onChange: (String, Int) -> Unit) = FormSection {
    val faint = MaterialTheme.colorScheme.onSurfaceVariant
    val row = Modifier.fillMaxWidth().padding(horizontal = 16.dp, vertical = 4.dp)
    val noteWidth = Modifier.width(84.dp)
    val unitWidth = Modifier.width(84.dp)
    Row(row, verticalAlignment = Alignment.CenterVertically) {
        Text(tr("Note / coin"), noteWidth, style = MaterialTheme.typography.labelMedium, color = faint)
        Text(tr("Unit"), unitWidth, style = MaterialTheme.typography.labelMedium, color = faint, textAlign = TextAlign.Center)
        Text(info.code, Modifier.weight(1f), style = MaterialTheme.typography.labelMedium, color = faint, textAlign = TextAlign.End)
    }
    for (label in info.denominations) {
        val units = if (column == null) sheet.totalUnits(label) else sheet.units(column, label)
        Row(row, verticalAlignment = Alignment.CenterVertically) {
            Row(noteWidth.padding(end = 10.dp)) {
                Text(label, Modifier.weight(1f), fontWeight = FontWeight.SemiBold)
                Text("×", color = faint)
            }
            if (column == null) {
                Text(if (units == 0) "–" else "$units", unitWidth.padding(vertical = 10.dp), fontWeight = FontWeight.SemiBold, textAlign = TextAlign.Center)
            } else {
                val name = tr("{note} units", "note" to label)
                BasicTextField(
                    if (units == 0) "" else "$units",
                    { text -> onChange(label, text.filter { it in '0'..'9' }.take(5).toIntOrNull() ?: 0) },
                    unitWidth.height(44.dp).semantics { contentDescription = name }, enabled = !signed, singleLine = true,
                    textStyle = MaterialTheme.typography.bodyLarge.copy(textAlign = TextAlign.Center,
                        color = MaterialTheme.colorScheme.onSurface.copy(alpha = if (signed) 0.6f else 1f)),
                    cursorBrush = SolidColor(MaterialTheme.colorScheme.primary),
                    keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number, imeAction = ImeAction.Next),
                    decorationBox = { field ->
                        Box(
                            Modifier.border(BorderStroke(1.dp, MaterialTheme.colorScheme.outlineVariant), RoundedCornerShape(10.dp))
                                .background(MaterialTheme.colorScheme.background, RoundedCornerShape(10.dp)),
                            contentAlignment = Alignment.Center,
                        ) {
                            if (units == 0) Text("0", color = MaterialTheme.colorScheme.outline)
                            field()
                        }
                    },
                )
            }
            Text(if (units == 0) "–" else OffertoryMoney.format(units * info.minorUnits(label), info), Modifier.weight(1f), textAlign = TextAlign.End,
                color = if (units == 0) faint else MaterialTheme.colorScheme.onSurface)
        }
    }
    RowDivider()
    ValueRow("${column?.let(sheet::shownTitle) ?: tr("Total", context = "offertory")} ${info.code}",
        OffertoryMoney.format(if (column == null) sheet.totalMinor else sheet.total(column), info), bold = true)
}

val OffertoryInk.color: Color get() = Color(0xFF000000 or rgb.toLong())

/** How long after the last stroke a signature counts as finished. */
private const val SIGNATURE_PAUSE = 5000L

/** Once finished, a signature changes only by clearing it. One that was there when the screen opened is finished. */
@Composable
private fun SignatureBox(index: Int, signature: OffertorySignature, enabled: Boolean, onEdit: ((OffertorySignature) -> OffertorySignature) -> Unit) {
    var signing by remember { mutableStateOf(false) }
    var penDown by remember { mutableStateOf(false) }
    val finished = signature.isSigned && !signing
    LaunchedEffect(signing, penDown) {
        if (signing && !penDown) {
            delay(SIGNATURE_PAUSE)
            signing = false
        }
    }
    Column(Modifier.padding(horizontal = 16.dp, vertical = 8.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Text("${tr("Signature")} (${index + 1})", Modifier.weight(1f), fontWeight = FontWeight.SemiBold)
            if (signature.isSigned) TextButton({ onEdit { it.cleared() } }) { Text(tr("Clear"), color = MaterialTheme.colorScheme.error) }
            for (ink in OffertorySignature.inks) {
                val chosen = ink.key == signature.color
                val name = tr("{ink} pen", "ink" to tr(ink.title))
                Box(
                    Modifier.size(40.dp).clip(CircleShape).clickable(!finished, role = Role.RadioButton) { onEdit { it.withColor(ink.key) } }
                        .semantics { contentDescription = name; selected = chosen },
                    contentAlignment = Alignment.Center,
                ) {
                    if (chosen) Box(Modifier.size(34.dp).border(3.dp, MaterialTheme.colorScheme.primary, CircleShape))
                    Box(Modifier.size(24.dp).background(ink.color, CircleShape).border(1.dp, MaterialTheme.colorScheme.outline, CircleShape))
                }
            }
        }
        SignaturePad(
            signature.strokes, OffertorySignature.ink(signature.color).color, enabled, finished,
            onPen = { down -> penDown = down; signing = true },
        ) { stroke -> onEdit { it.plusStroke(stroke) } }
        OutlinedTextField(
            signature.name, { t -> onEdit { it.withName(t) } }, Modifier.fillMaxWidth(), label = { Text(tr("Name (optional)")) }, singleLine = true,
            shape = RoundedCornerShape(12.dp),
        )
    }
}
