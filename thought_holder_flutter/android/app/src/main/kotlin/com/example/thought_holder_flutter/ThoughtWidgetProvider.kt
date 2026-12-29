package com.example.thought_holder_flutter

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

/**
 * Three doors: capture a thought, see the next step, play a quick game.
 * The headline never carries your words unless you allowed that for the lock screen.
 */
class ThoughtWidgetProvider : HomeWidgetProvider() {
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
                setOnClickPendingIntent(R.id.widget_capture_btn, open("thoughtholder://capture"))
                setOnClickPendingIntent(R.id.widget_game_btn, open("thoughtholder://games"))

                // A new line every 3 hours; calmer ones late at night.
                val hour = java.util.Calendar.getInstance().get(java.util.Calendar.HOUR_OF_DAY)
                val key = if (hour >= 22 || hour < 5) "cheer_night" else "cheer_day"
                val lines = (widgetData.getString(key, "") ?: "").split("\n").filter { it.isNotBlank() }
                if (lines.isNotEmpty()) {
                    val slot = System.currentTimeMillis() / (3 * 60 * 60 * 1000L)
                    setTextViewText(R.id.widget_app_name, lines[(slot % lines.size).toInt()])
                }

                // The main button changes too, out of step with the line above.
                val buttons = (widgetData.getString("buttons", "") ?: "").split("\n").filter { it.isNotBlank() }
                if (buttons.isNotEmpty()) {
                    val slot = System.currentTimeMillis() / (3 * 60 * 60 * 1000L)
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
    }
}
