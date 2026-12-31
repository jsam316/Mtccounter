package com.mtc.counter.core

import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.booleanOrNull
import kotlin.math.abs
import kotlin.math.roundToInt

// Reading JSON that may be damaged or edited by hand: a value of the wrong
// type is treated as absent, never as an error.

internal fun JsonElement?.obj(): JsonObject? = this as? JsonObject
internal fun JsonElement?.list(): List<JsonElement> = (this as? JsonArray).orEmpty()
internal fun JsonElement?.text(): String? = (this as? JsonPrimitive)?.takeIf { it.isString }?.content
internal fun JsonElement?.bool(): Boolean = (this as? JsonPrimitive)?.takeIf { !it.isString }?.booleanOrNull ?: false

/** A whole number stored as a number or as text; null when it is neither. */
internal fun JsonElement?.intOrNull(): Int? {
    val p = this as? JsonPrimitive ?: return null
    val value = p.content.trim().toDoubleOrNull() ?: return null
    if (!value.isFinite() || abs(value) >= 1e15) return null
    return value.coerceIn(Int.MIN_VALUE.toDouble(), Int.MAX_VALUE.toDouble()).roundToInt()
}

internal fun JsonElement?.names(): List<String> = list().mapNotNull { it.text() }
