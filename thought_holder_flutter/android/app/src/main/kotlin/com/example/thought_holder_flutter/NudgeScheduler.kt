package com.example.thought_holder_flutter

import android.app.AlarmManager
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.net.Uri
import androidx.core.app.NotificationCompat
import org.json.JSONArray
import org.json.JSONObject

/**
 * Reminders are planned by the app (it knows what to say) and delivered by the
 * phone's alarm clock, so they still arrive when the app is closed.
 */
object NudgeScheduler {
    private const val PREFS = "th_nudges"
    const val ACTION_FIRE = "com.thoughtholder.NUDGE_FIRE"
    const val ACTION_SHOW = "com.thoughtholder.NUDGE_SHOW"
    private const val TWO_HOURS = 2 * 60 * 60 * 1000L

    private fun prefs(c: Context) = c.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun markActive(c: Context) {
        prefs(c).edit().putLong("last_active", System.currentTimeMillis()).apply()
    }

    fun recentlyActive(c: Context): Boolean =
        System.currentTimeMillis() - prefs(c).getLong("last_active", 0L) < TWO_HOURS

    /** Stores the new plan and sets one alarm per message. */
    fun save(c: Context, itemsJson: String, showWords: Boolean, lastActive: Long) {
        val p = prefs(c)
        val old = p.getInt("count", 0)
        val items = JSONArray(itemsJson)
        val edit = p.edit()
            .putString("plan", itemsJson)
            .putBoolean("show_words", showWords)
            .putInt("count", items.length())
        if (lastActive > p.getLong("last_active", 0L)) edit.putLong("last_active", lastActive)
        edit.apply()
        scheduleAll(c, old)
    }

    fun scheduleAll(c: Context, previousCount: Int = prefs(c).getInt("count", 0)) {
        val am = c.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        for (i in 0 until previousCount) am.cancel(pending(c, i))
        val items = JSONArray(prefs(c).getString("plan", "[]") ?: "[]")
        val now = System.currentTimeMillis()
        for (i in 0 until items.length()) {
            val at = items.getJSONObject(i).optLong("at", 0L)
            if (at <= now) continue
            try {
                am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pending(c, i))
            } catch (_: Exception) {
            }
        }
    }

    private fun pending(c: Context, index: Int): PendingIntent {
        val i = Intent(c, NudgeReceiver::class.java).apply {
            action = ACTION_FIRE
            putExtra("index", index)
        }
        return PendingIntent.getBroadcast(
            c, 5000 + index, i, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }

    fun item(c: Context, index: Int): JSONObject? {
        val items = JSONArray(prefs(c).getString("plan", "[]") ?: "[]")
        return if (index in 0 until items.length()) items.getJSONObject(index) else null
    }

    fun showWords(c: Context) = prefs(c).getBoolean("show_words", false)

    /** One more alarm for a message the user asked to see again later. */
    fun later(c: Context, source: Intent, afterMillis: Long) {
        val i = Intent(c, NudgeReceiver::class.java).apply {
            putExtras(source)
            action = ACTION_SHOW
        }
        val pi = PendingIntent.getBroadcast(
            c, 6000, i, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val alarm = c.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        try {
            alarm.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, System.currentTimeMillis() + afterMillis, pi)
        } catch (_: Exception) {
        }
    }
}

/** The one notification shape every nudge uses. */
object NudgeNotifier {
    const val NUDGE_ID = 2002
    const val ACTION_SNOOZE = "com.thoughtholder.NUDGE_SNOOZE"
    const val ACTION_DISMISS = "com.thoughtholder.NUDGE_DISMISS"

    fun show(
        context: Context, kind: String, title: String, body: String,
        route: String, publicText: String, showWords: Boolean
    ) {
        NotificationHelper.initChannels(context)
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

        val open = Intent(context, MainActivity::class.java).apply {
            action = Intent.ACTION_VIEW
            data = Uri.parse(route)
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
        }
        val openPending = PendingIntent.getActivity(
            context, 40, open, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        // The buttons talk to a receiver, so they work without opening the app.
        fun button(name: String, code: Int): PendingIntent {
            val i = Intent(context, NudgeReceiver::class.java).apply {
                action = name
                putExtra("kind", kind)
                putExtra("title", title)
                putExtra("body", body)
                putExtra("route", route)
                putExtra("publicText", publicText)
                putExtra("showWords", showWords)
            }
            return PendingIntent.getBroadcast(
                context, code, i, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
        }

        val builder = NotificationCompat.Builder(context, NotificationHelper.NUDGES_CHANNEL_ID)
            .setContentTitle(title)
            .setContentText(body.lines().firstOrNull() ?: body)
            .setStyle(NotificationCompat.BigTextStyle().bigText(body))
            .setSmallIcon(android.R.drawable.ic_dialog_info)
            .setAutoCancel(true)
            .setContentIntent(openPending)
            .setCategory(NotificationCompat.CATEGORY_REMINDER)
            .addAction(0, "In 1 hour", button(ACTION_SNOOZE, 41))
            .addAction(0, "Not now", button(ACTION_DISMISS, 42))
            .setPriority(NotificationCompat.PRIORITY_DEFAULT)

        if (!showWords) {
            val publicVersion = NotificationCompat.Builder(context, NotificationHelper.NUDGES_CHANNEL_ID)
                .setContentTitle("ThoughtHolder")
                .setContentText(publicText)
                .setSmallIcon(android.R.drawable.ic_dialog_info)
                .setContentIntent(openPending)
                .build()
            builder.setVisibility(NotificationCompat.VISIBILITY_PRIVATE)
            builder.setPublicVersion(publicVersion)
        } else {
            builder.setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
        }
        manager.notify(NUDGE_ID, builder.build())
    }
}

class NudgeReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            NudgeScheduler.ACTION_FIRE -> {
                val item = NudgeScheduler.item(context, intent.getIntExtra("index", -1)) ?: return
                val at = item.optLong("at", 0L)
                // Skip stale alarms (phone was off) and times you were already in the app.
                if (System.currentTimeMillis() - at > 3 * 60 * 60 * 1000L) return
                if (NudgeScheduler.recentlyActive(context)) return
                NudgeNotifier.show(
                    context,
                    item.optString("kind"), item.optString("title"), item.optString("body"),
                    item.optString("route"), item.optString("publicText"),
                    NudgeScheduler.showWords(context)
                )
            }
            NudgeScheduler.ACTION_SHOW -> NudgeNotifier.show(
                context,
                intent.getStringExtra("kind") ?: "",
                intent.getStringExtra("title") ?: "ThoughtHolder",
                intent.getStringExtra("body") ?: "",
                intent.getStringExtra("route") ?: "thoughtholder://starthere",
                intent.getStringExtra("publicText") ?: "Your next step is ready",
                intent.getBooleanExtra("showWords", false)
            )
            NudgeNotifier.ACTION_SNOOZE -> {
                (context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager)
                    .cancel(NudgeNotifier.NUDGE_ID)
                NudgeScheduler.later(context, intent, 60 * 60 * 1000L)
            }
            NudgeNotifier.ACTION_DISMISS ->
                (context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager)
                    .cancel(NudgeNotifier.NUDGE_ID)
            Intent.ACTION_BOOT_COMPLETED -> NudgeScheduler.scheduleAll(context)
        }
    }
}
