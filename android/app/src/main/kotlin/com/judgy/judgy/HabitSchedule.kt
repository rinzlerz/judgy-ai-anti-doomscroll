package com.judgy.judgy

import org.json.JSONObject
import java.util.Calendar

/** One weekly habit, as saved by habits.dart. */
data class Habit(val weekday: Int, val minutes: Int, val name: String) {
    /** "5pm", "7:30pm", like Habit.timeLabel in Dart. */
    val timeLabel: String
        get() {
            val h = minutes / 60
            val m = minutes % 60
            val mm = if (m == 0) "" else ":" + m.toString().padStart(2, '0')
            return "${if (h % 12 == 0) 12 else h % 12}$mm${if (h < 12) "am" else "pm"}"
        }
}

/** [habit] starts at [start]; its reminder is due at [at]. Epoch millis. */
data class Reminder(val habit: Habit, val at: Long, val start: Long)

/** When habit reminders are due. No Android calls, so it can be unit tested. */
object HabitSchedule {
    private const val MINUTE = 60_000L

    /** A reminder this long after its habit started is no use any more. */
    private const val TOO_LATE = 60 * MINUTE

    /** Reads encodeHabits text from habits.dart. Throws if it can't. */
    fun parse(text: String): List<Habit> {
        val data = JSONObject(text)
        require(data.getInt("version") == 1) { "Unknown habits format" }
        val items = data.getJSONArray("habits")
        return (0 until items.length()).map {
            val h = items.getJSONObject(it)
            Habit(h.getInt("day"), h.getInt("minutes"), h.getString("name"))
        }
    }

    /** The first reminder strictly after [after], or null without habits. */
    fun next(habits: List<Habit>, lead: Int, after: Long): Reminder? =
        habits.mapNotNull { next(it, lead, after) }.minByOrNull { it.at }

    /** Reminders due from [from] up to [now] that are still worth showing. */
    fun due(habits: List<Habit>, lead: Int, from: Long, now: Long): List<Reminder> =
        habits.mapNotNull { h ->
            // Older ones would be dropped as too late anyway.
            val since = maxOf(from, now - TOO_LATE - lead * MINUTE)
            next(h, lead, since - 1)?.takeIf { it.at <= now && it.start >= now - TOO_LATE }
        }.sortedBy { it.start }

    /** Walks the local calendar, so clock changes keep "5pm" at 5pm. */
    private fun next(habit: Habit, lead: Int, after: Long): Reminder? {
        // 8 days on: today's may have passed, and the lead reaches back a day.
        for (days in 0..8) {
            val day = Calendar.getInstance().apply {
                timeInMillis = after
                set(Calendar.HOUR_OF_DAY, 12) // Midday exists on every date.
                add(Calendar.DAY_OF_MONTH, days)
            }
            // Calendar counts Sunday as 1; habits count Monday as 1.
            if ((day.get(Calendar.DAY_OF_WEEK) + 5) % 7 + 1 != habit.weekday) continue
            day.set(Calendar.HOUR_OF_DAY, habit.minutes / 60)
            day.set(Calendar.MINUTE, habit.minutes % 60)
            day.set(Calendar.SECOND, 0)
            day.set(Calendar.MILLISECOND, 0)
            val start = day.timeInMillis
            val at = start - lead * MINUTE
            if (at > after) return Reminder(habit, at, start)
        }
        return null
    }
}
