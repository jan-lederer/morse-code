package studio.dit.dit_morse

import java.util.Calendar
import java.util.Locale
import org.json.JSONObject

/** The goal state last published by the app, valid for the day it was written. */
internal data class GoalSnapshot(
    val day: String = "",
    val weekStart: String = "",
    val lastMetDay: String = "",
    val count: Int = 0,
    val goal: Int = 20,
    val streak: Int = 0,
    val week: String = EMPTY_WEEK,
    val weeklyGoal: Int = 5,
    val language: String = "en",
) {
    val progress: Float get() = (count.toFloat() / goal).coerceIn(0f, 1f)
    val reached: Boolean get() = count >= goal
    val weekDays: Int get() = week.count { it == '1' }

    /**
     * What is still true at [now]: answers count for one day, a streak survives
     * until a whole day was missed, and the week restarts on Monday.
     */
    fun at(now: Calendar): GoalSnapshot {
        val today = dayKey(now)
        val yesterday = dayKey(now.shifted(-1))
        val monday = dayKey(now.shifted(-weekdayIndex(now)))
        return copy(
            day = today,
            weekStart = monday,
            count = if (day == today) count else 0,
            streak = if (lastMetDay == today || lastMetDay == yesterday) streak else 0,
            week = if (weekStart == monday) week else EMPTY_WEEK,
        )
    }

    companion object {
        const val EMPTY_WEEK = "0000000"

        fun parse(json: String?): GoalSnapshot = try {
            val data = JSONObject(json ?: "{}")
            val fallback = GoalSnapshot()
            GoalSnapshot(
                day = data.optString("day"),
                weekStart = data.optString("weekStart"),
                lastMetDay = data.optString("lastMetDay"),
                count = data.optInt("count").coerceAtLeast(0),
                goal = data.optInt("goal", fallback.goal).coerceAtLeast(1),
                streak = data.optInt("streak").coerceAtLeast(0),
                week = data.optString("week").takeIf { it.length == 7 } ?: EMPTY_WEEK,
                weeklyGoal = data.optInt("weeklyGoal", fallback.weeklyGoal).coerceAtLeast(1),
                language = data.optString("language", fallback.language),
            )
        } catch (_: org.json.JSONException) {
            GoalSnapshot()
        }

        /** Monday is 0. */
        fun weekdayIndex(day: Calendar): Int = (day.get(Calendar.DAY_OF_WEEK) + 5) % 7

        fun dayKey(day: Calendar): String = String.format(
            Locale.ROOT, "%04d-%02d-%02d",
            day.get(Calendar.YEAR), day.get(Calendar.MONTH) + 1, day.get(Calendar.DAY_OF_MONTH),
        )

        private fun Calendar.shifted(days: Int): Calendar =
            (clone() as Calendar).apply { add(Calendar.DAY_OF_MONTH, days) }
    }
}
