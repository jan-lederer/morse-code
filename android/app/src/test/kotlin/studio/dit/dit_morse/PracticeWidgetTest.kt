package studio.dit.dit_morse

import android.app.Application
import android.graphics.Bitmap
import android.graphics.Canvas
import android.view.View
import android.view.View.MeasureSpec
import android.view.ViewGroup
import android.widget.FrameLayout
import android.widget.TextView
import java.io.File
import java.util.Calendar
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode
import studio.dit.dit_morse.PracticeWidget.Companion.Shape

@RunWith(RobolectricTestRunner::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
@Config(sdk = [34], application = Application::class)
class PracticeWidgetTest {
    // Wednesday, 23 December 2026.
    private fun day(date: Int) = Calendar.getInstance().apply { clear(); set(2026, Calendar.DECEMBER, date, 9, 0) }
    private val saved = GoalSnapshot(
        day = "2026-12-23", weekStart = "2026-12-21", lastMetDay = "2026-12-22",
        count = 12, goal = 20, streak = 5, week = "1100000", weeklyGoal = 5,
    )

    @Test fun `same day keeps everything`() = assertEquals(saved, saved.at(day(23)))

    @Test fun `next day resets the count and ends an unmet streak`() {
        val next = saved.at(day(24))
        assertEquals(0, next.count)
        assertEquals(0, next.streak)
        assertEquals(2, next.weekDays)
    }

    @Test fun `streak survives the day after a reached goal`() {
        val met = saved.copy(lastMetDay = "2026-12-23", streak = 6)
        assertEquals(6, met.at(day(24)).streak)
        assertEquals(0, met.at(day(25)).streak)
    }

    @Test fun `new week starts empty on Monday`() {
        assertEquals(2, saved.at(day(27)).weekDays)
        assertEquals(0, saved.at(day(28)).weekDays)
    }

    @Test fun `parses published state and tolerates damage`() {
        val json = """{"day":"2026-12-23","weekStart":"2026-12-21","lastMetDay":"2026-12-22","count":12,
            "goal":20,"streak":5,"week":"1100000","weeklyGoal":5,"language":"en"}"""
        assertEquals(saved, GoalSnapshot.parse(json))
        assertEquals(GoalSnapshot(), GoalSnapshot.parse(null))
        assertEquals(GoalSnapshot(), GoalSnapshot.parse("{broken"))
        assertEquals(1, GoalSnapshot.parse("""{"goal":0}""").goal)
    }

    @Test fun `size decides the layout`() {
        assertEquals(Shape.COMPACT, Shape.forSize(150, 60))
        assertEquals(Shape.SQUARE, Shape.forSize(110, 110))
        assertEquals(Shape.TALL, Shape.forSize(150, 260))
        assertEquals(Shape.WIDE, Shape.forSize(320, 180))
    }

    @Test fun `light widgets fit every size`() = renderAll("light")

    @Test @Config(qualifiers = "night") fun `dark widgets fit every size`() = renderAll("dark")

    private fun renderAll(theme: String) {
        val done = saved.copy(count = 124, streak = 128, week = "1110000", language = "de")
        for ((name, state) in listOf("progress" to saved, "done" to done, "empty" to GoalSnapshot(language = "fr"))) {
            render("$theme-$name-2x2-small", state, Shape.SQUARE, 110, 110)
            render("$theme-$name-2x2", state, Shape.SQUARE, 160, 180)
            render("$theme-$name-2x1", state, Shape.COMPACT, 110, 48)
            render("$theme-$name-2x3", state, Shape.TALL, 160, 270)
            render("$theme-$name-4x2", state, Shape.WIDE, 330, 160)
            render("$theme-$name-4x2-small", state, Shape.WIDE, 250, 110)
        }
    }

    private fun render(name: String, state: GoalSnapshot, shape: Shape, width: Int, height: Int) {
        val context = RuntimeEnvironment.getApplication()
        val scale = 3
        context.resources.displayMetrics.apply { density = scale.toFloat(); scaledDensity = density; densityDpi = 160 * scale }
        val parent = FrameLayout(context)
        val view = PracticeWidget.views(context, state, shape, day(23)).apply(context, parent)
        view.measure(
            MeasureSpec.makeMeasureSpec(width * scale, MeasureSpec.EXACTLY),
            MeasureSpec.makeMeasureSpec(height * scale, MeasureSpec.EXACTLY),
        )
        view.layout(0, 0, width * scale, height * scale)
        assertTrue(name, view.contentDescription.contains("${state.count}"))
        assertInside(name, view as ViewGroup)
        val bitmap = Bitmap.createBitmap(width * scale, height * scale, Bitmap.Config.ARGB_8888)
        view.draw(Canvas(bitmap))
        val output = File("../../build/widget-previews/$name.png").apply { parentFile!!.mkdirs() }
        output.outputStream().use { bitmap.compress(Bitmap.CompressFormat.PNG, 100, it) }
    }

    /** No text may be cut off or pushed outside its parent. */
    private fun assertInside(name: String, group: ViewGroup) {
        for (i in 0 until group.childCount) {
            val child = group.getChildAt(i)
            if (child.visibility != View.VISIBLE) continue
            val label = "$name: ${(child as? TextView)?.text ?: child.javaClass.simpleName}"
            assertTrue(label, child.left >= 0 && child.top >= 0)
            assertTrue(label, child.right <= group.width && child.bottom <= group.height)
            if (child is TextView && child.text.isNotEmpty()) {
                assertTrue(label, child.height >= child.layout.height)
                assertFalse(label, child.layout.getEllipsisCount(0) > 0)
            }
            if (child is ViewGroup) assertInside(name, child)
        }
    }
}
