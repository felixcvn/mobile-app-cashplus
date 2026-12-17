package id.rapicash.rapicash

import android.app.Notification
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification

/**
 * Background capture. Package allow-list is checked before any notification
 * content is read; raw title/text are dropped once Ingestor returns.
 */
class RapiCashListenerService : NotificationListenerService() {

    override fun onNotificationPosted(sbn: StatusBarNotification?) {
        val n = sbn ?: return
        if (!TransactionParser.TRUSTED_PACKAGES.containsKey(n.packageName)) return

        val extras = n.notification?.extras ?: return
        val title = extras.getCharSequence(Notification.EXTRA_TITLE)?.toString()
        val text = extras.getCharSequence(Notification.EXTRA_TEXT)?.toString()
            ?: extras.getCharSequence(Notification.EXTRA_BIG_TEXT)?.toString()

        Ingestor.ingest(applicationContext, n.packageName, title, text, n.postTime)
    }
}
