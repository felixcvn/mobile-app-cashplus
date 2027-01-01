package id.rapicash.rapicash

import android.content.Context
import android.content.SharedPreferences
import androidx.security.crypto.EncryptedSharedPreferences
import androidx.security.crypto.MasterKey
import org.json.JSONObject

/**
 * Encrypted local store. Only structured records are ever written here:
 * no raw notification title/text, ever (PRD §8).
 */
object TransactionStore {

    private const val FILE = "rapicash_store"
    private const val KEY_TX = "transactions"
    private const val KEY_BILLS = "bills"
    private const val KEY_TOMBSTONES = "tombstones"
    private const val KEY_OWNER = "owner_uid"
    private const val KEY_ONBOARDED = "onboarded"
    private const val KEY_THEME = "theme_mode"
    private const val MAX_PENDING = 200
    private const val DISMISSED_TTL_MS = 30L * 24 * 60 * 60 * 1000

    @Volatile private var prefs: SharedPreferences? = null

    private fun prefs(context: Context): SharedPreferences =
        prefs ?: synchronized(this) {
            prefs ?: run {
                val key = MasterKey.Builder(context.applicationContext)
                    .setKeyScheme(MasterKey.KeyScheme.AES256_GCM)
                    .build()
                EncryptedSharedPreferences.create(
                    context.applicationContext,
                    FILE,
                    key,
                    EncryptedSharedPreferences.PrefKeyEncryptionScheme.AES256_SIV,
                    EncryptedSharedPreferences.PrefValueEncryptionScheme.AES256_GCM,
                ).also { prefs = it }
            }
        }

    @Synchronized
    fun all(context: Context): List<Transaction> {
        val list = Transaction.parseList(prefs(context).getString(KEY_TX, null))
        return purge(list)
    }

    @Synchronized
    private fun purge(list: List<Transaction>): List<Transaction> {
        val cutoff = System.currentTimeMillis() - DISMISSED_TTL_MS
        return list.filter { it.status != Transaction.STATUS_DISMISSED || it.updatedAt > cutoff }
    }

    @Synchronized
    fun save(context: Context, list: List<Transaction>) {
        prefs(context).edit().putString(KEY_TX, Transaction.encodeList(purge(list))).apply()
    }

    /** FR-04 + FR-05: insert only when the fingerprint is unseen and the pending cap allows it. */
    @Synchronized
    fun insertIfNew(context: Context, tx: Transaction): Boolean {
        val list = all(context).toMutableList()
        if (tx.fingerprint != null && list.any { it.fingerprint == tx.fingerprint }) return false
        val pendings = list.filter { it.status == Transaction.STATUS_PENDING }
        if (tx.status == Transaction.STATUS_PENDING && pendings.size >= MAX_PENDING) {
            // PRD §8: cap the review queue. Drop the oldest draft to make room.
            val oldest = pendings.minByOrNull { it.createdAt } ?: return false
            list.remove(oldest)
        }
        list.add(tx)
        save(context, list)
        return true
    }

    @Synchronized
    fun upsert(context: Context, tx: Transaction) {
        val list = all(context).toMutableList()
        val idx = list.indexOfFirst { it.id == tx.id }
        if (idx >= 0) list[idx] = tx.copy(updatedAt = System.currentTimeMillis()) else list.add(tx)
        save(context, list)
    }

    /** Records a tombstone so a deletion syncs to other devices instead of resurrecting. */
    @Synchronized
    fun remove(context: Context, id: String) {
        val list = all(context)
        val existing = list.firstOrNull { it.id == id } ?: return
        val tombstones = tombstones(context).toMutableMap()
        tombstones[id] = maxOf(System.currentTimeMillis(), existing.updatedAt)
        prefs(context).edit()
            .putString(KEY_TX, Transaction.encodeList(purge(list.filterNot { it.id == id })))
            .putString(KEY_TOMBSTONES, JSONObject(tombstones).toString())
            .apply()
    }

    @Synchronized
    fun tombstones(context: Context): Map<String, Long> {
        val raw = prefs(context).getString(KEY_TOMBSTONES, null) ?: return emptyMap()
        val obj = runCatching { JSONObject(raw) }.getOrNull() ?: return emptyMap()
        val out = mutableMapOf<String, Long>()
        for (key in obj.keys()) out[key] = obj.optLong(key, 0L)
        return out
    }

