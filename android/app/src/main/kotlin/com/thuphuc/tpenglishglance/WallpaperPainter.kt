package com.thuphuc.tpenglishglance

import android.app.WallpaperManager
import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Shader
import android.graphics.Typeface
import android.os.PowerManager
import android.text.Layout
import android.text.StaticLayout
import android.text.TextPaint
import android.util.Log
import java.util.concurrent.Executors

/**
 * Vẽ hình nền màn khóa chữ to. Chữ nằm giữa màn hình, chừa nửa trên cho đồng hồ và thông báo.
 *
 * CHỈ dùng màu xám (R = G = B). Android 14+ lấy bảng màu cả máy từ hình nền khóa; có màu thì mỗi từ
 * cho ra một bảng màu hơi khác, và hệ thống khởi tạo lại mọi app đang mở sau mỗi lần đổi từ.
 */
object WallpaperPainter {
    private val io = Executors.newSingleThreadExecutor()

    fun paint(c: Context, w: Word) {
        val app = c.applicationContext
        // Màn hình vừa tắt, giữ CPU đủ lâu để vẽ xong.
        val lock = (app.getSystemService(Context.POWER_SERVICE) as PowerManager)
            .newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "tpenglishglance:wallpaper")
        lock.acquire(10_000)
        io.execute {
            try {
                val m = app.resources.displayMetrics
                val bmp = render(minOf(m.widthPixels, m.heightPixels), maxOf(m.widthPixels, m.heightPixels), w)
                WallpaperManager.getInstance(app).setBitmap(bmp, null, false, WallpaperManager.FLAG_LOCK)
                bmp.recycle()
                Log.i("GlanceWallpaper", "painted ${w.text}")
            } catch (e: Exception) {
                Log.w("GlanceWallpaper", "Không đặt được hình nền", e)
            } finally {
                if (lock.isHeld) lock.release()
            }
        }
    }

    fun clear(c: Context) {
        val app = c.applicationContext
        io.execute {
            try {
                WallpaperManager.getInstance(app).clear(WallpaperManager.FLAG_LOCK)
            } catch (e: Exception) {
                Log.w("GlanceWallpaper", "Không gỡ được hình nền", e)
            }
        }
    }

    private fun render(width: Int, height: Int, w: Word): Bitmap {
        val bmp = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
        val cv = Canvas(bmp)
        cv.drawPaint(Paint().apply {
            shader = LinearGradient(0f, 0f, 0f, height.toFloat(),
                0xFF262626.toInt(), 0xFF000000.toInt(), Shader.TileMode.CLAMP)
        })
        val pad = width * .08f
        val box = (width - 2 * pad).toInt()
        var y = height * .50f
        fun draw(text: String, size: Float, color: Long, face: Typeface, gap: Float) {
            val p = TextPaint(Paint.ANTI_ALIAS_FLAG)
            p.color = color.toInt(); p.typeface = face; p.textSize = size
            val longest = text.split(' ').maxOf { p.measureText(it) }
            if (longest > box) p.textSize = size * box / longest // không gãy giữa từ
            val l = StaticLayout.Builder.obtain(text, 0, text.length, p, box)
                .setAlignment(Layout.Alignment.ALIGN_CENTER).build()
            cv.save(); cv.translate(pad, y); l.draw(cv); cv.restore()
            y += l.height + gap
        }
        val serif = Typeface.create(Typeface.SERIF, Typeface.BOLD)
        draw(w.text, width * if (w.text.contains(' ')) .13f else .19f, 0xFFFFFFFF, serif, width * .02f)
        draw(w.ipa, width * .05f, 0xFFBDBDBD, Typeface.DEFAULT, width * .04f)
        draw(w.mean, width * .065f, 0xFFF2F2F2, Typeface.DEFAULT_BOLD, 0f)
        return bmp
    }
}
