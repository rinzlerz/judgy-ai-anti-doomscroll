package com.judgy.judgy

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Bundle
import android.provider.Settings
import android.view.View
import android.widget.RemoteViews

/**
 * Home screen widget: today's screen time (big), time in each doom app,
 * a button that shows the mode and switches it, and a lock button (hidden in
 * Leisure Mode). Dart pushes the numbers through [save]; the widget redraws from
 * what was saved last, so it works with the app closed.
 */
class JudgyWidget : AppWidgetProvider() {
    companion object {
        private const val PREFS = "judgy"
        const val ACTION_LOCK = "com.judgy.judgy.WIDGET_LOCK"
        const val ACTION_MODE = "com.judgy.judgy.WIDGET_MODE"
        private const val CYAN = 0xFF00E5FF.toInt()
        private const val GREEN = 0xFF39FF7A.toInt()
        private const val RED = 0xFFFF3D5A.toInt()

        /**
         * Saves the latest mood and the enabled doom apps from Dart, then
         * redraws every widget. [apps] holds lines like "TikTok=pkg1,pkg2".
         */
        fun save(context: Context, mood: Int, meter: Int, doom: String, apps: String) {
            context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
                .putInt("w_mood", mood).putInt("w_meter", meter).putString("w_doom", doom)
                .putString("w_apps", apps)
                .apply()
            refresh(context)
        }

        fun refresh(context: Context) {
            val mgr = AppWidgetManager.getInstance(context)
            val ids = mgr.getAppWidgetIds(ComponentName(context, JudgyWidget::class.java))
            ids.forEach { draw(context, mgr, it) }
        }

        private fun draw(context: Context, mgr: AppWidgetManager, id: Int) {
            // Upright, the widget is as tall as its "max height".
            val height = mgr.getAppWidgetOptions(id)
                .getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT, 0)
            mgr.updateAppWidget(id, views(context, height))
        }

        /** [height] is the widget's height in dp, or 0 if unknown. */
        private fun views(context: Context, height: Int): RemoteViews {
            val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            val apps = parseApps(prefs.getString("w_apps", "") ?: "")
            val locked = prefs.getBoolean("doom_lock", false)

            val v = RemoteViews(context.packageName, R.layout.judgy_widget)
            // Nothing is watched or blocked in Leisure Mode, so the lock
            // button would do nothing there.
            val leisure = prefs.getBoolean(JudgyChannel.KEY_LEISURE, false)
            v.setTextViewText(R.id.widget_mode, if (leisure) "⇄ LEISURE MODE" else "⇄ PRODUCTIVITY")
            v.setTextColor(R.id.widget_mode, if (leisure) GREEN else CYAN)
            v.setInt(
                R.id.widget_mode, "setBackgroundResource",
                if (leisure) R.drawable.widget_lock_bg_on else R.drawable.widget_mode_bg,
            )
            v.setOnClickPendingIntent(
                R.id.widget_mode,
                PendingIntent.getBroadcast(
                    context, 12,
                    Intent(context, JudgyWidget::class.java).setAction(ACTION_MODE),
                    PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
                ),
            )
            v.setViewVisibility(R.id.widget_lock, if (leisure) View.GONE else View.VISIBLE)
            val usage = UsageToday.read(context)
            v.setTextViewText(R.id.widget_screen_time, duration(usage.screenMs))
            val perApp = apps.map { (name, pkgs) ->
                name to pkgs.sumOf { usage.perPackageMs[it] ?: 0L }
            }.filter { it.second >= 60_000L }.sortedByDescending { it.second }
            val doomTotal = perApp.sumOf { it.second }
            v.setTextViewText(R.id.widget_doom_total, "Doom Apps - " + duration(doomTotal))
            // Fewer app lines on a short widget, so the big number still fits
            // above both buttons.
            val lines = when {
                leisure || height == 0 || height >= 240 -> 3
                height >= 210 -> 2
                else -> 1
            }
            v.setTextViewText(
                R.id.widget_doom_apps,
                if (perApp.isEmpty()) "None today. Judgy is proud."
                else perApp.take(lines).joinToString("\n") { "${it.first} - ${duration(it.second)}" },
            )

            val openApp = PendingIntent.getActivity(
                context, 10,
                Intent(context, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
            )
            v.setOnClickPendingIntent(R.id.widget_root, openApp)

            // Locking works straight from the widget; unlocking stays in the
            // app (press and hold), and without "Display over other apps"
            // the button opens the app so the lock can be set up there.
            // Green until pressed, red while the lock is on.
            v.setTextViewText(R.id.widget_lock, if (locked) "LOCKED" else "LOCK DOOM APPS")
            v.setTextColor(R.id.widget_lock, if (locked) RED else GREEN)
            v.setInt(
                R.id.widget_lock, "setBackgroundResource",
                if (locked) R.drawable.widget_lock_bg else R.drawable.widget_lock_bg_on,
            )
            val lockIntent = if (!locked && Settings.canDrawOverlays(context)) {
                PendingIntent.getBroadcast(
                    context, 11,
                    Intent(context, JudgyWidget::class.java).setAction(ACTION_LOCK),
                    PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
                )
            } else {
                openApp
            }
            v.setOnClickPendingIntent(R.id.widget_lock, lockIntent)
            return v
        }

        private fun parseApps(raw: String): List<Pair<String, List<String>>> =
            raw.lines().filter { '=' in it }.map { line ->
                val (name, pkgs) = line.split('=', limit = 2)
                name to pkgs.split(',').filter { it.isNotBlank() }
            }

        /** "0m", "42m", "3h 05m", like the app. */
        private fun duration(ms: Long): String {
            val mins = ms / 60_000
            val h = mins / 60
            val m = mins % 60
            return if (h == 0L) "${m}m" else "${h}h %02dm".format(m)
        }
    }

    override fun onUpdate(context: Context, mgr: AppWidgetManager, ids: IntArray) {
        ids.forEach { draw(context, mgr, it) }
    }

    /** Resized: the number of app lines may change. */
    override fun onAppWidgetOptionsChanged(
        context: Context, mgr: AppWidgetManager, id: Int, options: Bundle,
    ) {
        draw(context, mgr, id)
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action == ACTION_MODE) {
            val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            val leisure = !prefs.getBoolean(JudgyChannel.KEY_LEISURE, false)
            prefs.edit().putBoolean(JudgyChannel.KEY_LEISURE, leisure).apply()
            JudgyChannel.notifyLeisureChanged(leisure)
            if (leisure) WatchService.cancelAlert(context)
            refresh(context)
        }
        if (intent.action == ACTION_LOCK) {
            context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
                .putBoolean("doom_lock", true).apply()
            JudgyChannel.notifyLockChanged(true)
            WatchService.cancelAlert(context)
            refresh(context)
        }
    }
}
