package com.example.thought_holder_flutter

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.net.Uri
import android.os.Bundle
import android.os.SystemClock
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetPlugin
import es.antonborri.home_widget.HomeWidgetProvider
import org.json.JSONArray
import org.json.JSONObject

/**
 * Today on the home screen: a changing line, one task with Done and Another
 * one, and a way into the app. Your words only appear if you allowed that.
 */
class ThoughtWidgetProvider : HomeWidgetProvider() {
    companion object {
        private const val CHANGE_EVERY_MS = 5 * 60 * 1000L

        private fun refreshIntent(context: Context, ids: IntArray): PendingIntent =
            PendingIntent.getBroadcast(
                context,
                0,
                Intent(context, ThoughtWidgetProvider::class.java)
                    .setAction(AppWidgetManager.ACTION_APPWIDGET_UPDATE)
                    .putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, ids),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )

        private fun widgetIds(context: Context): IntArray =
            AppWidgetManager.getInstance(context)
                .getAppWidgetIds(ComponentName(context, ThoughtWidgetProvider::class.java))

        fun redraw(context: Context) {
            val ids = widgetIds(context)
            if (ids.isNotEmpty()) refreshIntent(context, ids).send()
        }
    }

    /**
     * Android refreshes widgets every 30 minutes at most, so ask again sooner.
     * The alarm never wakes a sleeping phone, which keeps battery use tiny.
     */
    private fun scheduleNextChange(context: Context) {
        val ids = widgetIds(context)
        if (ids.isEmpty()) return
        val alarms = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        alarms.set(AlarmManager.ELAPSED_REALTIME, SystemClock.elapsedRealtime() + CHANGE_EVERY_MS, refreshIntent(context, ids))
    }

    override fun onDisabled(context: Context) {
        val alarms = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        alarms.cancel(refreshIntent(context, IntArray(0)))
        super.onDisabled(context)
    }

    override fun onAppWidgetOptionsChanged(context: Context, manager: AppWidgetManager, id: Int, options: Bundle) {
        super.onAppWidgetOptionsChanged(context, manager, id, options)
        onUpdate(context, manager, intArrayOf(id), HomeWidgetPlugin.getData(context))
    }

    private fun openTasks(data: SharedPreferences): List<JSONObject> {
        val ticked = WidgetActionReceiver.ticked(data.getString("pending_done", null)).toSet()
        return try {
            val array = JSONArray(data.getString("tasks", null) ?: "[]")
            (0 until array.length()).map { array.getJSONObject(it) }.filter { it.optString("id") !in ticked }
        } catch (_: org.json.JSONException) {
            emptyList()
        }
    }

    private fun action(context: Context, name: String, taskId: String? = null): PendingIntent =
        PendingIntent.getBroadcast(
            context,
            0,
            Intent(context, WidgetActionReceiver::class.java).setAction(name)
                .putExtra(WidgetActionReceiver.EXTRA_ID, taskId),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

    private fun RemoteViews.show(view: Int, visible: Boolean) =
        setViewVisibility(view, if (visible) View.VISIBLE else View.GONE)

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        val tasks = openTasks(widgetData)
        val ticked = WidgetActionReceiver.ticked(widgetData.getString("pending_done", null))
        val index = if (tasks.isEmpty()) 0 else widgetData.getInt("task_index", 0).mod(tasks.size)
        val task = tasks.getOrNull(index)
        appWidgetIds.forEach { id ->
            // A short widget keeps the task and Done, and drops the second row.
            val height = appWidgetManager.getAppWidgetOptions(id).getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 0)
            val tall = height == 0 || height >= 150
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

                val headline = widgetData.getString("headline", null) ?: "Open to see your next step."
                val hint = widgetData.getString("hint", "") ?: ""
                val goal = task?.optString("goal") ?: ""
                setTextViewText(R.id.widget_headline, task?.optString("text") ?: headline)
                val detail = if (task == null) {
                    if (ticked.isNotEmpty()) "Nice. Open the app to save it." else hint
                } else {
                    listOf(goal, if (tasks.size > 1) "${index + 1} of ${tasks.size}" else "")
                        .filter { it.isNotEmpty() }.joinToString("  ·  ")
                }
                setTextViewText(R.id.widget_goal, detail)
                show(R.id.widget_goal, detail.isNotEmpty())

                show(R.id.widget_done_btn, task != null)
                show(R.id.widget_next_btn, tasks.size > 1)
                show(R.id.widget_undo_btn, ticked.isNotEmpty())
                show(R.id.widget_task_row, task != null || ticked.isNotEmpty())
                if (task != null) {
                    setOnClickPendingIntent(R.id.widget_done_btn, action(context, WidgetActionReceiver.DONE, task.optString("id")))
                }
                setOnClickPendingIntent(R.id.widget_next_btn, action(context, WidgetActionReceiver.ANOTHER))
                setOnClickPendingIntent(R.id.widget_undo_btn, action(context, WidgetActionReceiver.UNDO))

                val game = widgetData.getString("game_line", "") ?: ""
                show(R.id.widget_game_btn, game.isNotEmpty())
                if (game.isNotEmpty()) setTextViewText(R.id.widget_game_text, game)
                show(R.id.widget_open_row, tall || task == null)
            }
            appWidgetManager.updateAppWidget(id, views)
        }
        scheduleNextChange(context)
    }
}
