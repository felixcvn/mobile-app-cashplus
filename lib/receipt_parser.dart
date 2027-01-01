import 'models.dart';

/// Structured draft extracted on-device from receipt OCR text.
/// Only these fields leave the scanner; raw OCR text is never persisted.
class ReceiptDraft {
  const ReceiptDraft({
    this.amount,
    this.merchant,
    this.date,
    this.category = 'Lainnya',
  });

  final int? amount;
  final String? merchant;
  final DateTime? date;
  final String category;
}

const _merchantKeywords = <String, List<String>>{
  'Makan & Minum': [
    'resto',
    'restaurant',
    'cafe',
    'kopi',
    'coffee',
    'warung',
    'bakmi',
    'mie',
    'ayam',
    'kfc',
    'mcd',
    'mcdonald',
    'starbucks',
    'janji jiwa',
    'kenangan',
    'gofood',
    'grabfood',
    'shopeefood',
    'bakso',
    'sate',
    'nasi',
    'martabak',
    'donat',
    'bakery',
    'pizza',
    'burger',
    'minuman',
    'boba',
    'es teh',
  ],
  'Transportasi': [
    'grab',
    'gojek',
    'goride',
    'gocar',
    'taxi',
    'bluebird',
    'pertamina',
    'spbu',
    'shell',
    'parkir',
    'tol',
    'e-toll',
    'etoll',
    'kai',
    'commuter',
    'transjakarta',
    'bensin',
    'bajaj',
    'ojek',
  ],
  'Belanja': [
    'indomaret',
    'alfamart',
    'alfamidi',
    'superindo',
    'hypermart',
    'transmart',
    'ramayana',
    'matahari',
    'shopee',
    'tokopedia',
    'lazada',
    'blibli',
    'uniqlo',
    'h&m',
    'ikea',
    'ace hardware',
    'informa',
    'miniso',
  ],
  'Tagihan': [
    'pln',
    'listrik',
    'telkom',
    'indihome',
    'pulsa',
    'token',
    'bpjs',
    'pdam',
    'first media',
    'biznet',
    'myrepublic',
    'air minum',
    'internet',
  ],
  'Kesehatan': [
    'apotek',
    'pharmacy',
    'k24',
    'guardian',
    'watsons',
    'klinik',
    'rumah sakit',
    'dokter',
    'dental',
    'lab',
    'puskesmas',
    'vitamin',
  ],
  'Hiburan': [
    'bioskop',
    'cinema',
    'xxi',
    'cgv',
    'cinepolis',
    'netflix',
    'spotify',
    'game',
    'karaoke',
    'konser',
    'tiket',
  ],
  'Pendidikan': [
    'sekolah',
    'universitas',
    'kampus',
    'kursus',
    'buku',
    'gramedia',
    'udemy',
    'course',
    'pelatihan',
    'les',
  ],
  'Bisnis': [
    'atk',
    'printing',
    'percetakan',
    'fotokopi',
    'kantor',
    'office',
    'katering',
  ],
};

/// Parses OCR text from an Indonesian receipt into a draft transaction.
ReceiptDraft parseReceiptText(String text, {DateTime? now}) {
  final lines = text
      .split(RegExp(r'\r?\n'))
      .map((l) => l.replaceAll(RegExp(r'\s+'), ' ').trim())
      .where((l) => l.isNotEmpty)
      .toList();
  if (lines.isEmpty) return const ReceiptDraft();

  final amount = _extractTotal(lines) ?? _extractLargestAmount(lines);
  final merchant = _extractMerchant(lines);
  final date = _extractDate(text, now ?? DateTime.now());
  final category = _guessCategory('${merchant ?? ''}\n$text');
  return ReceiptDraft(
    amount: amount,
    merchant: merchant,
    date: date,
    category: category,
  );
}

final _moneyToken = RegExp(
  r'(?:rp\.?|idr)?\s*(\d[\d.,]*)',
  caseSensitive: false,
);

// Removed unused.

int? _extractTotal(List<String> lines) {
  // Prefer the most explicit total line, searching from the bottom up because
  // receipts put GRAND TOTAL near the end.
  const priorities = [
    'grand total',
    'total bayar',
    'jumlah bayar',
    'total belanja',
    'total',
    'jumlah',
  ];
  for (final keyword in priorities) {
    for (final line in lines.reversed) {
      final lower = line.toLowerCase();
      if (!lower.contains(keyword)) continue;
      if (keyword == 'total' && lower.contains('subtotal')) continue;
      final amounts = _amountsIn(line).where((a) => a >= 100).toList();
      if (amounts.isEmpty) continue;
      final max = amounts.reduce((a, b) => a > b ? a : b);
      if (max > 0) return max;
    }
  }
  return null;
}

int? _extractLargestAmount(List<String> lines) {
  int? best;
  for (final line in lines) {
    if (_looksLikeDateLine(line)) continue;
    for (final a in _amountsIn(line)) {
      if (a < 100) continue;
      if (best == null || a > best) best = a;
    }
  }
  return best;
}

List<int> _amountsIn(String line) {
  final out = <int>[];
  for (final m in _moneyToken.allMatches(line)) {
    final token = m.group(0) ?? '';
    final raw = m.group(1) ?? '';
    // Ignore plain small integers like item counts ("2 x", "3 item").
    final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length < 3 && !token.toLowerCase().contains('rp')) continue;
    final value = _parseMoney(raw);
    if (value != null) out.add(value);
  }
  return out;
}

