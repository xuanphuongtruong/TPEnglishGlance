package com.thuphuc.tpenglishglance

import android.Manifest
import android.app.NotificationManager
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null
    private var pendingPermission: MethodChannel.Result? = null
    private val push: () -> Unit = { channel?.invokeMethod("position", GlanceEngine.pos) }

    // Đổi hình nền làm hệ thống khởi tạo lại activity. Giữ engine để người dùng vẫn ở đúng màn đang mở.
    override fun provideFlutterEngine(context: Context): FlutterEngine =
        kept ?: FlutterEngine(context.applicationContext).also { kept = it }

    override fun shouldDestroyEngineWithHost(): Boolean {
        if (isChangingConfigurations) return false
        kept = null
        return true
    }

    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        channel = MethodChannel(engine.dartExecutor.binaryMessenger, "tpenglishglance/native").apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "syncDeck" -> {
                        val hadWallpaper = GlanceEngine.load(applicationContext)?.wallpaper == true
                        GlanceEngine.save(applicationContext, call.arguments as String)
                        val d = GlanceEngine.deck!!
                        GlanceService.sync(applicationContext)
                        if (hadWallpaper && !d.wallpaper) WallpaperPainter.clear(applicationContext)
                        result.success(null)
                    }
                    "position" -> { GlanceEngine.load(applicationContext); result.success(GlanceEngine.pos) }
                    "next" -> { GlanceEngine.next(applicationContext); result.success(GlanceEngine.pos) }
                    "speak" -> Speaker.speak(applicationContext, call.argument<String>("text")!!,
                        call.argument<Double>("rate")!!.toFloat()) { ok ->
                        if (ok) result.success(null) else result.error("tts", "Không có giọng en-US", null)
                    }
                    "notificationsAllowed" -> result.success(allowed())
                    "requestNotifications" -> requestNotifications(result)
                    "openBatterySettings" -> {
                        open(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
                        result.success(null)
                    }
                    "openNotificationSettings" -> {
                        open(Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                            .putExtra(Settings.EXTRA_APP_PACKAGE, packageName))
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        }
        GlanceEngine.listeners += push
        Speaker.warmUp(applicationContext)
    }

    override fun cleanUpFlutterEngine(engine: FlutterEngine) {
        GlanceEngine.listeners -= push
        channel?.setMethodCallHandler(null)
        channel = null
        super.cleanUpFlutterEngine(engine)
    }

    private fun allowed() =
        (getSystemService(NOTIFICATION_SERVICE) as NotificationManager).areNotificationsEnabled()

    private fun requestNotifications(result: MethodChannel.Result) {
        if (allowed()) return result.success(true)
        if (Build.VERSION.SDK_INT < 33 || pendingPermission != null) return result.success(false)
        pendingPermission = result
        requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), REQ)
    }

    override fun onRequestPermissionsResult(code: Int, perms: Array<out String>, grants: IntArray) {
        super.onRequestPermissionsResult(code, perms, grants)
        if (code != REQ) return
        pendingPermission?.success(grants.firstOrNull() == PackageManager.PERMISSION_GRANTED)
        pendingPermission = null
    }

    private fun open(i: Intent) = try {
        startActivity(i)
    } catch (e: ActivityNotFoundException) {
        startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName")))
    }

    private companion object {
        const val REQ = 33
        var kept: FlutterEngine? = null
    }
}
