package com.judgy.judgy

import android.app.usage.UsageEvents
import android.app.usage.UsageStatsManager
import android.content.Context
import android.content.Intent
import java.util.Calendar

/**
 * Today's screen time (since midnight) and time per app, worked out from
 * Android's usage events, so it counts even when Judgy wasn't running.
 * The home screen (launcher) isn't counted, like Digital Wellbeing.
 */
class UsageToday(val screenMs: Long, val perPackageMs: Map<String, Long>) {
    companion object {
        fun read(context: Context): UsageToday {
            if (!JudgyChannel.hasUsageAccess(context)) return UsageToday(0, emptyMap())
            val usm = context.getSystemService(Context.USAGE_STATS_SERVICE) as UsageStatsManager
            val midnight = Calendar.getInstance().apply {
                set(Calendar.HOUR_OF_DAY, 0); set(Calendar.MINUTE, 0)
                set(Calendar.SECOND, 0); set(Calendar.MILLISECOND, 0)
            }.timeInMillis
            val now = System.currentTimeMillis()
            val launcher = context.packageManager.resolveActivity(
                Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME), 0,
            )?.activityInfo?.packageName

            val events = usm.queryEvents(midnight, now)
            val e = UsageEvents.Event()
            val perApp = HashMap<String, Long>()
            var current: String? = null
            var since = midnight
            var screenOn = true
            fun close(at: Long) {
                val pkg = current ?: return
                if (pkg != launcher && at > since) perApp[pkg] = (perApp[pkg] ?: 0L) + (at - since)
                current = null
            }
            while (events.hasNextEvent()) {
                events.getNextEvent(e)
                when (e.eventType) {
                    UsageEvents.Event.ACTIVITY_RESUMED -> {
                        close(e.timeStamp)
                        if (screenOn) {
                            current = e.packageName
                            since = e.timeStamp
                        }
                    }
                    UsageEvents.Event.ACTIVITY_PAUSED ->
                        if (e.packageName == current) close(e.timeStamp)
                    UsageEvents.Event.SCREEN_NON_INTERACTIVE -> {
                        close(e.timeStamp)
                        screenOn = false
                    }
                    UsageEvents.Event.SCREEN_INTERACTIVE -> screenOn = true
                }
            }
            close(now)
            return UsageToday(perApp.values.sum(), perApp)
        }
    }
}
