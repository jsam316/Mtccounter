package com.mtc.counter

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Color
import android.graphics.pdf.PdfRenderer
import android.os.ParcelFileDescriptor
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.test.assertCountEquals
import androidx.compose.ui.test.assertIsNotEnabled
import androidx.compose.ui.test.hasAnyAncestor
import androidx.compose.ui.test.hasSetTextAction
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.isDialog
import androidx.compose.ui.test.junit4.createEmptyComposeRule
import androidx.compose.ui.test.onAllNodesWithContentDescription
import androidx.compose.ui.test.onAllNodesWithText
import androidx.compose.ui.test.onFirst
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performTextInput
import androidx.compose.ui.test.performTouchInput
import androidx.compose.ui.test.click
import androidx.compose.ui.test.swipeDown
import androidx.compose.ui.test.swipeRight
import androidx.compose.ui.test.swipeUp
import androidx.test.core.app.ActivityScenario
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import com.mtc.counter.core.Offertory
import com.mtc.counter.core.OffertoryColumn
import com.mtc.counter.core.OffertorySignature
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import java.io.File

/** Uses the real screens the way a person does, on an emulator. */
@RunWith(AndroidJUnit4::class)
class AppTest {
    @get:Rule val ui = createEmptyComposeRule()
    private val context = InstrumentationRegistry.getInstrumentation().targetContext
    private val inDialog = hasAnyAncestor(isDialog())
    private lateinit var app: ActivityScenario<MainActivity>

    @Before fun open() {
        context.getSharedPreferences("mtc_counter", Context.MODE_PRIVATE).edit().clear().commit()
        app = ActivityScenario.launch(MainActivity::class.java)
    }

    @After fun close() = app.close()

    /** Closed and opened again, reading only what was saved. */
    private fun reopen() {
        app.close()
        app = ActivityScenario.launch(MainActivity::class.java)
    }

    /** Taps the name in a counter row; the middle of the row is the − button. */
    private fun count(row: String) =
        ui.onNodeWithContentDescription(row).performScrollTo().performTouchInput { click(Offset(width * 0.15f, centerY)) }

    @Test fun countLockSaveAndFindTheRecord() {
        repeat(3) { count("Male: $it") }
        ui.onNodeWithContentDescription("Subtract one female").performClick() // at zero: must not add one
        count("Female: 0")
        ui.onNodeWithContentDescription("Subtract one male").performClick()
        ui.onNodeWithText("Add Round").performScrollTo().performClick()
        count("Male: 0")

        ui.onNodeWithContentDescription("Lock counting").performScrollTo().performClick()
        ui.onNodeWithText("History").assertDoesNotExist()
        ui.onNodeWithText("Save Record").assertIsNotEnabled()
        count("Female: 0")

        reopen()
        ui.onNodeWithContentDescription("Male: 1").assertExists()
        ui.onNodeWithContentDescription("Female: 1").assertExists()
        ui.onNodeWithText("Save Record").performScrollTo().performClick()
        ui.onNodeWithText("Total 5 (Male 3, Female 2)", substring = true).assertExists()
        ui.onNodeWithText("Save").performClick()
        ui.onNodeWithText("OK").performClick()
        ui.onNodeWithContentDescription("Male: 0").assertExists()

        reopen()
        ui.onNodeWithText("History").performClick()
        ui.onNodeWithText("3 Male").performClick()
        ui.onNodeWithText("Rounds (1)").assertExists()
        ui.onNodeWithContentDescription("Delete").performClick()
        ui.onNodeWithText("Delete").performClick()
        ui.onNodeWithText("No records yet").assertExists()
    }

    @Test fun signingLocksTheOffertory() {
        ui.onNodeWithText("Offertory").performClick()
        ui.onNodeWithText("Currency").performClick()
        ui.onNode(hasText("KWD – Kuwaiti Dinar") and inDialog).performClick()
        ui.onNodeWithContentDescription("20 units").performScrollTo().performTextInput("3")
        ui.onAllNodesWithText("60.000").onFirst().assertExists()

        for (i in 0..1) {
            ui.onAllNodesWithContentDescription("Signature box")[i].performScrollTo().performTouchInput { swipeRight() }
            ui.onAllNodesWithText("Sign here").assertCountEquals(1 - i)
        }
        ui.onNodeWithText("Signatures done.", substring = true).assertExists()
        ui.onNodeWithContentDescription("20 units").assertIsNotEnabled()
        reopen()
        ui.onNodeWithText("Offertory").performClick()
        ui.onNodeWithText("Signatures done.", substring = true).assertExists()
        ui.onNodeWithText("Start a new sheet").performScrollTo().performClick()
        ui.onNode(hasText("Start a new sheet") and inDialog).performClick()
        ui.onNodeWithText("Signatures done.", substring = true).assertDoesNotExist()
    }

