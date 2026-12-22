package com.thuphuc.tpenglishglance

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.ServiceInfo
import android.graphics.Typeface
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.text.SpannableStringBuilder
import android.text.style.RelativeSizeSpan
import android.text.style.StyleSpan
import android.util.Log
import android.widget.RemoteViews

/**
 * Giữ thông báo từ vựng trên màn khóa. Đếm 30 giây chỉ khi màn hình sáng.
 * Từ mới được chuẩn bị lúc TẮT màn hình, nên bật lên là thấy ngay.
 */
class GlanceService : Service() {
    private val main = Handler(Looper.getMainLooper())
    private val tick = object : Runnable {
        override fun run() {
            advance("tick")
            schedule()
        }
    }
    private val repost: () -> Unit = { notifyNow() }
    private var wasWallpaper = false

    private val screen = object : BroadcastReceiver() {
        override fun onReceive(c: Context, i: Intent) {
            if (i.action == Intent.ACTION_SCREEN_OFF) {
                main.removeCallbacks(tick)
                advance("screen_off")
                paintWallpaper()
            } else schedule()
        }
    }

    override fun onBind(i: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        createChannel()
        Speaker.warmUp(this)
        registerReceiver(screen, IntentFilter().apply {
            addAction(Intent.ACTION_SCREEN_ON)
            addAction(Intent.ACTION_SCREEN_OFF)
        })
        GlanceEngine.listeners += repost
    }

    override fun onStartCommand(i: Intent?, flags: Int, id: Int): Int {
        // Đã gọi startForegroundService thì bắt buộc phải startForeground, kể cả khi sắp dừng.
        if (Build.VERSION.SDK_INT >= 34) {
            startForeground(ID, build(), ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE)
        } else startForeground(ID, build())
        val d = GlanceEngine.load(this)
        if (d == null || !d.enabled) {
            stopSelf()
            return START_NOT_STICKY
        }
        if (d.wallpaper && !wasWallpaper) paintWallpaper()
        wasWallpaper = d.wallpaper
        if ((getSystemService(POWER_SERVICE) as PowerManager).isInteractive) schedule()
        return START_STICKY
    }

    override fun onDestroy() {
        main.removeCallbacks(tick)
        GlanceEngine.listeners -= repost
        unregisterReceiver(screen)
        super.onDestroy()
    }

    private fun schedule() {
        main.removeCallbacks(tick)
        main.postDelayed(tick, GlanceEngine.deck?.intervalMs ?: 30_000)
    }

    private fun advance(why: String) {
        if (GlanceEngine.inQuiet(this)) return
        GlanceEngine.next(this)
        Log.i(TAG, "$why -> ${GlanceEngine.pos} ${GlanceEngine.current(this)?.text}")
    }

    private fun paintWallpaper() {
        if (GlanceEngine.deck?.wallpaper != true) return
        GlanceEngine.current(this)?.let { WallpaperPainter.paint(this, it) }
    }

    private fun notifyNow() {
        (getSystemService(NOTIFICATION_SERVICE) as NotificationManager).notify(ID, build())
    }

    private fun createChannel() {
        // DEFAULT (không phải LOW) để không bị xếp vào nhóm "im lặng" mà nhiều máy ẩn trên màn khóa.
        val ch = NotificationChannel(CHANNEL, getString(R.string.channel_name),
            NotificationManager.IMPORTANCE_DEFAULT).apply {
            setSound(null, null)
            enableVibration(false)
            setShowBadge(false)
            lockscreenVisibility = Notification.VISIBILITY_PUBLIC
        }
        (getSystemService(NOTIFICATION_SERVICE) as NotificationManager).createNotificationChannel(ch)
    }

    private fun build(): Notification {
        val w = GlanceEngine.current(this)
        val vi = GlanceEngine.deck?.vi ?: true
        val open = PendingIntent.getActivity(this, 0, Intent(this, MainActivity::class.java),
            PendingIntent.FLAG_IMMUTABLE)
        fun action(icon: Int, label: String, act: String) = Notification.Action.Builder(
            android.graphics.drawable.Icon.createWithResource(this, icon), label,
            ActionReceiver.intent(this, act)).build()
        return Notification.Builder(this, CHANNEL)
            .setSmallIcon(R.drawable.ic_stat_glance)
            .setColor(0xFF6E141C.toInt())
            .setContentTitle(w?.let { "${it.text}  ${it.ipa}" } ?: getString(R.string.app_name))
            .setContentText(w?.mean)
            .setStyle(Notification.DecoratedCustomViewStyle())
            .setCustomContentView(views(R.layout.notif_small, w))
            .setCustomBigContentView(views(R.layout.notif_big, w))
            .setContentIntent(open)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setCategory(Notification.CATEGORY_STATUS)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setShowWhen(false)
            .addAction(action(R.drawable.ic_speak, if (vi) "🔊 Đọc" else "🔊 Listen", ActionReceiver.SPEAK))
            .addAction(action(R.drawable.ic_next, if (vi) "Từ tiếp" else "Next", ActionReceiver.NEXT))
            .apply {
                if (Build.VERSION.SDK_INT >= 31) {
                    setForegroundServiceBehavior(Notification.FOREGROUND_SERVICE_IMMEDIATE)
                }
            }
            .build()
    }

    /** Nút loa nằm ngay trên thông báo thu gọn, không phải mở rộng mới thấy. */
    private fun views(layout: Int, w: Word?) = RemoteViews(packageName, layout).apply {
        setTextViewText(R.id.word, w?.let { x ->
            SpannableStringBuilder(x.text).append("  ").append(x.ipa).apply {
                setSpan(RelativeSizeSpan(.75f), x.text.length, length, 0)
                setSpan(StyleSpan(Typeface.BOLD), 0, x.text.length, 0)
            }
        } ?: getString(R.string.app_name))
        setTextViewText(R.id.mean, w?.mean ?: "")
        if (layout == R.layout.notif_big) setTextViewText(R.id.ex, w?.let { "${it.ex}\n${it.exVi}" } ?: "")
        setOnClickPendingIntent(R.id.speak, ActionReceiver.intent(this@GlanceService, ActionReceiver.SPEAK))
    }

    companion object {
        private const val TAG = "GlanceService"
        private const val CHANNEL = "glance_words"
        private const val ID = 30

        /** Bật/tắt service theo cài đặt đang lưu. */
        fun sync(c: Context) {
            val i = Intent(c, GlanceService::class.java)
            try {
                if (GlanceEngine.load(c)?.enabled == true) c.startForegroundService(i) else c.stopService(i)
            } catch (e: IllegalStateException) {
                Log.w(TAG, "Chưa được phép chạy nền", e) // app mở lại sẽ thử lần nữa
            }
        }
    }
}
