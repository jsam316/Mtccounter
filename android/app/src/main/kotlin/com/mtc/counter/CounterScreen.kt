package com.mtc.counter

import android.view.HapticFeedbackConstants
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.relocation.BringIntoViewRequester
import androidx.compose.foundation.relocation.bringIntoViewRequester
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowRight
import androidx.compose.material.icons.filled.AddCircle
import androidx.compose.material.icons.filled.Cancel
import androidx.compose.material.icons.filled.Lock
import androidx.compose.material.icons.filled.LockOpen
import androidx.compose.material.icons.filled.RemoveCircle
import androidx.compose.material.icons.filled.Save
import androidx.compose.material.icons.outlined.Description
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.runtime.withFrameNanos
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.mtc.counter.core.AppState
import com.mtc.counter.core.AppStore
import com.mtc.counter.core.OffertoryMoney
import com.mtc.counter.core.shownCounts
import com.mtc.counter.core.shownRecap
import com.mtc.counter.core.tr

/** What is about to be saved, shown before saving. */
private fun saveSummary(state: AppState): String = buildList {
    add(state.details.shownRecap)
    add("${tr("Total")} ${state.grandTotal} (${tr("Male")} ${state.grandMale}, ${tr("Female")} ${state.grandFemale})")
    if (!state.offertory.isEmpty) add("${tr("Offertory")} ${OffertoryMoney.plain(state.offertory.totalMinor, state.offertory.currencyInfo)}")
}.joinToString("\n")

@Composable
fun CounterScreen(state: AppState, store: AppStore, start: StartOptions) {
    var showDetails by rememberSaveable { mutableStateOf(start.showDetails) }
    var confirmSave by rememberSaveable { mutableStateOf(start.showSave) }
    var saved by rememberSaveable { mutableStateOf<String?>(null) }
    // Brings the counters into view: after the details close, or on locking.
    val counters = remember { BringIntoViewRequester() }
    var showCounters by remember { mutableIntStateOf(0) }
    LaunchedEffect(showCounters) { if (showCounters > 0) { withFrameNanos {}; counters.bringIntoView() } }
    val view = LocalView.current

    if (showDetails) {
        DetailsScreen(state, store) { showDetails = false; showCounters++ }
        return
    }

    BoxWithConstraints(Modifier.fillMaxSize()) {
        val sideBySide = maxWidth >= 840.dp && state.rounds.isNotEmpty()
        val large = maxWidth >= 600.dp && maxHeight >= 600.dp
        val short = maxHeight < 480.dp && maxWidth >= 560.dp // a phone on its side
        val gap = if (large) 18.dp else 12.dp

        Column(
            Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal = if (large) 32.dp else 16.dp, vertical = 12.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = if (large) Arrangement.Center else Arrangement.Top,
        ) {
            val main = @Composable { modifier: Modifier ->
                Column(modifier, verticalArrangement = Arrangement.spacedBy(gap)) {
                    Header(state.locked, large)
                    DetailsCard(state, large) { showDetails = true }
                    Column(Modifier.bringIntoViewRequester(counters), verticalArrangement = Arrangement.spacedBy(gap)) {
                        TotalCard(state, large) {
                            store.setLocked(!state.locked)
                            view.performHapticFeedback(HapticFeedbackConstants.LONG_PRESS)
                            if (!state.locked) showCounters++
                        }
                        val male = @Composable { m: Modifier -> CounterRow(tr("Male"), state.male, accents.male, large, m) { store.addMale(it) } }
                        val female = @Composable { m: Modifier -> CounterRow(tr("Female"), state.female, accents.female, large, m) { store.addFemale(it) } }
                        if (short) {
                            Row(horizontalArrangement = Arrangement.spacedBy(gap)) { male(Modifier.weight(1f)); female(Modifier.weight(1f)) }
                        } else {
                            male(Modifier.fillMaxWidth())
                            female(Modifier.fillMaxWidth())
                        }
                        Actions(state, large, onRound = {
                            store.addRound()
                            view.performHapticFeedback(HapticFeedbackConstants.LONG_PRESS)
                        }, onSave = { confirmSave = true })
                    }
                }
            }
            if (sideBySide) {
                Row(Modifier.widthIn(max = 1180.dp), horizontalArrangement = Arrangement.spacedBy(28.dp)) {
                    main(Modifier.weight(1.8f))
                    Rounds(state, store, large, Modifier.weight(1f))
                }
            } else {
                Column(Modifier.widthIn(max = 720.dp), verticalArrangement = Arrangement.spacedBy(gap)) {
                    main(Modifier.fillMaxWidth())
                    if (state.rounds.isNotEmpty()) Rounds(state, store, large, Modifier.fillMaxWidth())
                }
            }
        }
    }

    if (confirmSave) AlertDialog(
        onDismissRequest = { confirmSave = false },
        title = { Text(tr("Save this service?")) },
        text = { Text(saveSummary(state)) },
        confirmButton = {
            TextButton({
                saved = saveSummary(state)
                confirmSave = false
                store.saveRecord()
            }) { Text(tr("Save"), fontWeight = FontWeight.Bold) }
        },
        dismissButton = {
            TextButton({ confirmSave = false }) { Text(tr("Cancel")) }
            TextButton({ confirmSave = false; showDetails = true }) { Text(tr("Edit service details")) }
        },
    )
    saved?.let { MessageDialog(tr("Saved"), it) { saved = null } }
}

