package com.mtc.counter

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.consumeWindowInsets
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.text.TextAutoSize
import androidx.compose.foundation.verticalScroll
import androidx.compose.foundation.rememberScrollState
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Groups
import androidx.compose.material.icons.filled.History
import androidx.compose.material.icons.filled.Payments
import androidx.compose.material.icons.filled.Settings
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.NavigationBar
import androidx.compose.material3.NavigationBarItem
import androidx.compose.material3.NavigationRail
import androidx.compose.material3.NavigationRailItem
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.mtc.counter.core.AppState
import com.mtc.counter.core.AppStore
import com.mtc.counter.core.tr

enum class Tab(val icon: ImageVector) {
    COUNTER(Icons.Filled.Groups),
    OFFERTORY(Icons.Filled.Payments),
    HISTORY(Icons.Filled.History),
    SETTINGS(Icons.Filled.Settings);

    val title
        get() = when (this) {
            COUNTER -> tr("Counter")
            OFFERTORY -> tr("Offertory")
            HISTORY -> tr("History")
            SETTINGS -> tr("Settings")
        }
}

private val light = lightColorScheme(
    primary = Color(0xFF4F46E5), onPrimary = Color.White, primaryContainer = Color(0xFFE0E0FF), onPrimaryContainer = Color(0xFF1E1B4B),
    secondaryContainer = Color(0xFFE0E0FF), onSecondaryContainer = Color(0xFF312E81),
    background = Color(0xFFF4F4FA), onBackground = Color(0xFF15161D), surface = Color(0xFFF4F4FA), onSurface = Color(0xFF15161D),
    onSurfaceVariant = Color(0xFF5B5D6B), surfaceContainer = Color.White, surfaceContainerLow = Color.White,
    surfaceContainerHigh = Color.White, surfaceContainerHighest = Color(0xFFE9E9F2), outline = Color(0xFF8B8D9B),
    outlineVariant = Color(0xFFDCDCE6), error = Color(0xFFC62828),
)
private val dark = darkColorScheme(
    primary = Color(0xFFA5A3FF), onPrimary = Color(0xFF1E1B4B), primaryContainer = Color(0xFF3B37A0), onPrimaryContainer = Color(0xFFE0E0FF),
    secondaryContainer = Color(0xFF34326B), onSecondaryContainer = Color(0xFFE0E0FF),
    background = Color(0xFF0F1017), onBackground = Color(0xFFEDEDF4), surface = Color(0xFF0F1017), onSurface = Color(0xFFEDEDF4),
    onSurfaceVariant = Color(0xFFABADBC), surfaceContainer = Color(0xFF1C1D28), surfaceContainerLow = Color(0xFF1C1D28),
    surfaceContainerHigh = Color(0xFF232532), surfaceContainerHighest = Color(0xFF2E303E), outline = Color(0xFF7D7F8D),
    outlineVariant = Color(0xFF363846), error = Color(0xFFFF8A80),
)

/** Colours that mean something here, readable on a light or dark screen. */
class Accents(val male: Color, val female: Color, val good: Color, val warning: Color)

val accents: Accents
    @Composable get() = if (isSystemInDarkTheme()) {
        Accents(Color(0xFF7DB4FF), Color(0xFFFF8FB3), Color(0xFF6EDC92), Color(0xFFFFB454))
    } else {
        Accents(Color(0xFF1664D9), Color(0xFFD0184F), Color(0xFF1B7F3B), Color(0xFFA85800))
    }

@Composable
fun CounterTheme(content: @Composable () -> Unit) =
    MaterialTheme(colorScheme = if (isSystemInDarkTheme()) dark else light, content = content)

/** Shrinks to fit: the Malayalam names are long. */
@Composable
private fun TabName(tab: Tab) =
    Text(tab.title, maxLines = 1, autoSize = TextAutoSize.StepBased(minFontSize = 7.sp, maxFontSize = 12.sp, stepSize = 0.5.sp))

@Composable
fun App(state: AppState, store: AppStore, start: StartOptions) {
    var tab by rememberSaveable { mutableStateOf(start.tab) }

    BackHandler(enabled = tab != Tab.COUNTER) { tab = Tab.COUNTER }
    // While counting is locked, Back can't close the app by accident either.
    BackHandler(enabled = state.locked) {}

    BoxWithConstraints {
        val rail = maxWidth >= 600.dp
        Scaffold(
            bottomBar = {
                // Hidden while locked, so only counting is possible.
                if (!rail && !state.locked) key(state.language) {
                    NavigationBar(containerColor = MaterialTheme.colorScheme.surfaceContainer) {
                        for (t in Tab.entries) NavigationBarItem(
                            selected = t == tab, onClick = { tab = t }, icon = { Icon(t.icon, contentDescription = null) },
                            label = { TabName(t) },
                        )
                    }
                }
            },
        ) { inner ->
            Row(Modifier.fillMaxSize().padding(inner).consumeWindowInsets(inner).imePadding()) {
                // Redraw every screen when the language changes; the tab stays put.
                key(state.language) {
                    if (rail && !state.locked) {
                        NavigationRail(Modifier.fillMaxHeight(), containerColor = MaterialTheme.colorScheme.background) {
                            androidx.compose.foundation.layout.Column(Modifier.verticalScroll(rememberScrollState())) {
                                for (t in Tab.entries) NavigationRailItem(
                                    selected = t == tab, onClick = { tab = t }, icon = { Icon(t.icon, contentDescription = null) },
                                    label = { TabName(t) },
                                )
                            }
                        }
                    }
                    when (tab) {
                        Tab.COUNTER -> CounterScreen(state, store, start)
                        Tab.OFFERTORY -> OffertoryScreen(state, store)
                        Tab.HISTORY -> HistoryScreen(state, store, start)
                        Tab.SETTINGS -> SettingsScreen(state, store, start)
                    }
                }
            }
        }
    }
}
