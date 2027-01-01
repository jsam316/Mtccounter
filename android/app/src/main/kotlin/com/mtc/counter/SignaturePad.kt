package com.mtc.counter

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import com.mtc.counter.core.OffertorySignature
import com.mtc.counter.core.tr
import kotlin.math.abs
import kotlin.math.roundToInt

/**
 * A white box to sign in. Strokes are reported in the signature's own grid
 * (0…1000 each way), so they look the same at any size and in the PDF.
 *
 * A [finished] signature takes no more strokes, so scrolling over it can't
 * mark it. [onPen] says when the pen goes down (true) and up (false).
 */
@Composable
fun SignaturePad(strokes: List<List<Int>>, color: Color, enabled: Boolean, finished: Boolean, onPen: (Boolean) -> Unit, onStroke: (List<Int>) -> Unit) {
    var current by remember { mutableStateOf(emptyList<Int>()) }
    val report by rememberUpdatedState(onStroke)
    val pen by rememberUpdatedState(onPen)
    val shape = RoundedCornerShape(10.dp)
    val name = tr("Signature box")
    Box(
        Modifier.fillMaxWidth().aspectRatio(OffertorySignature.ASPECT.toFloat()).alpha(if (enabled) 1f else 0.55f).clip(shape)
            .background(Color.White).border(1.dp, MaterialTheme.colorScheme.outline, shape).semantics { contentDescription = name }
            .pointerInput(enabled, finished) {
                if (!enabled || finished) return@pointerInput
                awaitEachGesture {
                    fun add(at: Offset) {
                        fun grid(part: Float, whole: Int) = (part / whole * OffertorySignature.GRID).roundToInt().coerceIn(0, OffertorySignature.GRID)
                        val x = grid(at.x, size.width)
                        val y = grid(at.y, size.height)
                        val n = current.size
                        // Skip tiny movements so a signature stays a few hundred numbers.
                        if (n >= 2 && abs(x - current[n - 2]) < 3 && abs(y - current[n - 1]) < 6) return
                        if (n < OffertorySignature.MAX_STROKE_NUMBERS) current = current + listOf(x, y)
                    }
                    // Taking every movement keeps the screen from scrolling under the pen.
                    val down = awaitFirstDown().also { it.consume() }
                    pen(true)
                    try {
                        current = emptyList()
                        add(down.position)
                        while (true) {
                            val change = awaitPointerEvent().changes.firstOrNull { it.id == down.id } ?: break
                            if (!change.pressed) break
                            change.historical.forEach { add(it.position) }
                            add(change.position)
                            change.consume()
                        }
                    } finally {
                        pen(false)
                    }
                    val stroke = current
                    current = emptyList()
                    if (stroke.size >= 2) report(stroke)
                }
            },
        contentAlignment = Alignment.BottomCenter,
    ) {
        Canvas(Modifier.fillMaxSize()) {
            val path = Path()
            for (s in strokes + listOf(current)) {
                if (s.size < 2) continue
                fun x(i: Int) = s[i] * size.width / OffertorySignature.GRID
                fun y(i: Int) = s[i + 1] * size.height / OffertorySignature.GRID
                path.moveTo(x(0), y(0))
                if (s.size == 2) path.lineTo(x(0) + 0.1f, y(0)) // a tap shows as a dot
                for (i in 2 until s.size - 1 step 2) path.lineTo(x(i), y(i))
            }
            drawPath(path, color, style = Stroke(2.2.dp.toPx(), cap = StrokeCap.Round, join = StrokeJoin.Round))
        }
        if (strokes.isEmpty() && current.isEmpty()) {
            Text(tr("Sign here"), Modifier.padding(bottom = 6.dp), color = Color(0xFF6B7280), style = MaterialTheme.typography.bodySmall)
        }
    }
}
