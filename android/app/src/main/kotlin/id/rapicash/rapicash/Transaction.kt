package id.rapicash.rapicash

import org.json.JSONArray
import org.json.JSONObject
import java.security.MessageDigest
import java.time.Instant
import java.util.UUID

data class Transaction(
    val id: String = UUID.randomUUID().toString(),
    val amount: Long,
    val type: String,
    val category: String,
    val sourceCategory: String? = null,
    val merchant: String? = null,
    val occurredAt: Long,
    val source: String,
    val status: String = STATUS_PENDING,
    val confidence: Double = 1.0,
    val fingerprint: String? = null,
    val createdAt: Long = System.currentTimeMillis(),
    val updatedAt: Long = System.currentTimeMillis(),
) {
    fun toJson(): JSONObject = JSONObject().apply {
        put("id", id)
        put("amount", amount)
        put("type", type)
        put("category", category)
        put("sourceCategory", sourceCategory)
        put("merchant", merchant)
        put("occurredAt", Instant.ofEpochMilli(occurredAt).toString())
        put("source", source)
        put("status", status)
        put("confidence", confidence)
        put("fingerprint", fingerprint)
        put("createdAt", Instant.ofEpochMilli(createdAt).toString())
        put("updatedAt", Instant.ofEpochMilli(updatedAt).toString())
    }

    companion object {
        const val STATUS_PENDING = "pending_review"
        const val STATUS_CONFIRMED = "confirmed"
        const val STATUS_DISMISSED = "dismissed"

        fun fromJson(o: JSONObject): Transaction {
            val created = Instant.parse(o.getString("createdAt")).toEpochMilli()
            val updated = o.optString("updatedAt").takeIf { it.isNotEmpty() }
                ?.let { Instant.parse(it).toEpochMilli() } ?: created
            return Transaction(
                id = o.getString("id"),
                amount = o.getLong("amount"),
                type = o.getString("type"),
                category = o.getString("category"),
                sourceCategory = o.optString("sourceCategory").takeIf { it.isNotEmpty() && it != "null" },
                merchant = o.optString("merchant").takeIf { it.isNotEmpty() && it != "null" },
                occurredAt = Instant.parse(o.getString("occurredAt")).toEpochMilli(),
                source = o.getString("source"),
                status = o.getString("status"),
                confidence = o.optDouble("confidence", 1.0),
                fingerprint = o.optString("fingerprint").takeIf { it.isNotEmpty() && it != "null" },
                createdAt = created,
                updatedAt = updated,
            )
        }

        fun parseList(json: String?): List<Transaction> {
            if (json.isNullOrBlank()) return emptyList()
            val arr = JSONArray(json)
            return (0 until arr.length()).mapNotNull { runCatching { fromJson(arr.getJSONObject(it)) }.getOrNull() }
        }

        fun encodeList(list: List<Transaction>): String =
            JSONArray().apply { list.forEach { put(it.toJson()) } }.toString()

        /** FR-04 fingerprint: amount, type, category, source, 60s bucket. */
        fun fingerprint(amount: Long, type: String, category: String, source: String, at: Long): String {
            val input = "$amount|$type|$category|$source|${TransactionParser.timeBucket(at)}"
            val digest = MessageDigest.getInstance("SHA-256").digest(input.toByteArray())
            return digest.joinToString("") { "%02x".format(it) }
        }
    }
}
