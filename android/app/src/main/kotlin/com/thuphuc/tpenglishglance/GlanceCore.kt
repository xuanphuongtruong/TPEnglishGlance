package com.thuphuc.tpenglishglance

import org.json.JSONObject

/** Bản Kotlin của lib/core/schedule.dart. Phải khớp test/golden.json. */
object GlanceCore {
    private fun rawOrder(n: Int, seed: Int, round: Int): IntArray {
        val a = IntArray(n) { it }
        var s = (seed.toLong() + round.toLong() * 7919L) and 0x7fffffffL
        for (i in n - 1 downTo 1) {
            s = (s * 1103515245L + 12345L) and 0x7fffffffL
            val j = ((s shr 8) % (i + 1)).toInt()
            val t = a[i]; a[i] = a[j]; a[j] = t
        }
        return a
    }

    fun order(n: Int, seed: Int, round: Int): IntArray {
        val a = rawOrder(n, seed, round)
        if (n > 2 && round > 0 && rawOrder(n, seed, round - 1).last() == a[0]) {
            val t = a[0]; a[0] = a[1]; a[1] = t
        }
        return a
    }

    fun inQuiet(on: Boolean, start: Int, end: Int, minute: Int): Boolean = when {
        !on || start == end -> false
        start < end -> minute in start until end
        else -> minute >= start || minute < end
    }
}

data class Word(
    val text: String, val ipa: String, val pos: String,
    val mean: String, val ex: String, val exVi: String,
)

class Deck(json: String) {
    private val o = JSONObject(json)
    val seed = o.getInt("seed")
    val intervalMs = o.getLong("intervalSec") * 1000
    val quietOn = o.getBoolean("quietOn")
    val quietStart = o.getInt("quietStart")
    val quietEnd = o.getInt("quietEnd")
    val rate = o.getDouble("rate").toFloat()
    val enabled = o.getBoolean("enabled")
    val wallpaper = o.getBoolean("wallpaper")
    val vi = o.getString("lang") != "en"
    val words: List<Word> = o.getJSONArray("items").let { a ->
        List(a.length()) { i ->
            val w = a.getJSONObject(i)
            Word(w.getString("text"), w.getString("ipa"), w.getString("pos"),
                w.getString("mean"), w.getString("ex"), w.getString("exVi"))
        }
    }
    private var round = -1
    private var order = IntArray(0)

    fun wordAt(pos: Int): Word {
        val r = pos / words.size
        if (r != round) { order = GlanceCore.order(words.size, seed, r); round = r }
        return words[order[pos % words.size]]
    }

    fun inQuiet(minute: Int) = GlanceCore.inQuiet(quietOn, quietStart, quietEnd, minute)
}
