package com.judgy.judgy

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import android.util.Log

/**
 * Notifies before each weekly habit. Runs on Android's alarms alone, so it
 * works with the app closed, watching off and in Leisure Mode.
 *
 * Only one alarm is ever set: the next one due. Every change goes through
 * [sync], which works it out again, so no old alarm can be left behind.
 */
object HabitReminders {
    private const val TAG = "JudgyReminders"
    private const val CHANNEL_ID = "judgy_habits"
    private const val NOTIFICATION_ID = 3
    const val KEY_HABITS = "habits"
    private const val KEY_LEAD = "reminder_minutes"
    private const val KEY_NEXT = "reminder_next"

    /** Saved when reminders are off. */
    const val OFF = -1
    private const val DEFAULT_LEAD = 15

    private fun prefs(context: Context) =
        context.getSharedPreferences("judgy", Context.MODE_PRIVATE)

    private fun notifications(context: Context) =
        context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

    private fun alarms(context: Context) =
        context.getSystemService(Context.ALARM_SERVICE) as AlarmManager

    /** Minutes before each habit, or [OFF]. */
    fun lead(context: Context): Int = prefs(context).getInt(KEY_LEAD, DEFAULT_LEAD)

    /** Returns whether it was written. */
    fun setLead(context: Context, minutes: Int): Boolean =
        prefs(context).edit().putInt(KEY_LEAD, minutes).commit().also { sync(context) }

    /** Whether Android fires our alarms on the minute, not just roughly. */
    fun exactAllowed(context: Context): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.S || alarms(context).canScheduleExactAlarms()

    /** Whether Android shows habit reminders (app and channel allowed). */
    fun notificationsAllowed(context: Context): Boolean {
        val nm = notifications(context)
        if (!nm.areNotificationsEnabled()) return false
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return true
        val channel = nm.getNotificationChannel(CHANNEL_ID)
        return channel == null || channel.importance != NotificationManager.IMPORTANCE_NONE
    }

    /** Shows reminders that are due and sets the alarm for the next one. */
    @Synchronized
    fun sync(context: Context) {
        try {
            createChannel(context)
            val lead = lead(context)
            val text = prefs(context).getString(KEY_HABITS, null)
            val habits = if (lead == OFF || text == null) emptyList() else HabitSchedule.parse(text)
            val now = System.currentTimeMillis()
            // The alarm we were waiting for: if it has passed (it just fired,
            // or the phone was off), show what is due since then.
            val waiting = prefs(context).getLong(KEY_NEXT, Long.MAX_VALUE)
            if (waiting <= now) {
                HabitSchedule.due(habits, lead, waiting, now).forEach { show(context, it) }
            }
            val next = HabitSchedule.next(habits, lead, now)
            if (next == null) {
                alarms(context).cancel(alarmIntent(context))
                prefs(context).edit().remove(KEY_NEXT).apply()
            } else {
                setAlarm(context, next.at)
                prefs(context).edit().putLong(KEY_NEXT, next.at).apply()
            }
        } catch (e: Exception) {
            // E.g. unreadable habits: leave them alone, the Habits tab says so.
            Log.w(TAG, "Could not schedule habit reminders", e)
        }
    }

    private fun setAlarm(context: Context, at: Long) {
        val alarms = alarms(context)
        val intent = alarmIntent(context)
        if (exactAllowed(context)) {
            try {
                alarms.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, intent)
                return
            } catch (e: SecurityException) {
                Log.w(TAG, "Exact alarms refused", e)
            }
        }
        alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, intent)
    }

    /** Always the same intent, so setting an alarm replaces the last one. */
    private fun alarmIntent(context: Context): PendingIntent =
        PendingIntent.getBroadcast(
            context, 20,
            Intent(context, HabitReminderReceiver::class.java),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )

    private fun createChannel(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        notifications(context).createNotificationChannel(
            NotificationChannel(
                CHANNEL_ID, "Habit reminders", NotificationManager.IMPORTANCE_HIGH,
            ).apply {
                description = "Reminds you before each activity in the Habits tab."
                enableVibration(true)
            },
        )
    }

    private fun show(context: Context, reminder: Reminder) {
        val habit = reminder.habit
        val open = PendingIntent.getActivity(
            context, 21,
            Intent(context, MainActivity::class.java)
                .setAction(MainActivity.ACTION_OPEN_HABITS)
                .addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(context, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
                .setPriority(Notification.PRIORITY_HIGH)
                .setDefaults(Notification.DEFAULT_ALL)
        }
        // Tagged per habit, so two at the same time both show.
        notifications(context).notify(
            "${habit.weekday}|${habit.minutes}|${habit.name}",
            NOTIFICATION_ID,
            builder
                .setSmallIcon(R.drawable.ic_stat_judgy)
                .setColor(context.getColor(R.color.judgy_accent))
                .setContentTitle("${habit.name} at ${habit.timeLabel}")
                .setContentText("Judgy will know if you skip it.")
                .setWhen(reminder.start)
                .setShowWhen(true)
                .setContentIntent(open)
                .setAutoCancel(true)
                .setCategory(Notification.CATEGORY_REMINDER)
                .build(),
        )
    }
}

/**
 * The alarm itself, plus everything that drops or shifts alarms: a reboot, an
 * app update, a new time or time zone, and exact alarms being allowed.
 */
class HabitReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) = HabitReminders.sync(context)
}
