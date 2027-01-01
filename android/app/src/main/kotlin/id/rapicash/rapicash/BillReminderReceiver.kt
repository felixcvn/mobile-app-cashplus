package id.rapicash.rapicash

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/** Fires the 10:00 bill reminder, then books the next milestone. */
class BillReminderReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent) {
        val now = System.currentTimeMillis()
        // Book the next reminder first so a failure below never leaves the
        // user without a next alarm. "+1 min" skips milestones at or before now.
        BillReminders.schedule(context, now = now + 60_000L)
        BillNotifier.show(context)
    }
}
