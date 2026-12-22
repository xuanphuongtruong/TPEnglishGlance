package com.thuphuc.tpenglishglance

import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Handler
import android.os.Looper

/** Nút "Đọc" và "Từ tiếp" trên thông báo và widget. Chạy được khi máy đang khóa. */
class ActionReceiver : BroadcastReceiver() {
    override fun onReceive(c: Context, i: Intent) {
        when (i.action) {
            NEXT -> GlanceEngine.next(c)
            SPEAK -> {
                val w = GlanceEngine.current(c) ?: return
                val pending = goAsync()
                var open = true
                val close = { if (open) { open = false; pending.finish() } }
                Handler(Looper.getMainLooper()).postDelayed(close, 8000)
                Speaker.speak(c, w.text, GlanceEngine.deck!!.rate) { close() }
            }
        }
    }

    companion object {
        const val NEXT = "com.thuphuc.tpenglishglance.NEXT"
        const val SPEAK = "com.thuphuc.tpenglishglance.SPEAK"
        fun intent(c: Context, action: String): PendingIntent = PendingIntent.getBroadcast(
            c, 0, Intent(c, ActionReceiver::class.java).setAction(action),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
    }
}

/** Chạy lại sau khi khởi động máy hoặc cập nhật app. */
class BootReceiver : BroadcastReceiver() {
    override fun onReceive(c: Context, i: Intent) {
        if (i.action == Intent.ACTION_BOOT_COMPLETED || i.action == Intent.ACTION_MY_PACKAGE_REPLACED) {
            GlanceService.sync(c)
        }
    }
}
