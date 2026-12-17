package id.rapicash.rapicash

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class TransactionParserTest {

    private val mybca = "com.bca.mybca.omni.android"

    @Test
    fun `parses the PRD example`() {
        val p = TransactionParser.parse(
            "Catatan Finansial",
            "Pengeluaran sebesar IDR 20,000.00 di kategori Pengeluaran Bisnis.",
            mybca,
        )!!
        assertEquals(20000L, p.amount)
        assertEquals("expense", p.type)
        assertEquals("Bisnis", p.category)
        assertEquals("Pengeluaran Bisnis", p.sourceCategory)
        assertEquals(0.95, p.confidence, 0.0001)
    }

    @Test
    fun `parses various rupiah formats`() {
        assertEquals(20000L, TransactionParser.parseAmount("20,000.00"))
        assertEquals(20000L, TransactionParser.parseAmount("20.000"))
        assertEquals(20000L, TransactionParser.parseAmount("20.000,00"))
        assertEquals(1234567L, TransactionParser.parseAmount("1,234,567.00"))
        assertEquals(1234567L, TransactionParser.parseAmount("1.234.567"))
        assertEquals(20000L, TransactionParser.parseAmount("20,000"))
        assertEquals(5000L, TransactionParser.parseAmount("5000"))
        assertNull(TransactionParser.parseAmount(""))
        assertNull(TransactionParser.parseAmount("abc"))
    }

    @Test
    fun `recognises income`() {
        val p = TransactionParser.parse(
            "Catatan Finansial",
            "Dana masuk sebesar Rp1.000.000 di kategori Transfer",
            mybca,
        )!!
        assertEquals(1000000L, p.amount)
        assertEquals("income", p.type)
        assertEquals("Transfer", p.category)
    }

    @Test
    fun `rejects notification without amount`() {
        assertNull(
            TransactionParser.parse("Catatan Finansial", "Pengeluaran di kategori Bisnis", mybca),
        )
    }

    @Test
    fun `rejects notification without transaction direction`() {
        assertNull(
            TransactionParser.parse("Info", "Saldo Anda Rp20.000", mybca),
        )
    }

    @Test
    fun `ignores untrusted packages`() {
        assertNull(
            TransactionParser.parse(
                "Bank",
                "Pengeluaran sebesar Rp20.000 di kategori Bisnis",
                "com.example.fake",
            ),
        )
    }

    @Test
    fun `email preview needs BCA keyword`() {
        val gmail = "com.google.android.gm"
        assertNull(
            TransactionParser.parse("Promo", "Pengeluaran sebesar Rp20.000", gmail),
        )
        val ok = TransactionParser.parse(
            "BCA",
            "Pengeluaran sebesar Rp20.000 di kategori Belanja",
            gmail,
        )!!
        assertEquals(20000L, ok.amount)
    }

    @Test
    fun `fingerprint is stable inside the same minute`() {
        val a = Transaction.fingerprint(20000, "expense", "Bisnis", "mybca_notification", 60_000)
        val b = Transaction.fingerprint(20000, "expense", "Bisnis", "mybca_notification", 119_999)
        assertEquals(a, b)
    }
}
