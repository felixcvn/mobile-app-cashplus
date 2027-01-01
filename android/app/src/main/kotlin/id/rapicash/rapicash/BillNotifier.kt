package id.rapicash.rapicash

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import java.text.NumberFormat
import java.util.Calendar
import java.util.Locale

/** Cash+ own notification for bills reaching an H-14 / H-7 / H-3 / H-0 day. */
object BillNotifier {

    const val CHANNEL_ID = "cashplus_bills"
    private const val NOTIFICATION_ID = 1002
    private val ID = Locale("id", "ID")

    /** Shows the reminder for bills whose milestone day is today; no-op without permission. */
    fun show(context: Context) {
        if (Build.VERSION.SDK_INT >= 33 &&
            context.checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
        ) return
        val bills = BillReminders.dueOn(TransactionStore.bills(context), System.currentTimeMillis())
        if (bills.isEmpty()) return
        createChannel(context)

        val title: String
        val text: String
        if (bills.size == 1) {
            val b = bills.first()
            val days = BillReminders.OFFSETS.first { offset ->
                isToday(BillReminders.milestoneAt(b.year, b.month, b.day, offset))
            }
            title = "${b.label}: ${when (days) {
                0 -> "jatuh tempo hari ini"
                1 -> "jatuh tempo besok"
                else -> "jatuh tempo $days hari lagi"
            }}"
            text = "Nominal ${rupiah(b.amount)}. Buka Cash+ untuk menandai lunas."
        } else {
            title = "${bills.size} tagihan perlu dibayar"
            text = "Total ${rupiah(bills.sumOf { it.amount })}. Buka Cash+ untuk melihat rincian."
        }

        val pendingIntent = PendingIntent.getActivity(
            context,
            NOTIFICATION_ID,
            Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP
            },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val notification = NotificationCompat.Builder(context, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_notification)
            .setContentTitle(title)
            .setContentText(text)
            .setStyle(NotificationCompat.BigTextStyle().bigText(text))
            .setPriority(NotificationCompat.PRIORITY_DEFAULT)
            .setContentIntent(pendingIntent)
            .setAutoCancel(true)
            .build()
        try {
            NotificationManagerCompat.from(context).notify(NOTIFICATION_ID, notification)
        } catch (_: SecurityException) {
            // Permission may be revoked between the check and notify; stay silent.
        }
    }

    private fun isToday(t: Long): Boolean {
        val a = Calendar.getInstance().apply { timeInMillis = t }
        val b = Calendar.getInstance()
        return a.get(Calendar.YEAR) == b.get(Calendar.YEAR) &&
            a.get(Calendar.DAY_OF_YEAR) == b.get(Calendar.DAY_OF_YEAR)
    }

    private fun rupiah(n: Long): String = NumberFormat.getNumberInstance(ID).format(n)

    private fun createChannel(context: Context) {
        if (Build.VERSION.SDK_INT < 26) return
        val channel = NotificationChannel(
            CHANNEL_ID,
            "Pengingat tagihan",
            NotificationManager.IMPORTANCE_DEFAULT,
        ).apply {
            description = "Pengingat H-14, H-7, H-3, dan H-0 sebelum tagihan jatuh tempo"
        }
        context.getSystemService(NotificationManager::class.java).createNotificationChannel(channel)
    }
}
