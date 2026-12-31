package com.mtc.counter

import android.content.ActivityNotFoundException
import android.content.ClipData
import android.content.Context
import android.content.Intent
import android.net.Uri
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.platform.LocalContext
import androidx.core.content.FileProvider
import androidx.core.net.toUri
import com.mtc.counter.core.AttendanceRecord
import com.mtc.counter.core.OffertoryReport
import com.mtc.counter.core.shareText
import com.mtc.counter.core.tr
import java.io.File
import java.io.IOException
import java.io.OutputStream

/** Hands text and files to the app the person picks (WhatsApp, Gmail, Drive, a printer…). */
class Sharing(private val context: Context, private val onError: (String) -> Unit) {
    fun offertoryPdf(report: OffertoryReport, isoDate: String) =
        file("MTC_Offertory_${isoDate.ifEmpty { "sheet" }}.pdf", "application/pdf") { OffertoryPdf.write(report, it) }

    fun attendancePdf(records: List<AttendanceRecord>) =
        file("MTC_Attendance.pdf", "application/pdf") { AttendancePdf.write(records, it) }

    /** Marked as UTF-8 at the start, so that Excel reads Malayalam names correctly. */
    fun csv(text: String) = file("MTC_Attendance.csv", "text/csv") { it.write("\uFEFF$text".toByteArray()) }

    fun text(record: AttendanceRecord) = choose(Intent(Intent.ACTION_SEND).setType("text/plain").putExtra(Intent.EXTRA_TEXT, record.shareText))

    fun whatsApp(record: AttendanceRecord) = try {
        context.startActivity(Intent(Intent.ACTION_VIEW, ("https://wa.me/?text=" + Uri.encode(record.shareText)).toUri()))
    } catch (_: ActivityNotFoundException) {
        text(record)
    }

    private fun file(name: String, type: String, write: (OutputStream) -> Unit) {
        try {
            val folder = File(context.cacheDir, "shared").apply { mkdirs() }
            val file = File(folder, name)
            file.outputStream().use(write)
            val uri = FileProvider.getUriForFile(context, context.packageName + ".files", file)
            choose(Intent(Intent.ACTION_SEND).setType(type).putExtra(Intent.EXTRA_STREAM, uri).putExtra(Intent.EXTRA_SUBJECT, name)
                .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION).apply { clipData = ClipData.newRawUri(name, uri) })
        } catch (e: IOException) {
            onError(tr("The file couldn't be created: {error}", "error" to e.localizedMessage.orEmpty()))
        }
    }

    private fun choose(intent: Intent) = context.startActivity(Intent.createChooser(intent, null))
}

@Composable
fun rememberSharing(): Sharing {
    val context = LocalContext.current
    var error by remember { mutableStateOf<String?>(null) }
    error?.let { MessageDialog(tr("Export"), it) { error = null } }
    return remember(context) { Sharing(context) { error = it } }
}
