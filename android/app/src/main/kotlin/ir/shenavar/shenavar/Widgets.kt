package ir.shenavar.shenavar

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.DashPathEffect
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import android.os.SystemClock
import android.view.View
import android.widget.RemoteViews
import java.util.Calendar

/**
 * The home-screen widgets (artboard 11): small «امروز», medium «امروز» and small «تراز».
 *
 * They draw only what the app last wrote (`Store._publishWidget` in Dart: the core's figures,
 * already formatted with Persian digits); they never call the core and never send anything. A tap
 * opens the app on the matching tab; «یادداشت خروج» opens it and the app notes the departure
 * locally, as the desktop's tray does.
 */
object ShenavarWidgets {
    const val EXTRA_ACTION = "shenavar_action"
    private const val EXTRA_TOKEN = "shenavar_token"
    private const val PREFS = "shenavar_widget"

    /**
     * MainActivity is exported (it is the launcher's), so any app could start it with an action.
     * The widgets' and notifications' intents carry this install's random token, which no other app
     * can read, and an action is taken only with it.
     */
    private fun token(context: Context): String {
        val p = context.getSharedPreferences("shenavar_launch", Context.MODE_PRIVATE)
        p.getString("token", null)?.let { return it }
        val t = ByteArray(16).also { java.security.SecureRandom().nextBytes(it) }.joinToString("") { "%02x".format(it) }
        p.edit().putString("token", t).apply()
        return t
    }

