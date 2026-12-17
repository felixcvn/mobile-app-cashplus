package id.rapicash.rapicash

/**
 * Pure-Kotlin parser: no Android deps, so it is unit-testable on the JVM.
 * Raw notification text never leaves this object.
 */
object TransactionParser {

    const val SOURCE_MYBCA = "mybca_notification"
    const val SOURCE_EMAIL = "email_preview"
    const val SOURCE_MANUAL = "manual"

    /** FR-02: hard allow-list. Anything else is ignored without reading its content. */
    val TRUSTED_PACKAGES = linkedMapOf(
        "com.bca.mybca.omni.android" to SOURCE_MYBCA,
        "com.google.android.gm" to SOURCE_EMAIL,
        "com.microsoft.office.outlook" to SOURCE_EMAIL,
    )

    private val AMOUNT = Regex("""(?:IDR|Rp)\.?\s*([0-9][0-9.,]*)""", RegexOption.IGNORE_CASE)
    private val CATEGORY = Regex("""di\s+kategori\s+([^.\n]+)""", RegexOption.IGNORE_CASE)

    private val INCOME_WORDS = listOf(
        "pemasukan", "dana masuk", "dana diterima", "transfer masuk", "kredit", "uang masuk",
    )
    private val EXPENSE_WORDS = listOf(
        "pengeluaran", "pembayaran", "pembelian", "debit", "transfer keluar", "tarik tunai",
    )

    /** myBCA categories mapped onto RapiCash categories; original kept as sourceCategory. */
    private val CATEGORY_MAP = mapOf(
        "pengeluaran bisnis" to "Bisnis",
        "bisnis" to "Bisnis",
        "makan & minum" to "Makan & Minum",
        "makan dan minum" to "Makan & Minum",
        "food & beverage" to "Makan & Minum",
        "transportasi" to "Transportasi",
        "transport" to "Transportasi",
        "belanja" to "Belanja",
        "shopping" to "Belanja",
        "tagihan" to "Tagihan",
        "kesehatan" to "Kesehatan",
        "hiburan" to "Hiburan",
        "pendidikan" to "Pendidikan",
        "transfer" to "Transfer",
    )

    data class Parsed(
        val amount: Long,
        val type: String,
        val category: String,
        val sourceCategory: String?,
        val confidence: Double,
    )

    fun parse(title: String?, text: String?, packageName: String): Parsed? {
        val source = TRUSTED_PACKAGES[packageName] ?: return null
        val raw = listOfNotNull(title, text).joinToString(" ")
        val haystack = raw.lowercase()
        if (haystack.isBlank()) return null

        // Email previews are noisy: require the bank keyword before touching the amount.
        if (source == SOURCE_EMAIL && !haystack.contains("bca")) return null

        val type = when {
            INCOME_WORDS.any { haystack.contains(it) } -> "income"
            EXPENSE_WORDS.any { haystack.contains(it) } -> "expense"
            else -> return null
        }

        val amount = parseAmount(AMOUNT.find(haystack)?.groupValues?.get(1) ?: return null) ?: return null
        if (amount <= 0L) return null

        val rawCategory = CATEGORY.find(raw)?.groupValues?.get(1)?.trim()
            ?.trimEnd(',', ';', ' ')
            ?.takeIf { it.isNotEmpty() }
        val category = rawCategory?.let { CATEGORY_MAP[it.lowercase()] ?: "Lainnya" } ?: "Lainnya"

        val confidence = when {
            rawCategory != null -> 0.95
            else -> 0.8
        }
        return Parsed(amount, type, category, rawCategory, confidence)
    }

    /**
     * Handles `IDR 20,000.00` -> 20000, `Rp20.000` -> 20000, `Rp 20.000,00` -> 20000.
     * A trailing group of 1-2 digits is a decimal fraction and is dropped (FR-03).
     */
    fun parseAmount(raw: String): Long? {
        val token = raw.trim().trimEnd('.', ',').replace(" ", "")
        if (token.isEmpty()) return null

        val lastSep = token.indexOfLast { it == '.' || it == ',' }
        val digitsAfter = if (lastSep < 0) 0 else token.length - lastSep - 1
        val whole = if (lastSep >= 0 && digitsAfter in 1..2) token.substring(0, lastSep) else token

        val digits = whole.filter { it.isDigit() }
        if (digits.isEmpty()) return null
        return digits.toLongOrNull()
    }

    /** FR-04: 60-second time bucket, no raw text involved. */
    fun timeBucket(epochMillis: Long): Long = epochMillis / 60_000L
}
