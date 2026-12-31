package com.mtc.counter

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.filled.ArrowDropDown
import androidx.compose.material.icons.filled.Delete
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.RadioButton
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import com.mtc.counter.core.tr

/** A scrolling screen of sections, kept to a comfortable width on a tablet. */
@Composable
fun FormScreen(title: String, onBack: (() -> Unit)? = null, action: @Composable () -> Unit = {}, content: @Composable ColumnScope.() -> Unit) {
    Box(Modifier.fillMaxSize(), contentAlignment = Alignment.TopCenter) {
        Column(
            Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(16.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            Column(Modifier.widthIn(max = 720.dp).fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(16.dp)) {
                ScreenTitle(title, onBack, action)
                content()
            }
        }
    }
}

@Composable
fun ScreenTitle(title: String, onBack: (() -> Unit)? = null, action: @Composable () -> Unit = {}) {
    Row(verticalAlignment = Alignment.CenterVertically) {
        if (onBack != null) IconButton(onBack) { Icon(Icons.AutoMirrored.Filled.ArrowBack, tr("Back")) }
        Text(title, Modifier.weight(1f).semantics { heading() }, fontWeight = FontWeight.Bold,
            style = if (onBack == null) MaterialTheme.typography.headlineMedium else MaterialTheme.typography.titleLarge)
        action()
    }
}

/** A titled card of rows, with an explanation underneath. */
@Composable
fun FormSection(title: String? = null, note: String? = null, noteColor: Color = Color.Unspecified, content: @Composable ColumnScope.() -> Unit) {
    Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
        if (title != null) Text(
            title, Modifier.padding(start = 4.dp).semantics { heading() }, fontWeight = FontWeight.SemiBold,
            style = MaterialTheme.typography.titleSmall, color = MaterialTheme.colorScheme.onSurfaceVariant,
        )
        Surface(color = MaterialTheme.colorScheme.surfaceContainer, shape = RoundedCornerShape(16.dp)) {
            Column(Modifier.fillMaxWidth().padding(vertical = 6.dp), content = content)
        }
        if (note != null) Text(
            note, Modifier.padding(horizontal = 4.dp), style = MaterialTheme.typography.bodySmall,
            color = if (noteColor == Color.Unspecified) MaterialTheme.colorScheme.onSurfaceVariant else noteColor,
        )
    }
}

private val rowPadding = Modifier.padding(horizontal = 16.dp, vertical = 10.dp)

@Composable
fun RowDivider() = HorizontalDivider(Modifier.padding(horizontal = 16.dp), color = MaterialTheme.colorScheme.outlineVariant)

/** A name on the left and its value on the right. */
@Composable
fun ValueRow(label: String, value: String, bold: Boolean = false, valueColor: Color = Color.Unspecified) {
    val weight = if (bold) FontWeight.Bold else FontWeight.Normal
    Row(Modifier.fillMaxWidth().then(rowPadding).semantics(mergeDescendants = true) {}) {
        Text(label, Modifier.weight(1f), fontWeight = weight)
        Spacer(Modifier.width(12.dp))
        Text(
            value, Modifier.weight(1.3f), textAlign = TextAlign.End, fontWeight = weight,
            color = if (valueColor != Color.Unspecified) valueColor
            else if (bold) MaterialTheme.colorScheme.onSurface else MaterialTheme.colorScheme.onSurfaceVariant,
        )
    }
}

@Composable
fun TextRow(text: String) = Text(text, rowPadding, color = MaterialTheme.colorScheme.onSurfaceVariant)

/** Something to tap. */
@Composable
fun ActionRow(icon: ImageVector, text: String, color: Color = MaterialTheme.colorScheme.primary, enabled: Boolean = true, onClick: () -> Unit) {
    val shown = if (enabled) color else MaterialTheme.colorScheme.onSurface.copy(alpha = 0.38f)
    Row(
        Modifier.fillMaxWidth().clickable(enabled, role = Role.Button, onClick = onClick).heightIn(min = 48.dp).then(rowPadding),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Icon(icon, contentDescription = null, tint = shown)
        Spacer(Modifier.width(14.dp))
        Text(text, color = shown)
    }
}