    /** An intent that opens the app and asks it for `action` (`today`, `balance`, `note_out`). */
    fun launchIntent(context: Context, action: String): Intent =
        Intent(context, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            .putExtra(EXTRA_ACTION, action)
            .putExtra(EXTRA_TOKEN, token(context))

    /** The action an intent asks for, if it came from this app's widgets or notifications. */
    fun actionOf(context: Context, intent: Intent?): String? {
        val action = intent?.getStringExtra(EXTRA_ACTION) ?: return null
        return if (intent.getStringExtra(EXTRA_TOKEN) == token(context)) action else null
    }

    /** Keeps the app's latest lines and redraws every widget. */
    fun save(context: Context, values: Map<String, Any?>) {
        val e = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().clear()
        for ((k, v) in values) {
            when (v) {
                null -> {}
                is Boolean -> e.putBoolean(k, v)
                is Int -> e.putLong(k, v.toLong())
                is Long -> e.putLong(k, v)
                else -> e.putString(k, v.toString())
            }
        }
        e.apply()
        updateAll(context)
        refreshAtLeaveTime(context, (values["leave_epoch"] as? Number)?.toLong() ?: 0)
    }

    /**
     * The medium widget's countdown ends at the leave time; it is redrawn then (within a minute,
     * without waking the phone: a widget on a dark screen can wait), whether or not reminders are on.
     */
    private fun refreshAtLeaveTime(context: Context, at: Long) {
        val alarms = context.getSystemService(android.app.AlarmManager::class.java)
        val pi = PendingIntent.getBroadcast(
            context, 99,
            Intent(context, ReminderReceiver::class.java).setAction("ir.shenavar.WIDGETS"),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
        alarms.cancel(pi)
        if (at > System.currentTimeMillis()) alarms.setWindow(android.app.AlarmManager.RTC, at + 1000, 60_000, pi)
    }

    fun updateAll(context: Context) {
        val m = AppWidgetManager.getInstance(context)
        for (cls in listOf(TodaySmallWidget::class.java, TodayMediumWidget::class.java, BalanceWidget::class.java)) {
            val ids = m.getAppWidgetIds(ComponentName(context, cls))
            if (ids.isNotEmpty()) update(context, m, ids, cls)
        }
    }

    fun update(context: Context, m: AppWidgetManager, ids: IntArray, cls: Class<*>) {
        val l = Lines(context)
        val views = when (cls) {
            TodaySmallWidget::class.java -> todaySmall(context, l)
            TodayMediumWidget::class.java -> todayMedium(context, l)
            else -> balance(context, l)
        }
        for (id in ids) m.updateAppWidget(id, views)
    }

    /** What the app wrote, and whether it is still today's. */
    private class Lines(context: Context) {
        private val p = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val signedIn = p.getBoolean("signed_in", false)
        val updated = p.getLong("updated", 0)
        fun s(k: String) = p.getString(k, "") ?: ""
        fun n(k: String) = p.getLong(k, 0)
        fun b(k: String) = p.getBoolean(k, false)

        /** Written today (the phone's day): a widget from yesterday would show a finished day as today. */
        val fresh: Boolean
            get() {
                if (updated == 0L) return false
                val then = Calendar.getInstance().apply { timeInMillis = updated }
                val now = Calendar.getInstance()
                return then.get(Calendar.YEAR) == now.get(Calendar.YEAR) &&
                    then.get(Calendar.DAY_OF_YEAR) == now.get(Calendar.DAY_OF_YEAR)
            }
    }

    private fun open(context: Context, action: String, code: Int): PendingIntent =
        PendingIntent.getActivity(
            context, code, launchIntent(context, action),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )

    private fun todaySmall(context: Context, l: Lines): RemoteViews {
        val v = RemoteViews(context.packageName, R.layout.widget_today_small)
        v.setOnClickPendingIntent(R.id.root, open(context, "today", 10))
        if (!l.signedIn || !l.fresh) {
            v.setImageViewBitmap(R.id.ring, ring(context, 96, 0, false))
            v.setTextViewText(R.id.worked, "—")
            v.setTextViewText(R.id.of, "")
            v.setTextViewText(R.id.leave, context.getString(if (l.signedIn) R.string.widget_stale else R.string.widget_signed_out))
            return v
        }
        val pct = l.n("progress").toInt()
        v.setImageViewBitmap(R.id.ring, ring(context, 96, pct, l.b("overtime")))
        v.setContentDescription(R.id.ring, l.s("progress_label"))
        v.setTextViewText(R.id.worked, l.s("worked"))
        v.setTextViewText(R.id.of, l.s("of"))
        v.setTextViewText(R.id.leave, l.s("leave_line"))
        return v
    }

    private fun todayMedium(context: Context, l: Lines): RemoteViews {
        val v = RemoteViews(context.packageName, R.layout.widget_today_medium)
        v.setOnClickPendingIntent(R.id.root, open(context, "today", 20))
        v.setOnClickPendingIntent(R.id.note_out, open(context, "note_out", 21))
        if (!l.signedIn || !l.fresh) {
            v.setImageViewBitmap(R.id.ring, ring(context, 64, 0, false))
            v.setTextViewText(R.id.worked, "—")
            v.setTextViewText(
                R.id.headline,
                context.getString(if (l.signedIn) R.string.widget_stale else R.string.widget_signed_out)
            )
            v.setTextViewText(R.id.entry, "")
            v.setViewVisibility(R.id.left, View.GONE)
            v.setTextViewText(R.id.balance, "")
            v.setViewVisibility(R.id.note_out, View.GONE)
            v.setViewVisibility(R.id.week, View.GONE)
            return v
        }
        v.setImageViewBitmap(R.id.ring, ring(context, 64, l.n("progress").toInt(), l.b("overtime")))
        v.setContentDescription(R.id.ring, l.s("progress_label"))
        v.setTextViewText(R.id.worked, l.s("worked"))
        v.setTextViewText(R.id.headline, l.s("headline"))
        // Only where the app can note it (the tray's rule): no system punch yet, an arrival noted.
        v.setViewVisibility(R.id.note_out, if (l.b("can_note_out")) View.VISIBLE else View.GONE)
        // The time left counts down by itself (a system chronometer), so the widget needs no
        // refreshes for it; past the leave time it goes, and the entry line stands alone. The
        // chronometer writes digits in the phone's language and can't be told otherwise, so it shows
        // only where those are Persian; elsewhere Latin digits would sit in a Persian line.
        val leaveAt = l.n("leave_epoch")
        val left = leaveAt - System.currentTimeMillis()
        val persianDigits = String.format(java.util.Locale.getDefault(), "%d", 0) == "۰"
        if (leaveAt > 0 && left > 0 && persianDigits) {
            v.setTextViewText(R.id.entry, l.s("entry_line") + " · ")
            v.setChronometer(R.id.left, SystemClock.elapsedRealtime() + left, context.getString(R.string.widget_left), true)
            v.setChronometerCountDown(R.id.left, true)
            v.setViewVisibility(R.id.left, View.VISIBLE)
        } else {
            v.setTextViewText(R.id.entry, l.s("entry_line"))
            v.setViewVisibility(R.id.left, View.GONE)
        }
        v.setTextViewText(R.id.balance, l.s("balance_line"))
        showWeek(context, v, l)
        return v
    }

    private fun balance(context: Context, l: Lines): RemoteViews {
        val v = RemoteViews(context.packageName, R.layout.widget_balance)
        v.setOnClickPendingIntent(R.id.root, open(context, "balance", 30))
        if (!l.signedIn) {
            v.setTextViewText(R.id.period, context.getString(R.string.widget_balance))
            v.setTextViewText(R.id.balance, "—")
            // Launchers reapply a widget's changes on the views they already have, so what one
            // state sets, the others set back.
            v.setTextColor(R.id.balance, context.getColor(R.color.widget_label))
            v.setTextViewText(R.id.catch_up, context.getString(R.string.widget_signed_out))
            v.setTextViewText(R.id.problems, "")
            v.setViewVisibility(R.id.week, View.GONE)
            return v
        }
        // A period's balance stays true after the day it was read; it says how old it is instead.
        v.setTextViewText(R.id.period, l.s("period_label"))
        v.setTextViewText(R.id.balance, l.s("balance"))
        val color = when (l.s("balance_tone")) {
            "deficit" -> R.color.widget_orange
            "overtime" -> R.color.widget_green
            else -> R.color.widget_label
        }
        v.setTextColor(R.id.balance, context.getColor(color))
        v.setTextViewText(R.id.catch_up, if (l.fresh) l.s("catch_up") else context.getString(R.string.widget_stale))
        v.setTextViewText(R.id.problems, l.s("problems_text"))
        showWeek(context, v, l, small = true)
        return v
    }

    /** The week's icons, or nothing when the app wrote none (or wrote them another day). */
    private fun showWeek(context: Context, v: RemoteViews, l: Lines, small: Boolean = false) {
        val codes = l.s("week").split(',').filter { it.isNotEmpty() }
        if (codes.size != 7 || !l.fresh) {
            v.setViewVisibility(R.id.week, View.GONE)
            return
        }
        v.setViewVisibility(R.id.week, View.VISIBLE)
        v.setImageViewBitmap(R.id.week, week(context, codes, l.n("week_today").toInt(), if (small) 12f else 16f))
        v.setContentDescription(R.id.week, l.s("week_label"))
    }

    /**
     * This week as seven icons, Saturday on the right (the widget reads right to left): a filled
     * circle in the day's status color with a glyph (complete ✓, deficit ↓, core-hour deficit !,
     * leave a crescent, holiday a star, telework a house), a dashed ring for a day with a missing
     * punch, a dot for a day to come, a faint one for the weekend; today ringed in the accent.
     */
    private fun week(context: Context, codes: List<String>, today: Int, dp: Float): Bitmap {
        val d = context.resources.displayMetrics.density
        val size = dp * d
        val gap = dp * 0.42f * d
        // Room for today's ring around its icon.
        val pad = 3f * d
        val w = (7 * size + 6 * gap + 2 * pad).toInt()
        val h = (size + 2 * pad).toInt()
        val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        val c = Canvas(bmp)
        val fill = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.FILL }
        val line = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeCap = Paint.Cap.ROUND
            strokeJoin = Paint.Join.ROUND
        }
        val r = size / 2
        for (i in 0 until 7) {
            // Saturday (0) at the right edge.
            val cx = w - pad - r - i * (size + gap)
            val cy = h / 2f
            val code = codes[i]
            val color = context.getColor(
                when (code) {
                    "ok" -> R.color.widget_st_ok
                    "deficit" -> R.color.widget_st_deficit
                    "core" -> R.color.widget_st_core
                    "leave" -> R.color.widget_st_leave
                    "holiday" -> R.color.widget_st_holiday
                    "remote" -> R.color.widget_st_remote
                    "today" -> R.color.widget_accent
                    else -> R.color.widget_st_gray
                }
            )
            // Dark ink on yellow, white on the rest.
            val ink = if (code == "leave") 0xCC000000.toInt() else 0xFFFFFFFF.toInt()
            line.strokeWidth = r * 0.22f
            line.pathEffect = null
            when (code) {
                "missing" -> {
                    line.color = color
                    line.strokeWidth = 1.6f * d
                    line.pathEffect = DashPathEffect(floatArrayOf(2.2f * d, 1.8f * d), 0f)
                    c.drawCircle(cx, cy, r - d, line)
                }
                "future" -> {
                    fill.color = color
                    fill.alpha = 150
                    c.drawCircle(cx, cy, r * 0.3f, fill)
                }
                "off" -> {
                    fill.color = context.getColor(R.color.widget_track)
                    c.drawCircle(cx, cy, r * 0.3f, fill)
                }
                "today" -> {
                    line.color = color
                    line.strokeWidth = 2f * d
                    c.drawCircle(cx, cy, r - d, line)
                    fill.color = color
                    fill.alpha = 255
                    c.drawCircle(cx, cy, r * 0.32f, fill)
                }
                else -> {
                    fill.color = color
                    fill.alpha = 255
                    c.drawCircle(cx, cy, r, fill)
                    line.color = ink
                    fill.color = ink
                    glyph(c, code, cx, cy, r, line, fill, color)
                }
            }
            if (i == today && code != "today") {
                line.pathEffect = null
                line.color = context.getColor(R.color.widget_accent)
                line.strokeWidth = 1.6f * d
                c.drawCircle(cx, cy, r + 1.8f * d, line)
            }
        }
        return bmp
    }

