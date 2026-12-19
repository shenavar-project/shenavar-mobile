package ir.shenavar.shenavar

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.BitmapShader
import android.graphics.Canvas
import android.graphics.DashPathEffect
import android.graphics.Matrix
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import android.graphics.Shader
import android.graphics.drawable.Icon
import android.os.Build
import android.os.Bundle
import android.os.SystemClock
import android.view.View
import android.widget.RemoteViews
import java.io.File
import java.util.Calendar
import kotlin.math.max
import kotlin.math.min

/**
 * The home-screen widgets (artboard 11): small «امروز», medium «امروز» and small «تراز».
 *
 * They draw only what the app last wrote (`Store._publishWidget` in Dart: the core's figures,
 * already formatted with Persian digits); they never call the core and never send anything. A tap
 * opens the app on the matching tab; «یادداشت خروج» opens it and the app notes the departure
 * locally, as the desktop's tray does.
 *
 * They wear the app's skin (`Store.publishWidgetScene`, «ابزارک‌ها با سبک»): its scene behind them,
 * painted by the app, and its colors on them; the default skin keeps the plain look.
 */
object ShenavarWidgets {
    const val EXTRA_ACTION = "shenavar_action"
    private const val EXTRA_TOKEN = "shenavar_token"
    private const val PREFS = "shenavar_widget"

    /** The skin's colors, apart from the lines' prefs (which [save] clears each time). */
    private const val LOOK = "shenavar_widget_look"
    private val SCENES = listOf("small_light", "small_dark", "wide_light", "wide_dark")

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

    /**
     * Keeps the skin the app sent (`widget_scene`): its four scenes as files and its colors for light
     * and dark; or, for the default skin, nothing (the plain look). Then redraws every widget.
     */
    fun saveScene(context: Context, v: Map<String, Any?>) {
        val dir = File(context.filesDir, "widget_scene")
        val skin = v["skin"] as? String ?: "default"
        val e = context.getSharedPreferences(LOOK, Context.MODE_PRIVATE).edit().clear()
        if (skin == "default") {
            dir.deleteRecursively()
        } else {
            dir.mkdirs()
            for (k in SCENES) {
                val bytes = v[k] as? ByteArray ?: error("no $k")
                val tmp = File(dir, "$k.png.tmp")
                tmp.writeBytes(bytes)
                if (!tmp.renameTo(File(dir, "$k.png"))) error("can't keep $k")
            }
            for (mode in listOf("light", "dark")) {
                val m = v[mode] as? Map<*, *> ?: error("no $mode")
                for ((k, x) in m) {
                    when (x) {
                        is Boolean -> e.putBoolean("${mode}_$k", x)
                        // A color past 2³¹ comes as a Long: its low 32 bits are the ARGB.
                        is Number -> e.putInt("${mode}_$k", x.toLong().toInt())
                    }
                }
            }
            e.putString("skin", skin)
        }
        e.commit()
        updateAll(context)
    }

    fun updateAll(context: Context) {
        val m = AppWidgetManager.getInstance(context)
        for (cls in listOf(TodaySmallWidget::class.java, TodayMediumWidget::class.java, BalanceWidget::class.java)) {
            val ids = m.getAppWidgetIds(ComponentName(context, cls))
            if (ids.isNotEmpty()) update(context, m, ids, cls)
        }
    }

    /** Each widget drawn at its own size, since its scene is. */
    fun update(context: Context, m: AppWidgetManager, ids: IntArray, cls: Class<*>) {
        val l = Lines(context)
        val look = Look(context)
        for (id in ids) {
            val views = when (cls) {
                TodaySmallWidget::class.java -> todaySmall(context, l, Face(context, look, m, id, wide = false))
                TodayMediumWidget::class.java -> todayMedium(context, l, Face(context, look, m, id, wide = true))
                else -> balance(context, l, Face(context, look, m, id, wide = false))
            }
            m.updateAppWidget(id, views)
        }
    }

