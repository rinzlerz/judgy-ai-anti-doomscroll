package com.judgy.judgy

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import android.provider.Settings
import android.util.Log

/**
 * Foreground service that keeps Judgy's process (and its Dart brain in
 * [JudgyEngine]) alive while the app is closed. The Dart side does the
 * watching; this only holds the door open and shows the ongoing notification.
 */
class WatchService : Service() {
    companion object {
        private const val TAG = "JudgyWatch"
        private const val CHANNEL_ID = "judgy_watch_v2"
        private const val OLD_CHANNEL_ID = "judgy_watch"
        private const val NOTIFICATION_ID = 1
        private const val ALERT_CHANNEL_ID = "judgy_alerts"
        private const val ALERT_ID = 2
        private const val KEY_ALERTS = "mood_alerts"
        private const val PREFS = "judgy"
        private const val KEY_ENABLED = "watch_enabled"

        @Volatile
        var running = false
            private set

        /** The user's choice; on until they turn it off in Settings. */
        fun isEnabled(context: Context): Boolean =
            context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getBoolean(KEY_ENABLED, true)

        private fun setEnabled(context: Context, on: Boolean) {
            context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
                .edit().putBoolean(KEY_ENABLED, on).apply()
        }

        /** Starts watching. Returns false if Android refused (e.g. app in background). */
        fun start(context: Context): Boolean {
            setEnabled(context, true)
            if (running) return true
            return try {
                val intent = Intent(context, WatchService::class.java)
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    context.startForegroundService(intent)
                } else {
                    context.startService(intent)
                }
                // The service's onCreate runs a moment later; count it as on
                // now so Dart doesn't think it failed and skip updates.
                running = true
                true
            } catch (e: Exception) {
                Log.w(TAG, "Could not start the watch service", e)
                false
            }
        }

        fun stop(context: Context) {
            setEnabled(context, false)
            running = false
            context.stopService(Intent(context, WatchService::class.java))
        }

        private var lastTitle = "Judgy is watching"
        private var lastText = "Doomscroll and I'll know."

        /** Refreshes the ongoing notification with Judgy's latest mood. */
        fun update(context: Context, title: String, text: String) {
            lastTitle = title
            lastText = text
            repost(context)
        }

        /**
         * Posts the notification again. Needed after the user allows
         * notifications: Android drops the one posted before that.
         */
        fun repost(context: Context) {
            if (!running) return
            val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.notify(NOTIFICATION_ID, build(context))
        }

        /** The user's choice for mood-change alerts; on by default. */
        fun alertsEnabled(context: Context): Boolean =
            context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getBoolean(KEY_ALERTS, true)

        fun setAlertsEnabled(context: Context, on: Boolean) {
            context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
                .edit().putBoolean(KEY_ALERTS, on).apply()
        }

        /**
         * A separate, attention-grabbing notification (pops up, sound and
         * vibration) for when Judgy's mood gets worse.
         */
        fun alert(context: Context, title: String, text: String, lockAction: Boolean = false) {
            val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                nm.createNotificationChannel(
                    NotificationChannel(
                        ALERT_CHANNEL_ID, "Mood changes", NotificationManager.IMPORTANCE_HIGH,
                    ).apply {
                        description = "Pops up when Judgy gets more judgy."
                        enableVibration(true)
                    },
                )
            }
            val open = PendingIntent.getActivity(
                context, 1,
                Intent(context, MainActivity::class.java)
                    .addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
            )
            val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                Notification.Builder(context, ALERT_CHANNEL_ID)
            } else {
                @Suppress("DEPRECATION")
                Notification.Builder(context)
                    .setPriority(Notification.PRIORITY_HIGH)
                    .setDefaults(Notification.DEFAULT_ALL)
            }
            nm.notify(
                ALERT_ID,
                builder
                    .setSmallIcon(R.drawable.ic_stat_judgy)
                    .setColor(context.getColor(R.color.judgy_accent))
                    .setContentTitle(title)
                    .setContentText(text)
                    .setContentIntent(open)
                    .setAutoCancel(true)
                    .setCategory(Notification.CATEGORY_REMINDER)
                    .apply { if (lockAction) addAction(lockActionFor(context, open)) }
                    .build(),
            )
        }

        /**
         * "Lock doom apps" button on the alert. It locks straight away when
         * Judgy may show over other apps; otherwise it opens the app, which
         * asks for that permission.
         */
        private fun lockActionFor(context: Context, open: PendingIntent): Notification.Action {
            val tap = if (Settings.canDrawOverlays(context)) {
                PendingIntent.getBroadcast(
                    context, 12,
                    Intent(context, JudgyWidget::class.java).setAction(JudgyWidget.ACTION_LOCK),
                    PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
                )
            } else {
                open
            }
            @Suppress("DEPRECATION")
            return Notification.Action.Builder(R.drawable.ic_stat_judgy, "Lock doom apps", tap).build()
        }

        fun cancelAlert(context: Context) {
            val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.cancel(ALERT_ID)
        }

        /** Whether Android shows Judgy's notifications at all. */
        fun notificationsAllowed(context: Context): Boolean {
            val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            if (!nm.areNotificationsEnabled()) return false
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val channel = nm.getNotificationChannel(CHANNEL_ID)
                if (channel != null && channel.importance == NotificationManager.IMPORTANCE_NONE) return false
            }
            return true
        }

        private fun build(context: Context): Notification {
            val open = PendingIntent.getActivity(
                context, 0,
                Intent(context, MainActivity::class.java)
                    .addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
            )
            val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                Notification.Builder(context, CHANNEL_ID)
            } else {
                @Suppress("DEPRECATION")
                Notification.Builder(context)
            }
            return builder
                .setSmallIcon(R.drawable.ic_stat_judgy)
                .setColor(context.getColor(R.color.judgy_accent))
                .setContentTitle(lastTitle)
                .setContentText(lastText)
                .setContentIntent(open)
                .setOngoing(true)
                .setOnlyAlertOnce(true)
                .setShowWhen(false)
                .build()
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            // Default importance so the icon shows in the status bar (silent
            // notifications are hidden there on Samsung and others), no sound.
            val channel = NotificationChannel(
                CHANNEL_ID, "Judgy watching", NotificationManager.IMPORTANCE_DEFAULT,
            ).apply {
                description = "Shows Judgy's mood while it watches in the background."
                setSound(null, null)
                enableVibration(false)
                setShowBadge(false)
            }
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.deleteNotificationChannel(OLD_CHANNEL_ID)
            nm.createNotificationChannel(channel)
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            startForeground(NOTIFICATION_ID, build(this), ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE)
        } else {
            startForeground(NOTIFICATION_ID, build(this))
        }
        running = true
        // If Android restarted us after killing the process, wake the brain up.
        JudgyEngine.ensure(this)
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (!isEnabled(this)) {
            stopSelf()
            return START_NOT_STICKY
        }
        return START_STICKY
    }

    override fun onDestroy() {
        running = false
        super.onDestroy()
    }
}