    /** A status's glyph inside its circle (radius [r] at [cx], [cy]). */
    private fun glyph(c: Canvas, code: String, cx: Float, cy: Float, r: Float, line: Paint, fill: Paint, bg: Int) {
        when (code) {
            "ok" -> c.drawPath(Path().apply {
                moveTo(cx - 0.42f * r, cy + 0.02f * r)
                lineTo(cx - 0.12f * r, cy + 0.32f * r)
                lineTo(cx + 0.45f * r, cy - 0.3f * r)
            }, line)
            "deficit" -> {
                c.drawLine(cx, cy - 0.45f * r, cx, cy + 0.38f * r, line)
                c.drawPath(Path().apply {
                    moveTo(cx - 0.32f * r, cy + 0.08f * r)
                    lineTo(cx, cy + 0.42f * r)
                    lineTo(cx + 0.32f * r, cy + 0.08f * r)
                }, line)
            }
            "core" -> {
                c.drawLine(cx, cy - 0.48f * r, cx, cy + 0.1f * r, line)
                c.drawCircle(cx, cy + 0.42f * r, 0.12f * r, fill)
            }
            "leave" -> {
                // A crescent: the ink disc with the background's disc over it, a little aside.
                c.drawCircle(cx, cy, 0.48f * r, fill)
                val cover = Paint(fill).apply { color = bg }
                c.drawCircle(cx + 0.24f * r, cy - 0.16f * r, 0.42f * r, cover)
            }
            "holiday" -> c.drawPath(Path().apply {
                for (k in 0 until 10) {
                    val a = Math.PI / 2 + k * Math.PI / 5
                    val rad = if (k % 2 == 0) 0.56f * r else 0.24f * r
                    val x = cx + (rad * Math.cos(a)).toFloat()
                    val y = cy - (rad * Math.sin(a)).toFloat()
                    if (k == 0) moveTo(x, y) else lineTo(x, y)
                }
                close()
            }, fill)
            "remote" -> c.drawPath(Path().apply {
                moveTo(cx, cy - 0.5f * r)
                lineTo(cx + 0.48f * r, cy - 0.05f * r)
                lineTo(cx + 0.32f * r, cy - 0.05f * r)
                lineTo(cx + 0.32f * r, cy + 0.42f * r)
                lineTo(cx - 0.32f * r, cy + 0.42f * r)
                lineTo(cx - 0.32f * r, cy - 0.05f * r)
                lineTo(cx - 0.48f * r, cy - 0.05f * r)
                close()
            }, fill)
        }
    }

