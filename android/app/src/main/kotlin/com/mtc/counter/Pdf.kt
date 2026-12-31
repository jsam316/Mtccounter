package com.mtc.counter

import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Path
import android.graphics.Typeface
import android.graphics.pdf.PdfDocument
import com.mtc.counter.core.AttendanceRecord
import com.mtc.counter.core.OffertoryMoney
import com.mtc.counter.core.OffertoryReport
import com.mtc.counter.core.OffertorySignature
import java.io.OutputStream
import java.time.LocalDateTime
import java.time.format.DateTimeFormatter
import java.time.format.FormatStyle

private fun font(size: Float, bold: Boolean = false, italic: Boolean = false, align: Paint.Align = Paint.Align.LEFT) =
    Paint(Paint.ANTI_ALIAS_FLAG or Paint.SUBPIXEL_TEXT_FLAG).apply {
        color = Color.BLACK
        textSize = size
        textAlign = align
        typeface = Typeface.create(Typeface.SANS_SERIF, if (bold) Typeface.BOLD else if (italic) Typeface.ITALIC else Typeface.NORMAL)
    }

/**
 * Draws the offertory counting sheet as a one-page landscape A4 PDF in the
 * layout of the church's paper form, the same as the web and iPhone apps' PDF.
 */
object OffertoryPdf {
    private const val MM = 72f / 25.4f

    fun write(report: OffertoryReport, out: OutputStream) {
        val pdf = PdfDocument()
        try {
            val page = pdf.startPage(PdfDocument.PageInfo.Builder(842, 595, 1).create())
            Sheet(page.canvas).draw(report)
            pdf.finishPage(page)
            pdf.writeTo(out)
        } finally {
            pdf.close()
        }
    }

    /** Positions are in millimetres from the top left of the page. */
    private class Sheet(private val canvas: Canvas) {
        private val pen = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.STROKE; color = Color.BLACK }

        private fun line(x1: Float, y1: Float, x2: Float, y2: Float, width: Float) {
            pen.strokeWidth = width * MM
            canvas.drawLine(x1 * MM, y1 * MM, x2 * MM, y2 * MM, pen)
        }

        /** Text with its baseline at [y]. */
        private fun text(s: String, x: Float, y: Float, p: Paint) = canvas.drawText(s, x * MM, y * MM, p)

        /** The first part of the text that fits in [width]. */
        private fun clipped(s: String, width: Float, p: Paint) = s.take(p.breakText(s, true, width * MM, null))

        /** Centred text that shrinks when a narrow cell needs it. */
        private fun fit(s: String, x: Float, y: Float, width: Float, size: Float, bold: Boolean = false) {
            val p = font(size, bold, align = Paint.Align.CENTER)
            while (p.textSize > 5 && p.measureText(s) > (width - 1) * MM) p.textSize -= 0.5f
            text(s, x, y, p)
        }

