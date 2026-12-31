package com.mtc.counter

import android.app.Application
import android.content.Context
import android.content.Intent
import android.os.Bundle
import android.text.format.DateFormat
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.ViewModelProvider
import androidx.lifecycle.viewmodel.initializer
import androidx.lifecycle.viewmodel.viewModelFactory
import com.mtc.counter.core.AppStore
import com.mtc.counter.core.Dates
import com.mtc.counter.core.KeyValueStore

class MainActivity : ComponentActivity() {
    private lateinit var model: CounterModel

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        Dates.pattern = { locale, skeleton -> DateFormat.getBestDateTimePattern(locale, skeleton) }
        val start = startOptions(intent)
        model = ViewModelProvider(this, CounterModel.factory(start))[CounterModel::class.java]
        enableEdgeToEdge()
        setContent { CounterTheme { App(model.state, model.store, start) } }
    }

    override fun onStart() {
        super.onStart()
        model.store.onForeground()
    }
}

/** How the app opens. Only debug builds ever change this, to take screenshots. */
class StartOptions(
    val tab: Tab = Tab.COUNTER,
    val showDetails: Boolean = false,
    val showSave: Boolean = false,
    val showFirstRecord: Boolean = false,
    /** Replaces the saved data with this. */
    val sample: ((AppStore) -> Unit)? = null,
    val statisticsPeriod: com.mtc.counter.core.StatisticsPeriod? = null,
)

/** Keeps the data while the screen turns, and tells the screens when it changes. */
class CounterModel(app: Application, start: StartOptions) : AndroidViewModel(app) {
    val store = AppStore(if (start.sample == null) PreferencesStore(app) else MemoryStore())
    var state by mutableStateOf(store.state)
        private set

    init {
        start.sample?.invoke(store)
        state = store.state
        store.onChange = { state = it }
    }

    companion object {
        fun factory(start: StartOptions) = viewModelFactory {
            initializer { CounterModel(get(ViewModelProvider.AndroidViewModelFactory.APPLICATION_KEY)!!, start) }
        }
    }
}

private class PreferencesStore(context: Context) : KeyValueStore {
    private val preferences = context.getSharedPreferences("mtc_counter", Context.MODE_PRIVATE)
    override fun get(key: String): String? = preferences.getString(key, null)
    override fun set(key: String, value: String) = preferences.edit().putString(key, value).apply()
}

private class MemoryStore : KeyValueStore {
    private val values = HashMap<String, String>()
    override fun get(key: String) = values[key]
    override fun set(key: String, value: String) { values[key] = value }
}