    /**
     * The day's ring: the track, and the worked share of the required day in the accent; a full
     * day with overtime is green, as on Today.
     */
    private fun ring(context: Context, dp: Int, percent: Int, overtime: Boolean): Bitmap {
        val px = (dp * context.resources.displayMetrics.density).toInt().coerceAtLeast(1)
        val bmp = Bitmap.createBitmap(px, px, Bitmap.Config.ARGB_8888)
        val c = Canvas(bmp)
        val stroke = px * 0.11f
        val r = RectF(stroke / 2, stroke / 2, px - stroke / 2, px - stroke / 2)
        val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeWidth = stroke
            strokeCap = Paint.Cap.ROUND
            color = context.getColor(R.color.widget_track)
        }
        c.drawOval(r, paint)
        val p = percent.coerceIn(0, 100)
        if (p > 0) {
            paint.color = context.getColor(if (overtime) R.color.widget_green else R.color.widget_accent)
            c.drawArc(r, -90f, 360f * p / 100f, false, paint)
        }
        return bmp
    }
}

/** Small «امروز»: the ring of the day and the leave time. */
class TodaySmallWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, m: AppWidgetManager, ids: IntArray) =
        ShenavarWidgets.update(context, m, ids, TodaySmallWidget::class.java)
}

/** Medium «امروز»: the leave time, the entry and the time left, the balance, «یادداشت خروج». */
class TodayMediumWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, m: AppWidgetManager, ids: IntArray) =
        ShenavarWidgets.update(context, m, ids, TodayMediumWidget::class.java)
}

/** Small «تراز»: the period's balance, the catch-up a day, the days with problems. */
class BalanceWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, m: AppWidgetManager, ids: IntArray) =
        ShenavarWidgets.update(context, m, ids, BalanceWidget::class.java)
}
