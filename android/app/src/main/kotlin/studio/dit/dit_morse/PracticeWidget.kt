package studio.dit.dit_morse

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Paint
import android.os.Build
import android.os.Bundle
import android.util.SizeF
import android.view.View
import android.widget.RemoteViews
import java.util.Calendar
import java.util.Locale

/** Home screen widget with today's goal, the streak and, when there is room, the week. */
class PracticeWidget : AppWidgetProvider() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            ACTION_NEW_DAY, Intent.ACTION_TIMEZONE_CHANGED, Intent.ACTION_TIME_CHANGED -> refresh(context)
            else -> super.onReceive(context, intent)
        }
    }

    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        render(context, manager, ids)
        scheduleNewDay(context)
    }

    override fun onAppWidgetOptionsChanged(context: Context, manager: AppWidgetManager, id: Int, options: Bundle) =
        render(context, manager, intArrayOf(id))

    override fun onDisabled(context: Context) {
        context.getSystemService(AlarmManager::class.java).cancel(newDayIntent(context))
    }

    companion object {
        const val ACTION_PRACTICE = "studio.dit.dit_morse.PRACTICE"
        private const val ACTION_NEW_DAY = "studio.dit.dit_morse.NEW_DAY"
        private const val PREFERENCES = "dit"
        private const val KEY = "widget"

        // Legible on both the light and the dark widget background, because a
        // bitmap does not follow a theme change until the next update.
        private const val RING_COLOR = 0xFFD27C00.toInt()
        private const val RING_DONE_COLOR = 0xFF648D78.toInt()
        private const val RING_TRACK_COLOR = 0x40808FA5
        private val DAY_VIEWS = intArrayOf(
            R.id.widget_day_0, R.id.widget_day_1, R.id.widget_day_2, R.id.widget_day_3,
            R.id.widget_day_4, R.id.widget_day_5, R.id.widget_day_6,
        )

        internal enum class Shape(val layout: Int, val width: Float, val height: Float) {
            COMPACT(R.layout.widget_compact, 100f, 40f),
            SQUARE(R.layout.widget_square, 100f, 100f),
            TALL(R.layout.widget_square, 100f, 210f),
            WIDE(R.layout.widget_wide, 230f, 100f);

            companion object {
                fun forSize(width: Int, height: Int): Shape =
                    entries.lastOrNull { width >= it.width && height >= it.height } ?: COMPACT
            }
        }

        /** Stores the state published by the app and redraws every placed widget. */
        fun publish(context: Context, json: String) {
            context.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE).edit().putString(KEY, json).apply()
            refresh(context)
        }

        private fun refresh(context: Context) {
            val manager = AppWidgetManager.getInstance(context) ?: return
            val ids = manager.getAppWidgetIds(ComponentName(context, PracticeWidget::class.java))
            if (ids.isEmpty()) return
            render(context, manager, ids)
            scheduleNewDay(context)
        }

        private fun render(context: Context, manager: AppWidgetManager, ids: IntArray) {
            val saved = context.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE).getString(KEY, null)
            val now = Calendar.getInstance()
            val snapshot = GoalSnapshot.parse(saved).at(now)
            if (Build.VERSION.SDK_INT >= 31) {
                // The launcher picks the best fit itself, also while resizing.
                val views = RemoteViews(Shape.entries.associate {
                    SizeF(it.width, it.height) to views(context, snapshot, it, now)
                })
                ids.forEach { manager.updateAppWidget(it, views) }
                return
            }
            for (id in ids) {
                val options = manager.getAppWidgetOptions(id)
                val landscape = context.resources.configuration.orientation == Configuration.ORIENTATION_LANDSCAPE
                val width = options.getInt(
                    if (landscape) AppWidgetManager.OPTION_APPWIDGET_MAX_WIDTH
                    else AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 110,
                )
                val height = options.getInt(
                    if (landscape) AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT
                    else AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT, 110,
                )
                manager.updateAppWidget(id, views(context, snapshot, Shape.forSize(width, height), now))
            }
        }

        internal fun views(context: Context, state: GoalSnapshot, shape: Shape, now: Calendar): RemoteViews {
            val text = localized(context, state.language).resources
            val streak = text.getQuantityString(R.plurals.widget_streak, state.streak, state.streak)
            val today = text.getString(R.string.widget_today, state.count, state.goal)
            return RemoteViews(context.packageName, shape.layout).apply {
                setOnClickPendingIntent(android.R.id.background, practiceIntent(context))
                setContentDescription(
                    android.R.id.background,
                    "${text.getString(R.string.widget_daily_goal)}: $today. $streak.",
                )
                setImageViewResource(
                    R.id.widget_flame,
                    if (state.streak > 0) R.drawable.widget_flame else R.drawable.widget_flame_idle,
                )
                if (shape == Shape.COMPACT) {
                    setTextViewText(R.id.widget_streak, state.streak.toString())
                    setTextViewText(R.id.widget_count, "${state.count}/${state.goal}")
                    return@apply
                }
                setTextViewText(R.id.widget_streak, streak)
                setTextViewText(R.id.widget_count, state.count.toString())
                setTextViewText(R.id.widget_goal, text.getString(R.string.widget_of, state.goal))
                setImageViewBitmap(R.id.widget_ring, ring(state))
                if (shape == Shape.SQUARE) {
                    setViewVisibility(R.id.widget_week, View.GONE)
                    return@apply
                }
                setViewVisibility(R.id.widget_week, View.VISIBLE)
                val todayIndex = GoalSnapshot.weekdayIndex(now)
                DAY_VIEWS.forEachIndexed { index, view ->
                    setImageViewResource(
                        view,
                        when {
                            state.week[index] == '1' -> R.drawable.widget_day_met
                            index == todayIndex -> R.drawable.widget_day_today
                            else -> R.drawable.widget_day_open
                        },
                    )
                }
                if (shape == Shape.WIDE) {
                    setTextViewText(R.id.widget_title, text.getString(R.string.widget_daily_goal))
                    setTextViewText(
                        R.id.widget_week_text,
                        text.getString(R.string.widget_goal_days, state.weekDays, state.weeklyGoal),
                    )
                }
            }
        }

        private fun ring(state: GoalSnapshot): Bitmap {
            val size = 288
            val stroke = 28f
            val bitmap = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
            val canvas = Canvas(bitmap)
            val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                style = Paint.Style.STROKE
                strokeWidth = stroke
                strokeCap = Paint.Cap.ROUND
                color = RING_TRACK_COLOR
            }
            canvas.drawCircle(size / 2f, size / 2f, (size - stroke) / 2f, paint)
            if (state.progress > 0f) {
                paint.color = if (state.reached) RING_DONE_COLOR else RING_COLOR
                val edge = stroke / 2f
                canvas.drawArc(edge, edge, size - edge, size - edge, -90f, 360f * state.progress, false, paint)
            }
            return bitmap
        }

        /** The language is chosen inside the app, not by the system. */
        private fun localized(context: Context, language: String): Context =
            context.createConfigurationContext(
                Configuration(context.resources.configuration).apply { setLocale(Locale.forLanguageTag(language)) },
            )

        private fun practiceIntent(context: Context): PendingIntent = PendingIntent.getActivity(
            context, 0,
            Intent(context, MainActivity::class.java)
                .setAction(ACTION_PRACTICE)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        private fun newDayIntent(context: Context): PendingIntent = PendingIntent.getBroadcast(
            context, 0,
            Intent(context, PracticeWidget::class.java).setAction(ACTION_NEW_DAY),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        /** Inexact and non-waking: the widget only has to be right once the screen is on. */
        private fun scheduleNewDay(context: Context) {
            val midnight = Calendar.getInstance().apply {
                add(Calendar.DAY_OF_MONTH, 1)
                set(Calendar.HOUR_OF_DAY, 0)
                set(Calendar.MINUTE, 0)
                set(Calendar.SECOND, 1)
                set(Calendar.MILLISECOND, 0)
            }
            context.getSystemService(AlarmManager::class.java)
                .set(AlarmManager.RTC, midnight.timeInMillis, newDayIntent(context))
        }
    }
}