    /** The colors a widget is drawn in, in one mode. */
    private class Ink(
        val label: Int,
        val label2: Int,
        val accent: Int,
        val track: Int,
        val button: Int,
        val onButton: Int,
        val deficit: Int,
        val overtime: Int,
        /** The resources of the side the ink is on (light ink: dark mode's), for the week's status colors. */
        val res: Context,
        /** Inside the ring, over a scene, so the worked time reads whatever is behind it; 0 on the plain look. */
        val veil: Int = 0,
    )

    private fun isNight(context: Context) =
        (context.resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK) == Configuration.UI_MODE_NIGHT_YES

    /** The app's resources in light or dark mode, whatever the phone's is now. */
    private fun modeContext(context: Context, night: Boolean): Context {
        val cfg = Configuration(context.resources.configuration)
        cfg.uiMode = (cfg.uiMode and Configuration.UI_MODE_NIGHT_MASK.inv()) or
            (if (night) Configuration.UI_MODE_NIGHT_YES else Configuration.UI_MODE_NIGHT_NO)
        return context.createConfigurationContext(cfg)
    }

    /** The plain look's colors (`res/values/widget.xml`, and `values-night`'s). */
    private fun plainInk(context: Context, night: Boolean): Ink {
        val c = modeContext(context, night)
        return Ink(
            c.getColor(R.color.widget_label), c.getColor(R.color.widget_label2), c.getColor(R.color.widget_accent),
            c.getColor(R.color.widget_track), c.getColor(R.color.widget_accent), 0xFFFFFFFF.toInt(),
            c.getColor(R.color.widget_orange), c.getColor(R.color.widget_green), c,
        )
    }

    /** The skin the app sent ([saveScene]), or the plain look; its scenes, if they're all there. */
    private class Look(context: Context) {
        private val p = context.getSharedPreferences(LOOK, Context.MODE_PRIVATE)
        private val dir = File(context.filesDir, "widget_scene")
        val skin: String? = p.getString("skin", null)?.takeIf { s -> SCENES.all { File(dir, "$it.png").exists() } && s.isNotEmpty() }
        val day: Ink = skin?.let { skinInk(context, "light") } ?: plainInk(context, false)
        val night: Ink = skin?.let { skinInk(context, "dark") } ?: plainInk(context, true)

        fun ink(night: Boolean) = if (night) this.night else day
        fun scene(wide: Boolean, night: Boolean) =
            File(dir, "${if (wide) "wide" else "small"}_${if (night) "dark" else "light"}.png")

        private fun skinInk(context: Context, mode: String): Ink? {
            if (!p.contains("${mode}_label")) return null
            fun c(k: String) = p.getInt("${mode}_$k", 0)
            return Ink(
                c("label"), c("label2"), c("accent"), c("track"), c("button"), c("on_button"), c("deficit"),
                c("overtime"), modeContext(context, p.getBoolean("${mode}_light", false)), c("veil"),
            )
        }
    }

    /**
     * One widget's look: what differs between light and dark goes as a pair on Android 12+, so the
     * launcher switches it with the phone's mode by itself; before 12, the mode at drawing time (the app
     * redraws the widgets at each load).
     */
    private class Face(
        val context: Context,
        val look: Look,
        val m: AppWidgetManager,
        val id: Int,
        val wide: Boolean,
    ) {
        private val night = isNight(context)
        val now: Ink get() = look.ink(night)

        fun color(v: RemoteViews, viewId: Int, method: String = "setTextColor", pick: (Ink) -> Int) {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                v.setColorInt(viewId, method, pick(look.day), pick(look.night))
            } else {
                v.setInt(viewId, method, pick(now))
            }
        }