    @Test fun aFinishedSignatureChangesOnlyAfterClear() {
        val pad = { ui.onAllNodesWithContentDescription("Signature box").onFirst().performScrollTo() }
        fun saved(): Map<String, *> {
            ui.waitForIdle()
            return context.getSharedPreferences("mtc_counter", Context.MODE_PRIVATE).all.toMap()
        }
        ui.onNodeWithText("Offertory").performClick()
        ui.onNodeWithText("Currency").performClick()
        ui.onNode(hasText("KWD – Kuwaiti Dinar") and inDialog).performClick()
        ui.onNodeWithContentDescription("20 units").performScrollTo().performTextInput("3")

        // Several strokes make one signature.
        pad().performTouchInput { swipeRight() }
        val first = saved()
        pad().performTouchInput { swipeDown() }
        val signed = saved()
        assertNotEquals(first, signed)

        // After a pause it is finished: a swipe over it scrolls instead.
        ui.mainClock.advanceTimeBy(6000)
        pad().performTouchInput { swipeUp() }
        assertEquals(signed, saved())
        reopen()
        ui.onNodeWithText("Offertory").performClick()
        pad().performTouchInput { swipeUp() }
        assertEquals(signed, saved())

        ui.onNodeWithText("Clear").performScrollTo().performClick()
        ui.onAllNodesWithText("Sign here").assertCountEquals(2)
        pad().performTouchInput { swipeRight() }
        ui.onAllNodesWithText("Sign here").assertCountEquals(1)
    }

    @Test fun malayalamIsRemembered() {
        ui.onNodeWithText("Settings").performClick()
        ui.onNodeWithText("മലയാളം").performClick()
        ui.onNodeWithText("കൗണ്ടർ").performClick()
        ui.onNodeWithContentDescription("പുരുഷൻ: 0").assertExists()
        reopen()
        ui.onNodeWithContentDescription("പുരുഷൻ: 0").assertExists()
    }

    @Test fun detailsAreKeptAsTyped() {
        ui.onNodeWithText("SERVICE DETAILS").performClick()
        ui.onNode(hasSetTextAction() and hasText("Parish")).performTextInput("Ebenezer")
        ui.onNodeWithText("Done").performClick()
        ui.onNodeWithText("Ebenezer", substring = true).assertExists()
    }

    @Test fun theOffertoryPdfHasOneLandscapePageWithInkOnIt() {
        val sheet = Offertory.empty("KWD").withUnits(3, OffertoryColumn.OFFERTORY, "20")
            .withSignature(0) { it.withName("മാത്യു").withColor("blue").plusStroke(listOf(100, 500, 900, 500)) }
        val file = File(context.cacheDir, "test.pdf")
        file.outputStream().use { OffertoryPdf.write(sheet.report("St. Thomas", "2026-11-10"), it) }
        PdfRenderer(ParcelFileDescriptor.open(file, ParcelFileDescriptor.MODE_READ_ONLY)).use { pdf ->
            assertEquals(1, pdf.pageCount)
            pdf.openPage(0).use { page ->
                assertEquals(842 to 595, page.width to page.height)
                val picture = Bitmap.createBitmap(page.width * 2, page.height * 2, Bitmap.Config.ARGB_8888).apply { eraseColor(Color.WHITE) }
                page.render(picture, null, null, PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY)
                val pixels = IntArray(picture.width * picture.height)
                picture.getPixels(pixels, 0, picture.width, 0, 0, picture.width, picture.height)
                assertTrue("drawn on", pixels.count { it != Color.WHITE } > 5000)
                val blue = OffertorySignature.ink("blue").rgb or Color.BLACK
                assertTrue("signed in blue", pixels.any { it == blue })
                // Looked at by a person: see android-screenshots in the workflow.
                File(context.getExternalFilesDir(null), "offertory-pdf.png").outputStream().use { picture.compress(Bitmap.CompressFormat.PNG, 100, it) }
            }
        }
    }
}
