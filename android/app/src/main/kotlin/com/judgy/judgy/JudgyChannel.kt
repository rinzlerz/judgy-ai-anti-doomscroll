package com.judgy.judgy

import android.Manifest
import android.app.AppOpsManager
import android.app.usage.UsageEvents
import android.app.usage.UsageStatsManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.os.Process
import android.provider.Settings
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/** The `judgy/usage` method channel: everything Dart asks Android for. */
object JudgyChannel {
    private const val MOOD_PREFIX = "mood_seconds_"
    private const val KEY_LOCK = "doom_lock"
    const val KEY_LEISURE = "leisure_mode"

    private fun prefs(context: Context) =
        context.getSharedPreferences("judgy", Context.MODE_PRIVATE)

    /** The live channel, so the widget can tell Dart what was tapped. */
    private var channel: MethodChannel? = null

    fun notifyLockChanged(on: Boolean) {
        channel?.invokeMethod("lockChanged", on)
    }

    fun notifyLeisureChanged(on: Boolean) {
        channel?.invokeMethod("leisureChanged", on)
    }

    fun register(context: Context, engine: FlutterEngine) {
        MethodChannel(engine.dartExecutor.binaryMessenger, "judgy/usage")
            .also { channel = it }
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "hasUsageAccess" -> result.success(hasUsageAccess(context))
                    "openUsageAccessSettings" -> {
                        open(context, Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS))
                        result.success(null)
                    }
                    "getForegroundApp" -> result.success(mapOf(
                        "package" to foregroundPackage(context),
                        "screenOn" to power(context).isInteractive,
                    ))
                    "startWatching" -> {
                        askForNotifications()
                        result.success(WatchService.start(context))
                    }
                    "stopWatching" -> {
                        WatchService.stop(context)
                        result.success(null)
                    }
                    "isWatching" -> result.success(WatchService.running)
                    "isWatchEnabled" -> result.success(WatchService.isEnabled(context))
                    "areNotificationsAllowed" -> result.success(WatchService.notificationsAllowed(context))
                    "alertMood" -> {
                        WatchService.alert(
                            context,
                            call.argument<String>("title") ?: "Judgy",
                            call.argument<String>("text") ?: "",
                            call.argument<Boolean>("lockAction") ?: false,
                        )
                        result.success(null)
                    }
                    "getMoodAlerts" -> result.success(WatchService.alertsEnabled(context))
                    "setMoodAlerts" -> {
                        WatchService.setAlertsEnabled(context, call.argument<Boolean>("on") ?: true)
                        result.success(null)
                    }
                    "canDrawOverlays" -> result.success(Settings.canDrawOverlays(context))
                    "openOverlaySettings" -> {
                        open(context, Intent(
                            Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                            Uri.parse("package:${context.packageName}"),
                        ))
                        result.success(null)
                    }
                    "bringToFront" -> result.success(bringToFront(context))
                    "getDoomLock" -> result.success(prefs(context).getBoolean(KEY_LOCK, false))
                    "setDoomLock" -> {
                        prefs(context).edit()
                            .putBoolean(KEY_LOCK, call.argument<Boolean>("on") ?: false).apply()
                        JudgyWidget.refresh(context)
                        result.success(null)
                    }
                    "getLeisureMode" -> result.success(prefs(context).getBoolean(KEY_LEISURE, false))
                    "setLeisureMode" -> {
                        prefs(context).edit()
                            .putBoolean(KEY_LEISURE, call.argument<Boolean>("on") ?: false).apply()
                        JudgyWidget.refresh(context)
                        result.success(null)
                    }
                    "updateWidget" -> {
                        JudgyWidget.save(
                            context,
                            call.argument<Int>("mood") ?: 0,
                            call.argument<Int>("meter") ?: 0,
                            call.argument<String>("doom") ?: "0m",
                            call.argument<String>("apps") ?: "",
                        )
                        result.success(null)
                    }
                    "getMoodSeconds" -> {
                        val prefs = prefs(context)
                        result.success(
                            prefs.all.filterKeys { it.startsWith(MOOD_PREFIX) }
                                .mapNotNull { (k, v) -> (v as? Int)?.let { k.removePrefix(MOOD_PREFIX) to it } }
                                .toMap(),
                        )
                    }
                    "setMoodSeconds" -> {
                        val mood = call.argument<String>("mood")
                        val seconds = call.argument<Int>("seconds")
                        if (mood != null && seconds != null) {
                            prefs(context).edit().putInt(MOOD_PREFIX + mood, seconds).apply()
                        }
                        result.success(null)
                    }
                    "clearMoodSeconds" -> {
                        val editor = prefs(context).edit()
                        prefs(context).all.keys.filter { it.startsWith(MOOD_PREFIX) }
                            .forEach { editor.remove(it) }
                        editor.apply()
                        result.success(null)
                    }
                    "getHabits" -> result.success(prefs(context).getString(HabitReminders.KEY_HABITS, null))
                    "setHabits" -> {
                        val habits = call.argument<String>("habits")
                        // commit, not apply: Dart needs to know it was really written.
                        val saved = habits != null &&
                            prefs(context).edit().putString(HabitReminders.KEY_HABITS, habits).commit()
                        if (saved) {
                            HabitReminders.sync(context)
                            if (HabitReminders.lead(context) != HabitReminders.OFF) askForNotifications()
                        }
                        result.success(saved)
                    }
                    "getReminders" -> result.success(mapOf(
                        "minutes" to HabitReminders.lead(context),
                        "notifications" to HabitReminders.notificationsAllowed(context),
                        "exact" to HabitReminders.exactAllowed(context),
                    ))
                    "setReminders" -> {
                        val minutes = call.argument<Int>("minutes") ?: HabitReminders.OFF
                        val saved = HabitReminders.setLead(context, minutes)
                        if (minutes != HabitReminders.OFF) askForNotifications()
                        result.success(saved)
                    }
                    "openExactAlarmSettings" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                            open(context, Intent(
                                Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM,
                                Uri.parse("package:${context.packageName}"),
                            ))
                        }
                        result.success(null)
                    }
                    "takeOpenHabits" -> {
                        result.success(MainActivity.openHabits)
                        MainActivity.openHabits = false
                    }
                    "openNotificationSettings" -> {
                        openNotificationSettings(context)
                        result.success(null)
                    }
                    "isIgnoringBatteryOptimizations" ->
                        result.success(power(context).isIgnoringBatteryOptimizations(context.packageName))
                    "requestIgnoreBatteryOptimizations" -> {
                        requestBatteryExemption(context)
                        result.success(null)
                    }
                    "updateNotification" -> {
                        WatchService.update(
                            context,
                            call.argument<String>("title") ?: "Judgy",
                            call.argument<String>("text") ?: "",
                        )
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun power(context: Context) =
        context.getSystemService(Context.POWER_SERVICE) as PowerManager

    private fun open(context: Context, intent: Intent) {
        context.startActivity(intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
    }

    fun hasUsageAccess(context: Context): Boolean {
        val ops = context.getSystemService(Context.APP_OPS_SERVICE) as AppOpsManager
        val mode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            ops.unsafeCheckOpNoThrow(AppOpsManager.OPSTR_GET_USAGE_STATS, Process.myUid(), context.packageName)
        } else {
            @Suppress("DEPRECATION")
            ops.checkOpNoThrow(AppOpsManager.OPSTR_GET_USAGE_STATS, Process.myUid(), context.packageName)
        }
        return mode == AppOpsManager.MODE_ALLOWED
    }

    /** Latest app moved to the foreground in the last 10 minutes, or null. */
    private fun foregroundPackage(context: Context): String? {
        val usm = context.getSystemService(Context.USAGE_STATS_SERVICE) as UsageStatsManager
        val now = System.currentTimeMillis()
        val events = usm.queryEvents(now - 10 * 60 * 1000, now)
        val event = UsageEvents.Event()
        var latest: String? = null
        while (events.hasNextEvent()) {
            events.getNextEvent(event)
            if (event.eventType == UsageEvents.Event.ACTIVITY_RESUMED) latest = event.packageName
        }
        return latest
    }

    /** Android 13+ hides the "Judgy is watching" notification unless allowed. */
    private fun askForNotifications() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return
        val activity = JudgyEngine.activity?.get() ?: return
        if (activity.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) !=
            PackageManager.PERMISSION_GRANTED
        ) {
            activity.requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 1)
        }
    }

    /**
     * Pulls Judgy's screen in front of whatever is open (a locked doom app).
     * Android only allows this from the background with "Display over other
     * apps" granted, so it returns false without it.
     */
    private fun bringToFront(context: Context): Boolean {
        if (!Settings.canDrawOverlays(context)) return false
        return try {
            context.startActivity(
                Intent(context, MainActivity::class.java).addFlags(
                    Intent.FLAG_ACTIVITY_NEW_TASK or
                        Intent.FLAG_ACTIVITY_REORDER_TO_FRONT or
                        Intent.FLAG_ACTIVITY_SINGLE_TOP,
                ),
            )
            true
        } catch (e: Exception) {
            false
        }
    }

    private fun openNotificationSettings(context: Context) {
        val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                .putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName)
        } else {
            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS)
                .setData(Uri.parse("package:${context.packageName}"))
        }
        open(context, intent)
    }

    /** Asks Android not to put Judgy to sleep; falls back to the full list. */
    private fun requestBatteryExemption(context: Context) {
        try {
            open(context, Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS)
                .setData(Uri.parse("package:${context.packageName}")))
        } catch (e: Exception) {
            open(context, Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
        }
    }
}