        fun image(v: RemoteViews, viewId: Int, draw: (Ink, Boolean) -> Bitmap) {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                v.setIcon(
                    viewId, "setImageIcon",
                    Icon.createWithBitmap(draw(look.day, false)), Icon.createWithBitmap(draw(look.night, true)),
                )
            } else {
                v.setImageViewBitmap(viewId, draw(now, night))
            }
        }

        /**
         * The skin's scene behind the widget, or the plain background. Launchers reapply a widget's
         * changes on the views they already have, so the plain look is set back explicitly.
         */
        fun background(v: RemoteViews) {
            val scenes = mutableMapOf<Boolean, Bitmap?>()
            if (look.skin != null) {
                val (w, h) = sizeDp()
                // The scene of the shape nearer the widget's: a small one made wide takes the medium's.
                val wideScene = w / h > 1.5f
                // Pixels a dp in the picture: the screen's, unless the long side would pass 720 (a
                // picture past that weighs on what a widget may carry, and the scenes are soft).
                val k = min(context.resources.displayMetrics.density, 720f / max(w, h))
                for (n in listOf(false, true)) {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S || n == night) {
                        scenes[n] = scene(look.scene(wideScene, n), (w * k).toInt().coerceAtLeast(1), (h * k).toInt().coerceAtLeast(1), 24f * k)
                    }
                }
            }
            if (scenes.isEmpty() || scenes.values.any { it == null }) {
                v.setViewVisibility(R.id.scene, View.GONE)
                v.setInt(R.id.root, "setBackgroundResource", R.drawable.widget_bg)
                return
            }
            v.setInt(R.id.root, "setBackgroundResource", 0)
            v.setViewVisibility(R.id.scene, View.VISIBLE)
            image(v, R.id.scene) { _, n -> scenes[n]!! }
        }

        /** The widget's size in dp, as the launcher gives it in the phone's orientation. */
        private fun sizeDp(): Pair<Float, Float> {
            val o: Bundle = m.getAppWidgetOptions(id)
            val land = context.resources.configuration.orientation == Configuration.ORIENTATION_LANDSCAPE
            val w = o.getInt(if (land) AppWidgetManager.OPTION_APPWIDGET_MAX_WIDTH else AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH)
            val h = o.getInt(if (land) AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT else AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT)
            // Not known yet (a launcher that hasn't said): the scene's own shape.
            if (w <= 0 || h <= 0) return Pair(if (wide) 364f else 170f, 170f)
            return Pair(w.toFloat(), h.toFloat())
        }

        /**
         * The scene cropped to fill [w]×[h], with the widget's corners ([radius]). Kept at its bottom
         * left: the ground and the props are there (the reading side is the right), so a widget taller
         * than the scene loses some of the right, one wider some of the sky.
         */
        private fun scene(file: File, w: Int, h: Int, radius: Float): Bitmap? {
            val src = BitmapFactory.decodeFile(file.path) ?: return null
            val out = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
            val s = max(w.toFloat() / src.width, h.toFloat() / src.height)
            val matrix = Matrix().apply {
                setScale(s, s)
                postTranslate(0f, h - src.height * s)
            }
            val paint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG).apply {
                shader = BitmapShader(src, Shader.TileMode.CLAMP, Shader.TileMode.CLAMP).apply { setLocalMatrix(matrix) }
            }
            Canvas(out).drawRoundRect(RectF(0f, 0f, w.toFloat(), h.toFloat()), radius, radius, paint)
            src.recycle()
            return out
        }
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

    private fun todaySmall(context: Context, l: Lines, f: Face): RemoteViews {
        val v = RemoteViews(context.packageName, R.layout.widget_today_small)
        v.setOnClickPendingIntent(R.id.root, open(context, "today", 10))
        f.background(v)
        f.color(v, R.id.worked) { it.label }
        f.color(v, R.id.of) { it.label2 }
        f.color(v, R.id.leave) { it.label }
        if (!l.signedIn || !l.fresh) {
            f.image(v, R.id.ring) { ink, _ -> ring(context, 96, 0, false, ink) }
            v.setTextViewText(R.id.worked, "—")
            v.setTextViewText(R.id.of, "")
            v.setTextViewText(R.id.leave, context.getString(if (l.signedIn) R.string.widget_stale else R.string.widget_signed_out))
            return v
        }
        val pct = l.n("progress").toInt()
        f.image(v, R.id.ring) { ink, _ -> ring(context, 96, pct, l.b("overtime"), ink) }
        v.setContentDescription(R.id.ring, l.s("progress_label"))
        v.setTextViewText(R.id.worked, l.s("worked"))
        v.setTextViewText(R.id.of, l.s("of"))
        v.setTextViewText(R.id.leave, l.s("leave_line"))
        return v
    }

    private fun todayMedium(context: Context, l: Lines, f: Face): RemoteViews {
        val v = RemoteViews(context.packageName, R.layout.widget_today_medium)
        v.setOnClickPendingIntent(R.id.root, open(context, "today", 20))
        v.setOnClickPendingIntent(R.id.note_out, open(context, "note_out", 21))
        f.background(v)
        for (id in listOf(R.id.headline, R.id.balance, R.id.worked)) f.color(v, id) { it.label }
        for (id in listOf(R.id.entry, R.id.left)) f.color(v, id) { it.label2 }
        f.color(v, R.id.note_out_bg, "setColorFilter") { it.button }
        f.color(v, R.id.note_out_text) { it.onButton }
        if (!l.signedIn || !l.fresh) {
            f.image(v, R.id.ring) { ink, _ -> ring(context, 64, 0, false, ink) }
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
        f.image(v, R.id.ring) { ink, _ -> ring(context, 64, l.n("progress").toInt(), l.b("overtime"), ink) }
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
        showWeek(context, v, l, f)
        return v
    }

    private fun balance(context: Context, l: Lines, f: Face): RemoteViews {
        val v = RemoteViews(context.packageName, R.layout.widget_balance)
        v.setOnClickPendingIntent(R.id.root, open(context, "balance", 30))
        f.background(v)
        f.color(v, R.id.period) { it.label2 }
        f.color(v, R.id.catch_up) { it.label2 }
        f.color(v, R.id.problems) { it.deficit }
        if (!l.signedIn) {
            v.setTextViewText(R.id.period, context.getString(R.string.widget_balance))
            v.setTextViewText(R.id.balance, "—")
            // Launchers reapply a widget's changes on the views they already have, so what one
            // state sets, the others set back.
            f.color(v, R.id.balance) { it.label }
            v.setTextViewText(R.id.catch_up, context.getString(R.string.widget_signed_out))
            v.setTextViewText(R.id.problems, "")
            v.setViewVisibility(R.id.week, View.GONE)
            return v
        }
        // A period's balance stays true after the day it was read; it says how old it is instead.
        v.setTextViewText(R.id.period, l.s("period_label"))
        v.setTextViewText(R.id.balance, l.s("balance"))
        val tone = l.s("balance_tone")
        f.color(v, R.id.balance) {
            when (tone) {
                "deficit" -> it.deficit
                "overtime" -> it.overtime
                else -> it.label
            }
        }
        v.setTextViewText(R.id.catch_up, if (l.fresh) l.s("catch_up") else context.getString(R.string.widget_stale))
        v.setTextViewText(R.id.problems, l.s("problems_text"))
        showWeek(context, v, l, f, small = true)
        return v
    }

    /** The week's icons, or nothing when the app wrote none (or wrote them another day). */
    private fun showWeek(context: Context, v: RemoteViews, l: Lines, f: Face, small: Boolean = false) {
        val codes = l.s("week").split(',').filter { it.isNotEmpty() }
        if (codes.size != 7 || !l.fresh) {
            v.setViewVisibility(R.id.week, View.GONE)
            return
        }
        v.setViewVisibility(R.id.week, View.VISIBLE)
        val today = l.n("week_today").toInt()
        f.image(v, R.id.week) { ink, _ -> week(context, codes, today, if (small) 12f else 16f, ink) }
        v.setContentDescription(R.id.week, l.s("week_label"))
    }

    /**
     * This week as seven icons, Saturday on the right (the widget reads right to left): a filled
     * circle in the day's status color with a glyph (complete ✓, deficit ↓, core-hour deficit !,
     * leave a crescent, holiday a star, telework a house), a dashed ring for a day with a missing
     * punch, a dot for a day to come, a faint one for the weekend; today ringed in the accent. The
     * status colors are the app's, never the skin's: light ink (a dark scene) takes their dark mode's.
     */
    private fun week(context: Context, codes: List<String>, today: Int, dp: Float, ink: Ink): Bitmap {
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
            val color = if (code == "today") ink.accent else ink.res.getColor(
                when (code) {
                    "ok" -> R.color.widget_st_ok
                    "deficit" -> R.color.widget_st_deficit
                    "core" -> R.color.widget_st_core
                    "leave" -> R.color.widget_st_leave
                    "holiday" -> R.color.widget_st_holiday
                    "remote" -> R.color.widget_st_remote
                    else -> R.color.widget_st_gray
                }
            )
            // Dark ink on yellow, white on the rest.
            val mark = if (code == "leave") 0xCC000000.toInt() else 0xFFFFFFFF.toInt()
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
                    fill.color = ink.track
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
                    line.color = mark
                    fill.color = mark
                    glyph(c, code, cx, cy, r, line, fill, color)
                }
            }
            if (i == today && code != "today") {
                line.pathEffect = null
                line.color = ink.accent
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
     * day with overtime is green, as on Today (in the ink's colors).
     */
    private fun ring(context: Context, dp: Int, percent: Int, overtime: Boolean, ink: Ink): Bitmap {
        val px = (dp * context.resources.displayMetrics.density).toInt().coerceAtLeast(1)
        val bmp = Bitmap.createBitmap(px, px, Bitmap.Config.ARGB_8888)
        val c = Canvas(bmp)
        val stroke = px * 0.11f
        val r = RectF(stroke / 2, stroke / 2, px - stroke / 2, px - stroke / 2)
        if (ink.veil != 0) {
            c.drawOval(r, Paint(Paint.ANTI_ALIAS_FLAG).apply { color = ink.veil })
        }
        val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeWidth = stroke
            strokeCap = Paint.Cap.ROUND
            color = ink.track
        }
        c.drawOval(r, paint)
        val p = percent.coerceIn(0, 100)
        if (p > 0) {
            paint.color = if (overtime) ink.overtime else ink.accent
            c.drawArc(r, -90f, 360f * p / 100f, false, paint)
        }
        return bmp
    }
}

