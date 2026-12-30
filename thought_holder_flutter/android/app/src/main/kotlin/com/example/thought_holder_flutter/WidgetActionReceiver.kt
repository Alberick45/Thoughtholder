package com.example.thought_holder_flutter

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import es.antonborri.home_widget.HomeWidgetPlugin
import org.json.JSONArray

/**
 * The widget's Done, Another one and Undo buttons. It never touches the
 * database: a tick is only noted here, and the app saves it when next opened.
 * Not exported, so no other app can tick things off.
 */
class WidgetActionReceiver : BroadcastReceiver() {
    companion object {
        const val DONE = "com.example.thought_holder_flutter.WIDGET_DONE"
        const val ANOTHER = "com.example.thought_holder_flutter.WIDGET_ANOTHER"
        const val UNDO = "com.example.thought_holder_flutter.WIDGET_UNDO"
        const val EXTRA_ID = "id"

        fun ticked(raw: String?): List<String> = try {
            val array = JSONArray(raw ?: "[]")
            (0 until array.length()).map { array.getString(it) }
        } catch (_: org.json.JSONException) {
            emptyList()
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        val data = HomeWidgetPlugin.getData(context)
        val ticked = ticked(data.getString("pending_done", null)).toMutableList()
        val edit = data.edit()
        when (intent.action) {
            DONE -> {
                val id = intent.getStringExtra(EXTRA_ID) ?: return
                if (id !in ticked) ticked.add(id)
            }
            UNDO -> ticked.removeLastOrNull()
            ANOTHER -> edit.putInt("task_index", data.getInt("task_index", 0) + 1)
            else -> return
        }
        edit.putString("pending_done", JSONArray(ticked).toString()).apply()
        ThoughtWidgetProvider.redraw(context)
    }
}
