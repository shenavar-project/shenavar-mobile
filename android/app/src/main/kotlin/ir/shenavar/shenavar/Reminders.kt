package ir.shenavar.shenavar

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.net.Uri
import android.os.Build
import org.json.JSONArray
import org.json.JSONObject

/**
 * The leave-time reminders the app schedules from Today's figures (`Store.scheduleReminders` in
 * Dart): at the leave time, and the heads-up before it. The phone has no background sync, so these
 * are the only notifications; they only tell, nothing is noted or sent from them. Each schedule
 * replaces the last. Kept in preferences so a restart of the phone brings back the ones still ahead.
 *
 * Each sound has its own channel (Android fixes a channel's sound when it is made): «صدای اعلان»
 * in the app's settings picks which one the reminders go to; `silent` is a channel without sound.
 */
object Reminders {
    private const val PREFS = "shenavar_reminders"
    private const val LEGACY_CHANNEL = "leave"

    /** The built-in sounds (`res/raw`, the desktop's `sound` crate) and their names. */
    val SOUNDS = linkedMapOf(
        "punch" to "کارت‌زنی",
        "coin" to "سکه",
        "alert" to "هشدار!",
        "secret" to "کشف راز",
        "powerup" to "پاورآپ",
        "lotus" to "نیلوفر",
    )

    fun rawId(context: Context, sound: String): Int =
        if (sound in SOUNDS) context.resources.getIdentifier(sound, "raw", context.packageName) else 0

    private fun channelFor(context: Context, sound: String): String {
        val key = if (sound == "silent" || sound in SOUNDS) sound else "punch"
        val id = "leave_$key"
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return id
        val nm = context.getSystemService(NotificationManager::class.java)
        if (nm.getNotificationChannel(id) != null) return id
        nm.deleteNotificationChannel(LEGACY_CHANNEL)
        val name = context.getString(R.string.channel_leave) + " · " + (SOUNDS[key] ?: "بی‌صدا")
        val ch = NotificationChannel(id, name, NotificationManager.IMPORTANCE_DEFAULT).apply {
            description = context.getString(R.string.channel_leave_desc)
            if (key == "silent") {
                setSound(null, null)
            } else {
                setSound(
                    Uri.parse("android.resource://${context.packageName}/${rawId(context, key)}"),
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_NOTIFICATION)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                        .build()
                )
            }
        }
        nm.createNotificationChannel(ch)
        return id
    }
    private val IDS = listOf(1, 2)

    fun schedule(context: Context, items: List<Map<String, Any?>>) {
        val arr = JSONArray()
        for (it in items) {
            arr.put(
                JSONObject()
                    .put("id", (it["id"] as Number).toInt())
                    .put("at", (it["at"] as Number).toLong())
                    .put("title", it["title"]?.toString() ?: "")
                    .put("body", it["body"]?.toString() ?: "")
                    .put("sound", it["sound"]?.toString() ?: "punch")
            )
        }
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().putString("items", arr.toString()).apply()
        arm(context, arr)
    }

    /** After the phone restarts: the saved ones still ahead. */
    fun restore(context: Context) {
        val saved = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString("items", null) ?: return
        arm(context, JSONArray(saved))
    }

    private fun arm(context: Context, arr: JSONArray) {
        val alarms = context.getSystemService(AlarmManager::class.java)
        for (id in IDS) alarms.cancel(pending(context, id, null))
        val now = System.currentTimeMillis()
        for (i in 0 until arr.length()) {
            val o = arr.getJSONObject(i)
            val at = o.getLong("at")
            if (at <= now) continue
            val pi = pending(context, o.getInt("id"), o)
            // Exact when the phone allows it (Android 12+ asks the user); otherwise the system may
            // deliver it a few minutes late, which still beats not at all.
            val exact = Build.VERSION.SDK_INT < Build.VERSION_CODES.S || alarms.canScheduleExactAlarms()
            if (exact) alarms.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi)
            else alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi)
        }
    }

    private fun pending(context: Context, id: Int, o: JSONObject?): PendingIntent {
        val i = Intent(context, ReminderReceiver::class.java).setAction("ir.shenavar.REMIND_$id")
        if (o != null) {
            i.putExtra("id", id).putExtra("title", o.getString("title")).putExtra("body", o.getString("body"))
                .putExtra("sound", o.optString("sound", "punch"))
        }
        return PendingIntent.getBroadcast(
            context, id, i, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
    }

    fun show(context: Context, id: Int, title: String, body: String, sound: String = "punch") {
        val nm = context.getSystemService(NotificationManager::class.java)
        val channel = channelFor(context, sound)
        val open = PendingIntent.getActivity(
            context, 40 + id,
            ShenavarWidgets.launchIntent(context, "today"),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
        val b = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) Notification.Builder(context, channel)
        else @Suppress("DEPRECATION") Notification.Builder(context)
        val n = b.setSmallIcon(R.drawable.ic_stat_shenavar)
            .setColor(context.getColor(R.color.widget_accent))
            .setContentTitle(title)
            .setContentText(body)
            .setContentIntent(open)
            .setAutoCancel(true)
            .build()
        // Without the permission (Android 13+) the system drops it; nothing else to do here.
        try {
            nm.notify(id, n)
        } catch (_: SecurityException) {
        }
    }
}

class ReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == "ir.shenavar.WIDGETS") {
            ShenavarWidgets.updateAll(context)
            return
        }
        val id = intent.getIntExtra("id", 0)
        if (id == 0) return
        Reminders.show(
            context, id, intent.getStringExtra("title") ?: "", intent.getStringExtra("body") ?: "",
            intent.getStringExtra("sound") ?: "punch"
        )
        ShenavarWidgets.updateAll(context)
    }
}

class BootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == Intent.ACTION_BOOT_COMPLETED) {
            Reminders.restore(context)
            ShenavarWidgets.updateAll(context)
        }
    }
}
