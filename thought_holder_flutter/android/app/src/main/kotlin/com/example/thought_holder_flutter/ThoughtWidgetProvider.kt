package com.example.thought_holder_flutter

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.os.SystemClock
import android.net.Uri
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

/**
 * Shows the next step, with a changing line and button, and a quick game.
 * The headline never carries your words unless you allowed that for the lock screen.
 */
class ThoughtWidgetProvider : HomeWidgetProvider() {
    private companion object {
        const val CHANGE_EVERY_MS = 5 * 60 * 1000L
    }

    private fun refreshIntent(context: Context, ids: IntArray): PendingIntent =
        PendingIntent.getBroadcast(
            context,
            0,
            Intent(context, ThoughtWidgetProvider::class.java)
                .setAction(AppWidgetManager.ACTION_APPWIDGET_UPDATE)
                .putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, ids),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

    /**
     * Android refreshes widgets every 30 minutes at most, so ask again sooner.
     * The alarm never wakes a sleeping phone, which keeps battery use tiny.
     */
    private fun scheduleNextChange(context: Context) {
        val manager = AppWidgetManager.getInstance(context)
        val ids = manager.getAppWidgetIds(ComponentName(context, ThoughtWidgetProvider::class.java))
        if (ids.isEmpty()) return
        val alarms = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        alarms.set(AlarmManager.ELAPSED_REALTIME, SystemClock.elapsedRealtime() + CHANGE_EVERY_MS, refreshIntent(context, ids))
    }

    override fun onDisabled(context: Context) {
        val alarms = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        alarms.cancel(refreshIntent(context, IntArray(0)))
        super.onDisabled(context)
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        appWidgetIds.forEach { id ->
            val views = RemoteViews(context.packageName, R.layout.thought_widget).apply {
                fun open(route: String) =
                    HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java, Uri.parse(route))

                setOnClickPendingIntent(R.id.widget_root, open("thoughtholder://starthere"))
                setOnClickPendingIntent(R.id.widget_headline, open("thoughtholder://starthere"))
                setOnClickPendingIntent(R.id.widget_action_btn, open("thoughtholder://next"))
                setOnClickPendingIntent(R.id.widget_game_btn, open("thoughtholder://games"))

                // A new line every 5 minutes; calmer ones late at night.
                val hour = java.util.Calendar.getInstance().get(java.util.Calendar.HOUR_OF_DAY)
                val key = if (hour >= 22 || hour < 5) "cheer_night" else "cheer_day"
                val lines = (widgetData.getString(key, "") ?: "").split("\n").filter { it.isNotBlank() }
                val slot = System.currentTimeMillis() / CHANGE_EVERY_MS
                if (lines.isNotEmpty()) {
                    setTextViewText(R.id.widget_app_name, lines[(slot % lines.size).toInt()])
                }

                // The main button changes too, out of step with the line above.
                val buttons = (widgetData.getString("buttons", "") ?: "").split("\n").filter { it.isNotBlank() }
                if (buttons.isNotEmpty()) {
                    setTextViewText(R.id.widget_action_text, buttons[(slot % buttons.size).toInt()])
                }

                setTextViewText(
                    R.id.widget_headline,
                    widgetData.getString("headline", null) ?: "Open to see your next step."
                )
                val game = widgetData.getString("game_line", "") ?: ""
                if (game.isEmpty()) {
                    setViewVisibility(R.id.widget_game_btn, View.GONE)
                } else {
                    setViewVisibility(R.id.widget_game_btn, View.VISIBLE)
                    setTextViewText(R.id.widget_game_text, game)
                }
            }
            appWidgetManager.updateAppWidget(id, views)
        }
        scheduleNextChange(context)
    }
}