@Composable
fun TextFieldRow(
    label: String, value: String, modifier: Modifier = Modifier, enabled: Boolean = true, number: Boolean = false,
    singleLine: Boolean = true, onChange: (String) -> Unit,
) = OutlinedTextField(
    value, onChange, modifier.fillMaxWidth().padding(horizontal = 16.dp, vertical = 4.dp), enabled = enabled, label = { Text(label, maxLines = 1, overflow = TextOverflow.Ellipsis) },
    singleLine = singleLine, minLines = if (singleLine) 1 else 3, shape = RoundedCornerShape(12.dp),
    keyboardOptions = if (number) KeyboardOptions(keyboardType = KeyboardType.Number) else KeyboardOptions.Default,
)

/** A choice from a list: tapping it opens the list. [options] are pairs of what is stored and what is shown. */
@Composable
fun ChoiceRow(label: String, value: String, options: List<Pair<String, String>>, enabled: Boolean = true, labelWeight: Float = 1f, onPick: (String) -> Unit) {
    var open by rememberSaveable { mutableStateOf(false) }
    Row(
        Modifier.fillMaxWidth().clickable(enabled, role = Role.DropdownList) { open = true }.heightIn(min = 48.dp).then(rowPadding),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Text(label, Modifier.weight(labelWeight))
        Spacer(Modifier.width(12.dp))
        Text(options.firstOrNull { it.first == value }?.second ?: value, Modifier.weight(1.6f), textAlign = TextAlign.End,
            color = MaterialTheme.colorScheme.onSurfaceVariant)
        Icon(Icons.Filled.ArrowDropDown, null, tint = MaterialTheme.colorScheme.onSurfaceVariant)
    }
    if (open) AlertDialog(
        onDismissRequest = { open = false },
        title = { Text(label) },
        text = {
            LazyColumn {
                items(options) { (key, text) ->
                    Row(
                        Modifier.fillMaxWidth().clickable(role = Role.RadioButton) { open = false; onPick(key) }.heightIn(min = 48.dp),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        RadioButton(key == value, onClick = null, Modifier.padding(horizontal = 8.dp))
                        Text(text, style = MaterialTheme.typography.bodyLarge)
                    }
                }
            }
        },
        confirmButton = { TextButton({ open = false }) { Text(tr("Cancel")) } },
    )
}

/** Asks before something that can't be undone. */
@Composable
fun ConfirmDialog(title: String, text: String, confirm: String, danger: Boolean = true, onDismiss: () -> Unit, onConfirm: () -> Unit) = AlertDialog(
    onDismissRequest = onDismiss,
    title = { Text(title) },
    text = { Text(text) },
    confirmButton = {
        TextButton({ onDismiss(); onConfirm() }) {
            Text(confirm, color = if (danger) MaterialTheme.colorScheme.error else MaterialTheme.colorScheme.primary)
        }
    },
    dismissButton = { TextButton(onDismiss) { Text(tr("Cancel")) } },
)

@Composable
fun MessageDialog(title: String, text: String, onDismiss: () -> Unit) = AlertDialog(
    onDismissRequest = onDismiss,
    title = { Text(title) },
    text = { Text(text) },
    confirmButton = { TextButton(onDismiss) { Text(tr("OK")) } },
)

/** Add names to a list, or delete them. */
@Composable
fun ManageNamesDialog(title: String, names: List<String>, onAdd: (String) -> Unit, onDelete: (String) -> Unit, onDone: () -> Unit) {
    var new by rememberSaveable { mutableStateOf("") }
    AlertDialog(
        onDismissRequest = onDone,
        title = { Text(title) },
        text = {
            Column {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    OutlinedTextField(new, { new = it }, Modifier.weight(1f), label = { Text(tr("Add new…")) }, singleLine = true)
                    TextButton({ onAdd(new); new = "" }, enabled = new.isNotBlank()) { Text(tr("Add")) }
                }
                LazyColumn(Modifier.padding(top = 8.dp)) {
                    items(names) { name ->
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Text(name, Modifier.weight(1f), style = MaterialTheme.typography.bodyLarge)
                            IconButton({ onDelete(name) }) { Icon(Icons.Filled.Delete, tr("Delete {name}", "name" to name)) }
                        }
                    }
                }
            }
        },
        confirmButton = {
            // A name typed but not added yet is what was meant to be added.
            TextButton({ if (new.isNotBlank()) onAdd(new); onDone() }) { Text(tr("Done")) }
        },
    )
}