        fun draw(r: OffertoryReport) {
            val pageW = 297f
            val left = 15f
            val right = pageW - 15f
            val label = font(8f, bold = true)
            val written = font(12f)

            // Heading
            fit(r.church, pageW / 2, 18f, right - left, 14f, bold = true)
            text("OFFERTORY COLLECTION ON", left + 12, 28f, label)
            text("Venue :", 150f, 28f, label)
            line(left + 54, 28.8f, 143f, 28.8f, 0.2f)
            line(163f, 28.8f, right - 12, 28.8f, 0.2f)
            text(r.date, left + 56, 27.6f, written)
            text(clipped(r.venue, right - 12 - 165, written), 165f, 27.6f, written)

            // Table: Denomination (value + X), then one group of UNIT | major |
            // minor per column (5 as on the paper form, up to 7).
            val top = 34f
            val headH = 8f
            val subH = 6.5f
            val rowH = minOf(7.6f, (150 - top - headH - subH) / (r.rows.size + 1))
            val denomW = 22f
            val xW = 11f
            val groupW = (right - left - denomW - xW) / r.columns.size
            val subW = listOf(groupW * 0.27f, groupW * 0.40f, groupW * 0.33f)
            fun groupX(g: Int) = left + denomW + xW + g * groupW
            fun subX(g: Int, s: Int) = groupX(g) + subW.take(s).sum()
            val bodyTop = top + headH + subH
            val bottom = bodyTop + rowH * (r.rows.size + 1)

            fit("Denomination", left + (denomW + xW) / 2, top + 5.4f, denomW + xW, 9.5f, bold = true)
            r.columns.forEachIndexed { g, name ->
                fit(name, groupX(g) + groupW / 2, top + 5.4f, groupW, 9.5f, bold = true)
                r.subheads.forEachIndexed { s, head -> fit(head, subX(g, s) + subW[s] / 2, top + headH + 4.4f, subW[s], 8f) }
            }
            r.rows.forEachIndexed { i, row ->
                val y = bodyTop + rowH * i + rowH * 0.68f
                fit(row.label, left + denomW / 2, y, denomW, 10.5f)
                fit("X", left + denomW + xW / 2, y, xW, 10.5f)
                row.cells.forEachIndexed { g, cell ->
                    listOf(cell.unit, cell.major, cell.minor).forEachIndexed { s, v ->
                        fit(v, subX(g, s) + subW[s] / 2, y, subW[s], 10.5f, bold = g == r.columns.lastIndex)
                    }
                }
            }
            val totalY = bodyTop + rowH * r.rows.size + rowH * 0.68f
            fit(r.totalLabel, left + (denomW + xW) / 2, totalY, denomW + xW, 9f, bold = true)
            r.totals.forEachIndexed { g, total ->
                fit(total.major, subX(g, 1) + subW[1] / 2, totalY, subW[1], 11f, bold = true)
                fit(total.minor, subX(g, 2) + subW[2] / 2, totalY, subW[2], 11f, bold = true)
            }

            // Grid: thick frame and group dividers, thin cell lines
            pen.strokeWidth = 0.5f * MM
            canvas.drawRect(left * MM, top * MM, right * MM, bottom * MM, pen)
            line(left, top + headH, right, top + headH, 0.5f)
            line(left, bottom - rowH, right, bottom - rowH, 0.5f)
            line(left + denomW, bodyTop, left + denomW, bottom - rowH, 0.2f)
            for (i in r.rows.indices) line(left, bodyTop + rowH * i, right, bodyTop + rowH * i, 0.2f)
            for (g in r.columns.indices) {
                line(groupX(g), top, groupX(g), bottom, 0.5f)
                for (s in 1..2) line(subX(g, s), top + headH, subX(g, s), bottom, 0.2f)
            }

            // Amount in words
            var y = bottom + 14
            text(r.wordsLabel, left + 2, y, label)
            val wordsX = left + 4 + label.measureText(r.wordsLabel) / MM
            text(clipped(r.words, right - 12 - wordsX - 2, written), wordsX + 2, y - 0.6f, written)
            line(wordsX, y + 0.8f, right - 12, y + 0.8f, 0.2f)

            // Signature lines, with any signatures drawn on screen and the names
            y += 21
            text("Signature (1):", left + 2, y, label)
            text("Signature (2):", 160f, y, label)
            listOf(left + 26 to 125f, 184f to right - 12).forEachIndexed { i, (from, to) ->
                line(from, y + 0.8f, to, y + 0.8f, 0.2f)
                r.signatures.getOrNull(i)?.let { signature(it, from, to, y) }
            }

            val made = DateTimeFormatter.ofLocalizedDateTime(FormatStyle.MEDIUM, FormatStyle.SHORT).format(LocalDateTime.now())
            text("Generated by MTC Counter App · $made", pageW / 2, 204f, font(7f, italic = true, align = Paint.Align.CENTER))
        }

        private fun signature(s: OffertorySignature, from: Float, to: Float, y: Float) {
            val height = 15f
            val width = height * OffertorySignature.ASPECT
            val boxLeft = (from + to) / 2 - width / 2
            val boxTop = y + 0.8f - height
            val ink = Paint(pen).apply {
                color = Color.BLACK or OffertorySignature.ink(s.color).rgb
                strokeWidth = 0.35f * MM
                strokeCap = Paint.Cap.ROUND
                strokeJoin = Paint.Join.ROUND
            }
            for (stroke in s.strokes) {
                fun px(i: Int) = (boxLeft + stroke[i] * width / OffertorySignature.GRID) * MM
                fun py(i: Int) = (boxTop + stroke[i + 1] * height / OffertorySignature.GRID) * MM
                val path = Path().apply { moveTo(px(0), py(0)) }
                if (stroke.size == 2) path.lineTo(px(0) + 0.1f, py(0)) // a tap shows as a dot
                for (i in 2 until stroke.size - 1 step 2) path.lineTo(px(i), py(i))
                canvas.drawPath(path, ink)
            }
            val small = font(9f, align = Paint.Align.CENTER)
            text(clipped(s.name, to - from, small), (from + to) / 2, y + 5, small)
        }
    }
}

/** The list of saved services as a PDF. */
object AttendancePdf {
    fun write(records: List<AttendanceRecord>, out: OutputStream) {
        val pdf = PdfDocument()
        try {
            var number = 1
            fun newPage() = pdf.startPage(PdfDocument.PageInfo.Builder(595, 842, number++).create())
            var page = newPage()
            var y = 58f
            page.canvas.drawText("MTC Counter — Attendance Export", 40f, y, font(18f, bold = true))
            y += 30
            val text = font(12f).apply { color = Color.DKGRAY }
            for (r in records) {
                if (y > 780) {
                    pdf.finishPage(page)
                    page = newPage()
                    y = 52f
                }
                var line = "${r.date}  |  M:${r.totalMale}  F:${r.totalFemale}  T:${r.total}"
                r.offertory?.let { line += "  |  Offertory: ${OffertoryMoney.plain(it.totalMinor, it.currencyInfo)}" }
                page.canvas.drawText(line, 40f, y, text)
                y += 18
                if (r.celebrant.isNotEmpty()) {
                    page.canvas.drawText("Celebrant: ${r.celebrant}", 56f, y, text)
                    y += 18
                }
            }
            pdf.finishPage(page)
            pdf.writeTo(out)
        } finally {
            pdf.close()
        }
    }
}
