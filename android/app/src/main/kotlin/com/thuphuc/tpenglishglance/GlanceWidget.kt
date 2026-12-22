package com.thuphuc.tpenglishglance

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews

/** Widget màn hình chính. */
class GlanceWidget : AppWidgetProvider() {
    override fun onUpdate(c: Context, m: AppWidgetManager, ids: IntArray) = m.updateAppWidget(ids, views(c))

    companion object {
        fun refresh(c: Context) {
            val m = AppWidgetManager.getInstance(c) ?: return
            val ids = m.getAppWidgetIds(ComponentName(c, GlanceWidget::class.java))
            if (ids.isNotEmpty()) m.updateAppWidget(ids, views(c))
        }

        private fun views(c: Context) = RemoteViews(c.packageName, R.layout.glance_widget).apply {
            val w = GlanceEngine.current(c)
            setTextViewText(R.id.word, w?.text ?: c.getString(R.string.app_name))
            setTextViewText(R.id.ipa, w?.ipa ?: "")
            setTextViewText(R.id.mean, w?.mean ?: c.getString(R.string.widget_empty))
            setOnClickPendingIntent(R.id.speak, ActionReceiver.intent(c, ActionReceiver.SPEAK))
            setOnClickPendingIntent(R.id.root, PendingIntent.getActivity(c, 0,
                Intent(c, MainActivity::class.java), PendingIntent.FLAG_IMMUTABLE))
        }
    }
}
