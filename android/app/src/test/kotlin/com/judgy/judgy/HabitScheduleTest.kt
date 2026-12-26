package com.judgy.judgy

import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertThrows
import org.junit.Before
import org.junit.Test
import java.text.SimpleDateFormat
import java.util.Locale
import java.util.TimeZone

class HabitScheduleTest {
    private val zone = TimeZone.getDefault()

    @Before fun setZone() = TimeZone.setDefault(TimeZone.getTimeZone("Asia/Manila"))
    @After fun restoreZone() = TimeZone.setDefault(zone)

    private fun format() = SimpleDateFormat("EEE yyyy-MM-dd HH:mm", Locale.US)
    private fun at(text: String) = format().parse(text)!!.time
    private fun text(r: Reminder?) = r?.let { format().format(it.at) }

    private val chest = Habit(2, 17 * 60, "Chest Day")
    private val toast = Habit(2, 20 * 60, "Toastmaster")
    private val laundry = Habit(4, 19 * 60 + 30, "Laundry")
    private val week = listOf(toast, laundry, chest)

    @Test fun `later today`() =
        assertEquals("Tue 2026-12-22 16:45", text(HabitSchedule.next(week, 15, at("Tue 2026-12-22 09:00"))))

    @Test fun `already passed or due this instant means next week`() {
        val one = listOf(chest)
        assertEquals("Tue 2026-12-29 16:45", text(HabitSchedule.next(one, 15, at("Tue 2026-12-22 18:00"))))
        assertEquals("Tue 2026-12-29 16:45", text(HabitSchedule.next(one, 15, at("Tue 2026-12-22 16:45"))))
        assertEquals("Tue 2026-12-29 16:45", text(HabitSchedule.next(one, 15, at("Tue 2026-12-22 16:50"))))
        assertEquals("Tue 2026-12-22 17:00", text(HabitSchedule.next(one, 0, at("Tue 2026-12-22 16:50"))))
    }

    @Test fun `the lead can cross midnight, also from Monday back to Sunday`() {
        val monday = listOf(Habit(1, 10, "Sleep"))
        assertEquals("Sun 2026-12-27 23:55", text(HabitSchedule.next(monday, 15, at("Sun 2026-12-27 20:00"))))
        assertEquals("Sun 2027-01-03 23:55", text(HabitSchedule.next(monday, 15, at("Sun 2026-12-27 23:55"))))
        assertEquals("Sun 2027-01-03 23:10", text(HabitSchedule.next(monday, 60, at("Mon 2026-12-28 00:05"))))
    }

    @Test fun `the alarm follows adds, edits, removals and the setting`() {
        val now = at("Tue 2026-12-22 09:00")
        assertNull(HabitSchedule.next(emptyList(), 15, now))
        assertEquals("Thu 2026-12-24 19:15", text(HabitSchedule.next(listOf(laundry), 15, now)))
        assertEquals("Tue 2026-12-22 16:45", text(HabitSchedule.next(listOf(laundry, chest), 15, now)))
        assertEquals("Tue 2026-12-22 17:45", text(HabitSchedule.next(listOf(laundry, chest.copy(minutes = 1080)), 15, now)))
        assertEquals("Tue 2026-12-22 16:00", text(HabitSchedule.next(week, 60, now)))
    }

    @Test fun `a week of alarms shows each habit exactly once`() {
        var next = HabitSchedule.next(week, 15, at("Mon 2026-12-21 00:00"))!!.at
        val shown = mutableListOf<String>()
        while (next < at("Mon 2026-12-28 00:00")) {
            val now = next + 3_000 // Alarms arrive a little after they are due.
            shown += HabitSchedule.due(week, 15, next, now).map { it.habit.name }
            next = HabitSchedule.next(week, 15, now)!!.at
        }
        assertEquals(listOf("Chest Day", "Toastmaster", "Laundry"), shown)
    }

    @Test fun `after the phone was off only reminders still useful are shown`() {
        val from = at("Tue 2026-12-22 16:45")
        fun shown(now: String) = HabitSchedule.due(week, 15, from, at(now)).map { it.habit.name }
        assertEquals(listOf("Chest Day"), shown("Tue 2026-12-22 16:55"))
        assertEquals(listOf("Toastmaster"), shown("Tue 2026-12-22 19:50"))
        assertEquals(emptyList<String>(), shown("Sat 2027-01-16 12:00"))
    }

    @Test fun `same time habits are both due`() {
        val both = listOf(chest, chest.copy(name = "Call mum"))
        val t = at("Tue 2026-12-22 16:45")
        assertEquals(2, HabitSchedule.due(both, 15, t, t).size)
    }

    @Test fun `5pm stays 5pm in another zone and over a clock change`() {
        TimeZone.setDefault(TimeZone.getTimeZone("America/New_York"))
        // Clocks go forward on Sunday 2027-03-14.
        val sunday = listOf(Habit(7, 17 * 60, "Run"))
        assertEquals("Sun 2027-03-14 16:45", text(HabitSchedule.next(sunday, 15, at("Sat 2027-03-13 20:00"))))
        assertEquals("Sun 2027-03-21 16:45", text(HabitSchedule.next(sunday, 15, at("Sun 2027-03-14 16:45"))))
    }

    /** The same text is checked against encodeHabits in habits_test.dart. */
    @Test fun `reads what the Habits tab saves`() {
        val saved = """{"version":1,"habits":[{"day":2,"minutes":1020,"name":"Chest Day"}]}"""
        assertEquals(listOf(chest), HabitSchedule.parse(saved))
        assertThrows(Exception::class.java) { HabitSchedule.parse("not json") }
        assertThrows(Exception::class.java) { HabitSchedule.parse("""{"version":2,"habits":[]}""") }
    }

    @Test fun `time labels`() {
        assertEquals("5pm", chest.timeLabel)
        assertEquals("7:30pm", laundry.timeLabel)
        assertEquals("12:05am", Habit(1, 5, "").timeLabel)
        assertEquals("12pm", Habit(1, 720, "").timeLabel)
    }
}