    /**
     * Cloud-merged snapshot, applied last-write-wins per id against the current
     * store. Safe if a local edit/delete/insert happens while the network sync
     * is in flight: a strictly newer local record is never overwritten.
     */
    @Synchronized
    fun replaceAll(context: Context, incoming: List<Transaction>, incomingTombstones: Map<String, Long>) {
        val curTx = all(context).associateByTo(mutableMapOf()) { it.id }
        val curDel = tombstones(context).toMutableMap()
        for (id in curDel.keys.toList()) {
            val tx = curTx[id] ?: continue
            if (curDel.getValue(id) >= tx.updatedAt) curTx.remove(id) else curDel.remove(id)
        }
        val inTx = incoming.associateByTo(mutableMapOf()) { it.id }
        val inDel = incomingTombstones.toMutableMap()
        for (id in inDel.keys.toList()) {
            val tx = inTx[id] ?: continue
            if (inDel.getValue(id) >= tx.updatedAt) inTx.remove(id) else inDel.remove(id)
        }

        val ids = HashSet<String>().apply {
            addAll(curTx.keys); addAll(curDel.keys); addAll(inTx.keys); addAll(inDel.keys)
        }
        val outTx = mutableListOf<Transaction>()
        val outDel = mutableMapOf<String, Long>()
        for (id in ids) {
            val curAt = curTx[id]?.updatedAt ?: curDel[id] ?: Long.MIN_VALUE
            val inAt = inTx[id]?.updatedAt ?: inDel[id] ?: Long.MIN_VALUE
            if (inAt > curAt || (inAt == curAt && inAt != Long.MIN_VALUE && inDel.containsKey(id))) {
                inTx[id]?.let { outTx.add(it) } ?: inDel[id]?.let { outDel[id] = it }
            } else if (curAt > Long.MIN_VALUE) {
                curTx[id]?.let { outTx.add(it) } ?: curDel[id]?.let { outDel[id] = it }
            }
        }
        prefs(context).edit()
            .putString(KEY_TX, Transaction.encodeList(purge(outTx)))
            .putString(KEY_TOMBSTONES, JSONObject(outDel).toString())
            .apply()
    }

    @Synchronized
    fun clearTombstones(context: Context, ids: Collection<String>) {
        if (ids.isEmpty()) return
        val tombstones = tombstones(context).toMutableMap()
        var changed = false
        for (id in ids) changed = tombstones.remove(id) != null || changed
        if (changed) prefs(context).edit().putString(KEY_TOMBSTONES, JSONObject(tombstones).toString()).apply()
    }

    /**
     * Local cache belongs to one account. A fresh/unowned cache is claimed by
     * the first signed-in account; a cache owned by someone else is wiped so
     * one user's data can never be uploaded into another user's cloud.
     */
    @Synchronized
    fun ensureOwner(context: Context, uid: String): Boolean {
        val p = prefs(context)
        val current = p.getString(KEY_OWNER, null)
        if (current == uid) return false
        val switched = current != null
        val editor = p.edit()
        if (switched) {
            editor.remove(KEY_TX).remove(KEY_TOMBSTONES).remove(KEY_BILLS)
            BillReminders.cancel(context)
        }
        editor.putString(KEY_OWNER, uid).apply()
        return switched
    }

    /** One JSON document holding every tracked installment bill. */
    fun bills(context: Context): String? = prefs(context).getString(KEY_BILLS, null)

    fun saveBills(context: Context, json: String) {
        prefs(context).edit().putString(KEY_BILLS, json).apply()
        BillReminders.schedule(context)
    }

    @Synchronized
    fun clearOwner(context: Context) {
        prefs(context).edit().remove(KEY_OWNER).apply()
    }

    /** "light", "dark" or "system"; device default is "system". */
    fun theme(context: Context): String = prefs(context).getString(KEY_THEME, "system") ?: "system"

    fun setTheme(context: Context, mode: String) {
        val safe = if (mode == "light" || mode == "dark") mode else "system"
        prefs(context).edit().putString(KEY_THEME, safe).apply()
    }

    fun isOnboarded(context: Context): Boolean = prefs(context).getBoolean(KEY_ONBOARDED, false)

    fun setOnboarded(context: Context) {
        prefs(context).edit().putBoolean(KEY_ONBOARDED, true).apply()
    }

    /** Clears the synced ledger but keeps onboarding/owner flags. */
    @Synchronized
    fun clearUserData(context: Context) {
        prefs(context).edit().remove(KEY_TX).remove(KEY_TOMBSTONES).remove(KEY_BILLS).apply()
        BillReminders.cancel(context)
    }

    /** Settings → wipe everything: ledger, drafts, owner, flags. */
    fun wipe(context: Context) {
        prefs(context).edit().clear().apply()
    }
}