@Composable
private fun Header(locked: Boolean, large: Boolean) = Column(Modifier.alpha(if (locked) 0.4f else 1f)) {
    Text(tr("MTC Counter"), fontWeight = FontWeight.Bold,
        style = if (large) MaterialTheme.typography.displaySmall else MaterialTheme.typography.headlineSmall)
    Text(tr("MarThoma Church Attendance"), style = if (large) MaterialTheme.typography.bodyLarge else MaterialTheme.typography.bodySmall,
        color = MaterialTheme.colorScheme.onSurfaceVariant)
}

@Composable
private fun Card(modifier: Modifier = Modifier, color: Color = MaterialTheme.colorScheme.surfaceContainer, border: BorderStroke? = null, content: @Composable () -> Unit) =
    Surface(modifier.fillMaxWidth(), color = color, shape = RoundedCornerShape(18.dp), border = border, content = content)

/** Service details come first: tap to enter the date, parish, celebrant, sermon and reading before counting. */
@Composable
private fun DetailsCard(state: AppState, large: Boolean, onClick: () -> Unit) = Card(Modifier.alpha(if (state.locked) 0.4f else 1f)) {
    val faint = MaterialTheme.colorScheme.onSurfaceVariant
    Row(
        Modifier.clickable(!state.locked, onClickLabel = tr("Opens the service details"), role = Role.Button, onClick = onClick)
            .padding(horizontal = 16.dp, vertical = 12.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Icon(Icons.Outlined.Description, null, tint = MaterialTheme.colorScheme.primary)
        Column(Modifier.weight(1f).padding(horizontal = 12.dp)) {
            Text(tr("SERVICE DETAILS"), style = MaterialTheme.typography.labelSmall, color = faint)
            Text(state.details.shownRecap, fontWeight = FontWeight.SemiBold, maxLines = 1, overflow = TextOverflow.Ellipsis,
                style = if (large) MaterialTheme.typography.titleMedium else MaterialTheme.typography.bodyLarge)
            if (state.details.parish.isEmpty() && state.details.celebrant.isEmpty()) {
                Text(tr("Tap to add parish, celebrant and sermon"), style = MaterialTheme.typography.bodySmall, color = faint)
            }
        }
        Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, null, tint = faint)
    }
}

/** Digits of equal width, so a number doesn't move about as it changes. */
private fun digits(size: Int) = TextStyle(fontSize = size.sp, lineHeight = (size * 1.15f).sp, fontWeight = FontWeight.Bold, fontFeatureSettings = "tnum")

@Composable
private fun TotalCard(state: AppState, large: Boolean, onLock: () -> Unit) = Card {
    val warning = accents.warning
    val faint = MaterialTheme.colorScheme.onSurfaceVariant
    Column(Modifier.padding(horizontal = 16.dp, vertical = 10.dp), horizontalAlignment = Alignment.CenterHorizontally) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Text(tr("GRAND TOTAL"), Modifier.weight(1f), style = MaterialTheme.typography.labelMedium, color = faint)
            val label = if (state.locked) tr("Counting locked") else tr("Lock counting")
            Button(
                onLock, Modifier.semantics { contentDescription = label },
                colors = if (state.locked) ButtonDefaults.buttonColors(containerColor = warning.copy(alpha = 0.18f), contentColor = warning)
                else ButtonDefaults.buttonColors(containerColor = MaterialTheme.colorScheme.surfaceContainerHighest, contentColor = faint),
                border = if (state.locked) BorderStroke(1.dp, warning) else null,
            ) {
                Icon(if (state.locked) Icons.Filled.Lock else Icons.Filled.LockOpen, null, Modifier.size(18.dp))
                Spacer(Modifier.width(8.dp))
                Text(if (state.locked) tr("Locked") else tr("Lock"))
            }
        }
        Text("${state.grandTotal}", color = MaterialTheme.colorScheme.primary, style = digits(if (large) 84 else 56), maxLines = 1)
        Text("${tr("Male")} ${state.grandMale} · ${tr("Female")} ${state.grandFemale}" +
            if (state.rounds.isEmpty()) "" else " · " + tr("{n} round(s)", "n" to state.rounds.size),
            style = if (large) MaterialTheme.typography.bodyLarge else MaterialTheme.typography.bodyMedium, color = faint, textAlign = TextAlign.Center)
        if (state.locked) Text(tr("Only the counters and rounds respond now. Tap Locked to unlock."), Modifier.padding(top = 4.dp),
            color = warning, fontWeight = FontWeight.SemiBold, style = MaterialTheme.typography.bodySmall, textAlign = TextAlign.Center)
    }
}

