package com.thuphuc.tpenglishglance

import android.content.Context
import java.io.File
import java.util.Calendar

/** Giữ từ đang hiện. Dùng chung cho service, thông báo, widget và app; chỉ gọi trên main thread. */
object GlanceEngine {
    var deck: Deck? = null
        private set
    var pos = 0
        private set
    val listeners = mutableSetOf<() -> Unit>()

    private fun file(c: Context) = File(c.filesDir, "deck.json")
    private fun prefs(c: Context) = c.getSharedPreferences("glance", Context.MODE_PRIVATE)

    fun load(c: Context): Deck? {
        deck?.let { return it }
        val f = file(c)
        if (!f.exists()) return null
        return try {
            Deck(f.readText()).also {
                deck = it
                pos = if (prefs(c).getInt("seed", -1) == it.seed) prefs(c).getInt("pos", 0) else 0
            }
        } catch (e: Exception) {
            null // file hỏng: app sẽ ghi lại ở lần mở sau
        }
    }

    fun save(c: Context, json: String) {
        load(c)
        val d = Deck(json)
        val tmp = File(c.filesDir, "deck.tmp")
        tmp.writeText(json)
        if (!tmp.renameTo(file(c))) { file(c).writeText(json); tmp.delete() }
        if (deck?.seed != d.seed) pos = 0
        deck = d
        store(c)
        changed(c)
    }

    fun current(c: Context): Word? = load(c)?.wordAt(pos)

    fun inQuiet(c: Context): Boolean {
        val n = Calendar.getInstance()
        return load(c)?.inQuiet(n.get(Calendar.HOUR_OF_DAY) * 60 + n.get(Calendar.MINUTE)) ?: false
    }

    fun next(c: Context) {
        load(c) ?: return
        pos++
        store(c)
        changed(c)
    }

    private fun store(c: Context) {
        prefs(c).edit().putInt("seed", deck!!.seed).putInt("pos", pos).apply()
    }

    private fun changed(c: Context) {
        listeners.toList().forEach { it() }
        GlanceWidget.refresh(c)
    }
}
