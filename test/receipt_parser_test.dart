import 'package:flutter_test/flutter_test.dart';
import 'package:rapicash/receipt_parser.dart';

void main() {
  final now = DateTime(2026, 12, 17, 12);

  test('parses Indomaret receipt total, merchant, date, category', () {
    const text = '''
INDOMARET SUDIRMAN
JL. JEND SUDIRMAN NO 1
TGL 17/12/2026 14:30
KASIR: RINA
INDOMIE GORENG   2   7.000
AIR MINERAL 600ML   1   4.000
SUBTOTAL 11.000
TOTAL 11.000
TUNAI 20.000
KEMBALI 9.000
''';
    final draft = parseReceiptText(text, now: now);
    expect(draft.amount, 11000);
    expect(draft.merchant, 'INDOMARET SUDIRMAN');
    expect(draft.category, 'Belanja');
    expect(draft.date, DateTime(2026, 12, 17));
  });

  test('parses restaurant receipt with GRAND TOTAL and Rupiah decimals', () {
    const text = '''
WARUNG BAKSO PAK KUMIS
17 Des 2026
Bakso urat 2x   Rp 50.000,00
Es teh 2x   Rp 10.000,00
GRAND TOTAL   Rp 60.000,00
''';
    final draft = parseReceiptText(text, now: now);
    expect(draft.amount, 60000);
    expect(draft.merchant, 'WARUNG BAKSO PAK KUMIS');
    expect(draft.category, 'Makan & Minum');
    expect(draft.date, DateTime(2026, 12, 17));
  });

  test('parses IDR comma-decimal format and falls back to largest amount', () {
    const text = '''
ALFAMART
IDR 20,000.00
IDR 35,500.00
''';
    final draft = parseReceiptText(text, now: now);
    expect(draft.amount, 35500);
    expect(draft.category, 'Belanja');
  });

  test('extracts total bayar keyword and dd-mm-yy date', () {
    const text = '''
SPBU PERTAMINA
Tanggal 05-01-26
Pertalite
TOTAL BAYAR 25.000
''';
    final draft = parseReceiptText(text, now: now);
    expect(draft.amount, 25000);
    expect(draft.category, 'Transportasi');
    expect(draft.date, DateTime(2026, 1, 5));
  });

  test('returns empty draft for blank text', () {
    final draft = parseReceiptText('   ', now: now);
    expect(draft.amount, isNull);
    expect(draft.merchant, isNull);
    expect(draft.category, 'Lainnya');
  });

  test('category fallback and normalization', () {
    expect(receiptCategoryFor('TOKO SERBA ADA'), 'Lainnya');
    expect(normalizeCategory('Belanja'), 'Belanja');
    expect(normalizeCategory('Unknown'), 'Lainnya');
  });
}