/**
 * The whole row adds one (easier to hit while counting a moving line without
 * looking down). The − button is for corrections, and never also adds one.
 */
@Composable
private fun CounterRow(label: String, count: Int, color: Color, large: Boolean, modifier: Modifier, onChange: (Int) -> Unit) {
    val view = LocalView.current
    fun change(by: Int) {
        onChange(by)
        view.performHapticFeedback(HapticFeedbackConstants.KEYBOARD_TAP)
    }
    val button = if (large) 60.dp else 46.dp
    Card(modifier, color = color.copy(alpha = 0.13f)) {
        Row(
            Modifier.clickable(onClickLabel = tr("Tap to add one"), role = Role.Button) { change(1) }
                .semantics { contentDescription = "$label: $count" }
                .padding(horizontal = if (large) 24.dp else 16.dp, vertical = if (large) 24.dp else 14.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Column(Modifier.weight(1f).clearAndSetSemantics {}) {
                Text(label, color = color, fontWeight = FontWeight.SemiBold,
                    style = if (large) MaterialTheme.typography.headlineSmall else MaterialTheme.typography.titleMedium)
                Text(tr("Tap anywhere to add +1"), style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
            }
            // Always on: a tap here at zero must do nothing, not reach the row.
            IconButton({ if (count > 0) change(-1) }, Modifier.size(button + 8.dp)) {
                Icon(Icons.Filled.RemoveCircle, tr("Subtract one {label}", "label" to label.lowercase()), Modifier.size(button),
                    tint = if (count > 0) color else MaterialTheme.colorScheme.outlineVariant)
            }
            Text("$count", Modifier.widthIn(min = if (large) 120.dp else 76.dp).clearAndSetSemantics {}, textAlign = TextAlign.Center, maxLines = 1,
                style = digits(if (large) 64 else if (count > 999) 30 else 42))
            Icon(Icons.Filled.AddCircle, null, Modifier.size(button), tint = color)
        }
    }
}

@Composable
private fun Actions(state: AppState, large: Boolean, onRound: () -> Unit, onSave: () -> Unit) {
    val height = Modifier.heightIn(min = if (large) 60.dp else 50.dp)
    val style = if (large) MaterialTheme.typography.titleMedium else MaterialTheme.typography.labelLarge
    Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
        Button(onRound, Modifier.weight(1f).then(height)) {
            Icon(Icons.Filled.AddCircle, null, Modifier.size(20.dp))
            Text(tr("Add Round"), Modifier.padding(start = 8.dp), style = style, textAlign = TextAlign.Center)
        }
        val good = accents.good
        Button(
            onSave, Modifier.weight(1f).then(height), enabled = state.grandTotal > 0 && !state.locked,
            colors = ButtonDefaults.buttonColors(containerColor = good.copy(alpha = 0.16f), contentColor = good),
        ) {
            Icon(Icons.Filled.Save, null, Modifier.size(20.dp))
            Text(tr("Save Record"), Modifier.padding(start = 8.dp), style = style, textAlign = TextAlign.Center)
        }
    }
}

@Composable
private fun Rounds(state: AppState, store: AppStore, large: Boolean, modifier: Modifier) =
    Card(modifier, border = BorderStroke(1.dp, MaterialTheme.colorScheme.outlineVariant)) {
        Column(Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text(tr("Rounds"), Modifier.weight(1f), style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.SemiBold)
                Text("${tr("Total")}: ${state.roundTotal}", color = MaterialTheme.colorScheme.primary, fontWeight = FontWeight.Bold)
                // Clearing every round is blocked while counting is locked.
                TextButton({ store.clearRounds() }, enabled = !state.locked) {
                    Text(tr("Clear"), color = MaterialTheme.colorScheme.error.copy(alpha = if (state.locked) 0.4f else 1f))
                }
            }
            state.rounds.forEachIndexed { i, round ->
                Surface(color = MaterialTheme.colorScheme.background, shape = RoundedCornerShape(12.dp)) {
                    Row(Modifier.padding(start = 12.dp), verticalAlignment = Alignment.CenterVertically) {
                        val style = if (large) MaterialTheme.typography.bodyLarge else MaterialTheme.typography.bodyMedium
                        Text(tr("Round {n}", "n" to i + 1), Modifier.weight(1f), style = style, color = MaterialTheme.colorScheme.onSurfaceVariant)
                        Text(round.shownCounts, style = style.copy(fontFeatureSettings = "tnum"))
                        // Remove just this round (a miscount); works while locked.
                        IconButton({ store.removeRound(round.id) }) {
                            Icon(Icons.Filled.Cancel, tr("Remove round {n}", "n" to i + 1), tint = MaterialTheme.colorScheme.outline)
                        }
                    }
                }
            }
        }
    }