int? _parseMoney(String raw) {
  var s = raw.replaceAll(RegExp(r'[^0-9.,]'), '');
  if (s.isEmpty) return null;
  // Drop decimal cents (e.g. ",00" / ".00"); Indonesian receipts use 0-2 decimals.
  final decimal = RegExp(r'[.,](\d{1,2})$').firstMatch(s);
  if (decimal != null) s = s.substring(0, decimal.start);
  s = s.replaceAll(RegExp(r'[.,]'), '');
  if (s.isEmpty) return null;
  return int.tryParse(s);
}

bool _looksLikeDateLine(String line) =>
    RegExp(r'\d{1,2}[/\-.]\d{1,2}[/\-.]\d{2,4}').hasMatch(line);

String? _extractMerchant(List<String> lines) {
  const skip = [
    'jl.',
    'jl ',
    'jalan',
    'telp',
    'telpon',
    'phone',
    'npwp',
    'struk',
    'nota',
    'kasir',
    'tanggal',
    'tgl',
    'invoice',
    'receipt',
    'total',
    'subtotal',
    'tunai',
    'cash',
    'kembali',
    'change',
    'bayar',
    'qty',
    'item',
    'terima kasih',
    'thank',
    'selamat datang',
    'welcome',
    'jam',
    'no.',
    'table',
    'meja',
  ];
  for (final line in lines.take(10)) {
    final lower = line.toLowerCase();
    if (_looksLikeDateLine(line)) continue;
    if (RegExp(r'^[0-9\s.,:/+\-]+$').hasMatch(line)) continue;
    if (RegExp(r'\b(rp|idr)\b').hasMatch(lower)) continue;
    if (skip.any((s) => lower.startsWith(s) || lower.contains(s))) continue;
    final letters = RegExp(r'[a-zA-Z]').allMatches(line).length;
    if (letters < 3) continue;
    final cleaned = line.replaceAll(RegExp(r'\s+'), ' ').trim();
    return cleaned.length > 40 ? cleaned.substring(0, 40).trim() : cleaned;
  }
  return null;
}

const _idMonths = <String, int>{
  'jan': 1,
  'januari': 1,
  'feb': 2,
  'februari': 2,
  'mar': 3,
  'maret': 3,
  'apr': 4,
  'april': 4,
  'mei': 5,
  'may': 5,
  'jun': 6,
  'juni': 6,
  'jul': 7,
  'juli': 7,
  'agu': 8,
  'agt': 8,
  'agus': 8,
  'agustus': 8,
  'aug': 8,
  'sep': 9,
  'sept': 9,
  'september': 9,
  'okt': 10,
  'oct': 10,
  'oktober': 10,
  'nov': 11,
  'nop': 11,
  'november': 11,
  'des': 12,
  'dec': 12,
  'desember': 12,
};

DateTime? _extractDate(String text, DateTime now) {
  // Numeric dd/mm/yyyy, dd-mm-yy, dd.mm.yyyy
  final numeric = RegExp(
    r'(\d{1,2})[/\-.](\d{1,2})[/\-.](\d{2,4})',
  ).allMatches(text);
  for (final m in numeric) {
    var a = int.parse(m.group(1)!);
    var b = int.parse(m.group(2)!);
    var y = int.parse(m.group(3)!);
    if (y < 100) y += 2000;
    if (y < 2000 || y > 2100) continue;
    // Prefer dd/mm/yyyy; fall back to mm/dd if first > 12.
    var day = a, month = b;
    if (month > 12 && day <= 12) {
      day = b;
      month = a;
    }
    if (month < 1 || month > 12 || day < 1 || day > 31) continue;
    final d = DateTime(y, month, day);
    if (d.month != month || d.day != day) continue;
    if (d.isAfter(now.add(const Duration(days: 1)))) return null;
    return d;
  }
  // Textual date: 17 Des 2026 / 17 December 2026
  final textual = RegExp(
    r'(\d{1,2})\s+([A-Za-z]{3,9})\s+(\d{2,4})',
  ).allMatches(text);
  for (final m in textual) {
    final day = int.parse(m.group(1)!);
    final month = _idMonths[m.group(2)!.toLowerCase()];
    var y = int.parse(m.group(3)!);
    if (month == null) continue;
    if (y < 100) y += 2000;
    if (y < 2000 || y > 2100) continue;
    final d = DateTime(y, month, day);
    if (d.month != month || d.day != day) continue;
    if (d.isAfter(now.add(const Duration(days: 1)))) return null;
    return d;
  }
  return null;
}

String _guessCategory(String text) {
  final lower = text.toLowerCase();
  for (final entry in _merchantKeywords.entries) {
    for (final keyword in entry.value) {
      // Whole-word match so "INDOMIE" does not trigger "mie".
      if (RegExp(
        '(?<![a-z0-9])${RegExp.escape(keyword)}(?![a-z0-9])',
      ).hasMatch(lower)) {
        return entry.key;
      }
    }
  }
  return 'Lainnya';
}

/// Exposes category guess for the UI/tests without duplicating keywords.
String receiptCategoryFor(String text) => _guessCategory(text);

/// Ensures the guessed category is one of the app's known categories.
String normalizeCategory(String category) =>
    kCategories.contains(category) ? category : 'Lainnya';