/** Small «امروز»: the ring of the day and the leave time. */
class TodaySmallWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, m: AppWidgetManager, ids: IntArray) =
        ShenavarWidgets.update(context, m, ids, TodaySmallWidget::class.java)

    /** Resized: its scene is drawn again at the new size. */
    override fun onAppWidgetOptionsChanged(context: Context, m: AppWidgetManager, id: Int, options: Bundle) =
        ShenavarWidgets.update(context, m, intArrayOf(id), TodaySmallWidget::class.java)
}

/** Medium «امروز»: the leave time, the entry and the time left, the balance, «یادداشت خروج». */
class TodayMediumWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, m: AppWidgetManager, ids: IntArray) =
        ShenavarWidgets.update(context, m, ids, TodayMediumWidget::class.java)

    /** Resized: its scene is drawn again at the new size. */
    override fun onAppWidgetOptionsChanged(context: Context, m: AppWidgetManager, id: Int, options: Bundle) =
        ShenavarWidgets.update(context, m, intArrayOf(id), TodayMediumWidget::class.java)
}

/** Small «تراز»: the period's balance, the catch-up a day, the days with problems. */
class BalanceWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, m: AppWidgetManager, ids: IntArray) =
        ShenavarWidgets.update(context, m, ids, BalanceWidget::class.java)

    /** Resized: its scene is drawn again at the new size. */
    override fun onAppWidgetOptionsChanged(context: Context, m: AppWidgetManager, id: Int, options: Bundle) =
        ShenavarWidgets.update(context, m, intArrayOf(id), BalanceWidget::class.java)
}
