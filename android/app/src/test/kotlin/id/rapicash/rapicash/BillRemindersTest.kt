package id.rapicash.rapicash

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test
import java.util.Calendar

class BillRemindersTest {

    /** Local 10:00 on the given date. */
    private fun at(year: Int, month: Int, day: Int, hour: Int = 10): Long = Calendar.getInstance().apply {
        clear(); set(year, month - 1, day, hour, 0, 0)
    }.timeInMillis

    /** Local date at 09:00, i.e. before that day's 10:00 reminder. */
    private fun morning(year: Int, month: Int, day: Int): Long = at(year, month, day, hour = 9)

    private fun json(vararg bills: String): String = "[" + bills.joinToString(",") + "]"

    private fun bill(id: String, y: Int, m: Int, d: Int, paid: Boolean = false): String {
        val core = """{"id":"$id","label":"GoPayLater","amount":250000,"dueYear":$y,"dueMonth":$m,"dueDay":$d"""
        return if (paid) core + ""","paidAt":"2026-01-01T00:00:00Z"}""" else core + "}"
    }

    @Test
    fun `milestones are 10-00 fourteen seven three and zero days before due`() {
        assertEquals(at(2026, 1, 17), BillReminders.milestoneAt(2026, 1, 31, 14))
        assertEquals(at(2026, 1, 24), BillReminders.milestoneAt(2026, 1, 31, 7))
        assertEquals(at(2026, 1, 28), BillReminders.milestoneAt(2026, 1, 31, 3))
        assertEquals(at(2026, 1, 31), BillReminders.milestoneAt(2026, 1, 31, 0))
    }

    @Test
    fun `milestones cross month and year boundaries`() {
        assertEquals(at(2025, 12, 18), BillReminders.milestoneAt(2026, 1, 1, 14))
        assertEquals(at(2026, 2, 18), BillReminders.milestoneAt(2026, 3, 4, 14))
    }

    @Test
    fun `a due day past the end of the month is clamped`() {
        assertEquals(at(2026, 2, 28), BillReminders.milestoneAt(2026, 2, 31, 0))
        assertEquals(at(2028, 2, 29), BillReminders.milestoneAt(2028, 2, 30, 0))
    }

    @Test
    fun `next milestone is the earliest one still ahead`() {
        val due = BillReminders.unpaid(json(bill("a", 2026, 1, 31))).single()
        // 20 Jan: H-14 (17 Jan) has passed, H-7 (24 Jan) is next.
        assertEquals(at(2026, 1, 24), BillReminders.nextMilestone(due, morning(2026, 1, 20)))
        assertEquals(at(2026, 1, 31), BillReminders.nextMilestone(due, morning(2026, 1, 31)))
    }

    @Test
    fun `no milestone remains once the due day's reminder has passed`() {
        val due = BillReminders.unpaid(json(bill("a", 2026, 1, 31))).single()
        assertNull(BillReminders.nextMilestone(due, at(2026, 1, 31)))
    }

    @Test
    fun `next reminder is the earliest milestone across unpaid bills only`() {
        val stored = json(
            bill("far", 2026, 3, 31),
            bill("near", 2026, 1, 31),
            bill("paid", 2026, 1, 25, paid = true),
        )
        assertEquals(at(2026, 1, 17), BillReminders.nextReminder(stored, morning(2026, 1, 2)))
        assertNull(BillReminders.nextReminder(json(bill("paid", 2026, 1, 25, paid = true)), morning(2026, 1, 2)))
        assertNull(BillReminders.nextReminder(null, morning(2026, 1, 2)))
    }

    @Test
    fun `dueOn lists unpaid bills whose milestone day is that day`() {
        val stored = json(
            bill("h14", 2026, 1, 31),
            bill("h0", 2026, 1, 17),
            bill("none", 2026, 2, 20),
            bill("paid", 2026, 1, 17, paid = true),
        )
        val ids = BillReminders.dueOn(stored, at(2026, 1, 17)).map { it.id }
        assertEquals(listOf("h14", "h0"), ids)
        assertEquals(250000L, BillReminders.dueOn(stored, at(2026, 1, 17)).first().amount)
    }
}
