import com.thuphuc.tpenglishglance.GlanceCore
import org.json.JSONObject
import org.junit.Assert.*
import org.junit.Test
import java.io.File

class GlanceCoreTest {
    @Test fun khopGoldenCuaDart() {
        val f = generateSequence(File("").absoluteFile) { it.parentFile }
            .map { File(it, "test/golden.json") }.first { it.exists() }
        val a = JSONObject(f.readText()).getJSONArray("orders")
        assertTrue(a.length() > 0)
        for (i in 0 until a.length()) {
            val o = a.getJSONObject(i)
            val want = o.getJSONArray("order").let { x -> List(x.length()) { x.getInt(it) } }
            assertEquals(want, GlanceCore.order(o.getInt("n"), o.getInt("seed"), o.getInt("round")).toList())
        }
    }

    @Test fun gioDem() {
        assertTrue(GlanceCore.inQuiet(true, 1320, 360, 1320))
        assertTrue(GlanceCore.inQuiet(true, 1320, 360, 0))
        assertFalse(GlanceCore.inQuiet(true, 1320, 360, 360))
        assertFalse(GlanceCore.inQuiet(false, 1320, 360, 0))
        assertFalse(GlanceCore.inQuiet(true, 60, 60, 60))
        assertTrue(GlanceCore.inQuiet(true, 720, 780, 779))
    }
}
