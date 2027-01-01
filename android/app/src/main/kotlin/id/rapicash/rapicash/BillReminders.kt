package id.rapicash.rapicash

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import org.json.JSONArray
import java.util.Calendar

/**
 * Schedules a reminder at 10:00 local time on the H-14 / H-7 / H-3 / H-0 day
 * of every unpaid bill. Uses AlarmManager (no extra plugin), so the alarm
 * survives a killed app and, via [BillBootReceiver], a reboot.
 *
 * Milestones already in the past are skipped: a bill due tomorrow only reminds
 * at H-0. The alarm always targets the earliest upcoming milestone over all
 * bills, so a single PendingIntent covers everything.
 */
object BillReminders {

    /** Local hour at which every reminder fires. */
    const val HOUR = 10

    /** Days before the due date that trigger a reminder, furthest first. */
    val OFFSETS = intArrayOf(14, 7, 3, 0)

    /** Minimal read of the bills JSON: only what the reminder needs. */
    data class Due(
        val id: String,
        val label: String,
        val amount: Long,
        val year: Int,
        val month: Int,
        val day: Int,
    )

    /** Parses the stored bills JSON, keeping only unpaid bills. */
    fun unpaid(json: String?): List<Due> {
        if (json.isNullOrBlank()) return emptyList()
        val arr = runCatching { JSONArray(json) }.getOrNull() ?: return emptyList()
        return (0 until arr.length()).mapNotNull { i ->
            val o = arr.optJSONObject(i) ?: return@mapNotNull null
            if (!o.isNull("paidAt")) return@mapNotNull null
            Due(
                id = o.optString("id"),
                label = o.optString("label"),
                amount = o.optLong("amount", 0L),
                year = o.optInt("dueYear", 1970),
                month = o.optInt("dueMonth", 1),
                day = o.optInt("dueDay", 1),
            )
        }
    }

    /**
     * 10:00 local time on the due date (clamped for short months) minus
     * [offset] days.
     */
    fun milestoneAt(year: Int, month: Int, day: Int, offset: Int): Long {
        // [month] is 1-based (as stored); Calendar.set is 0-based.
        val last = Calendar.getInstance().apply { clear(); set(year, month - 1, 1, HOUR, 0, 0) }
            .getActualMaximum(Calendar.DAY_OF_MONTH)
        val due = Calendar.getInstance().apply {
            clear()
            set(year, month - 1, day.coerceIn(1, last), HOUR, 0, 0)
        }
        due.add(Calendar.DAY_OF_YEAR, -offset)
        return due.timeInMillis
    }

    /** First milestone strictly after [now] (OFFSETS is furthest-first), or null when all have passed. */
    fun nextMilestone(due: Due, now: Long): Long? =
        OFFSETS.map { milestoneAt(due.year, due.month, due.day, it) }.firstOrNull { it > now }

    /** Earliest upcoming milestone over all unpaid bills, or null when there is none. */
    fun nextReminder(json: String?, now: Long): Long? =
        unpaid(json).mapNotNull { nextMilestone(it, now) }.minOrNull()

    /** (Re)books the next reminder, or cancels it when nothing is upcoming. */
    fun schedule(context: Context, now: Long = System.currentTimeMillis()) {
        val am = context.getSystemService(AlarmManager::class.java)
        val pi = pendingIntent(context)
        val at = nextReminder(TransactionStore.bills(context), now) ?: run {
            am.cancel(pi)
            return
        }
        // Inexact on purpose: exact alarms need a special user-granted permission.
        am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi)
    }

    fun cancel(context: Context) {
        context.getSystemService(AlarmManager::class.java).cancel(pendingIntent(context))
    }

    /** Unpaid bills whose H-day is the calendar day containing [now]. */
    fun dueOn(json: String?, now: Long): List<Due> {
        val day = Calendar.getInstance().apply {
            timeInMillis = now
            set(Calendar.HOUR_OF_DAY, 0); set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 0); set(Calendar.MILLISECOND, 0)
        }.timeInMillis
        return unpaid(json).filter { d ->
            OFFSETS.any { startOfDay(milestoneAt(d.year, d.month, d.day, it)) == day }
        }
    }

    private fun startOfDay(t: Long): Long = Calendar.getInstance().apply {
        timeInMillis = t
        set(Calendar.HOUR_OF_DAY, 0); set(Calendar.MINUTE, 0)
        set(Calendar.SECOND, 0); set(Calendar.MILLISECOND, 0)
    }.timeInMillis

    private fun pendingIntent(context: Context): PendingIntent {
        val intent = Intent(context, BillReminderReceiver::class.java)
        return PendingIntent.getBroadcast(
            context,
            0,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }
}
