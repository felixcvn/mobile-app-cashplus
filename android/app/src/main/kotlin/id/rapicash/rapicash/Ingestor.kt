package id.rapicash.rapicash

import android.content.Context
import android.util.Log

/** Single ingest path shared by the listener service and (debug builds) the test hook. */
object Ingestor {
    private const val TAG = "RapiCash"

    /** Returns true when a new draft was stored. Raw title/text are dropped on return. */
    fun ingest(context: Context, packageName: String, title: String?, text: String?, postTime: Long): Boolean {
        val source = TransactionParser.TRUSTED_PACKAGES[packageName] ?: return false
        val parsed = TransactionParser.parse(title, text, packageName) ?: run {
            Log.d(TAG, "parse_result=no_match source=$source")
            return false
        }
        val occurredAt = if (postTime > 0) postTime else System.currentTimeMillis()
        val tx = Transaction(
            amount = parsed.amount,
            type = parsed.type,
            category = parsed.category,
            sourceCategory = parsed.sourceCategory,
            occurredAt = occurredAt,
            source = source,
            confidence = parsed.confidence,
            fingerprint = Transaction.fingerprint(
                parsed.amount, parsed.type, parsed.category, source, occurredAt,
            ),
        )
        val inserted = TransactionStore.insertIfNew(context.applicationContext, tx)
        Log.d(TAG, "parse_result=${if (inserted) "draft_created" else "duplicate"} source=$source")
        if (inserted) {
            MainActivity.notifyDraftChanged()
            ReviewNotifier.show(context)
        }
        return inserted
    }
}
