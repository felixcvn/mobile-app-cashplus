import 'dart:convert';
import 'dart:math';

const kCategories = <String>[
  'Makan & Minum',
  'Transportasi',
  'Belanja',
  'Tagihan',
  'Kesehatan',
  'Hiburan',
  'Pendidikan',
  'Bisnis',
  'Transfer',
  'Lainnya',
];

/// Platforms suggested when adding an installment bill; any name is allowed.
const kBillPlatforms = <String>[
  'GoPayLater',
  'ShopeePinjam',
  'SPayLater',
  'Kredivo',
  'Akulaku',
  'Atome',
  'TikTok PayLater',
  'YUP',
  'Kartu Kredit',
];

/// One installment/pay-later bill the user wants to track. Due dates are a
/// calendar day, clamped to the last day of shorter months.
class Bill {
  const Bill({
    required this.id,
    required this.label,
    required this.amount,
    required this.dueYear,
    required this.dueMonth,
    required this.dueDay,
    this.note,
    this.paidAt,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String label;
  final int amount;
  final int dueYear;
  final int dueMonth;
  final int dueDay;
  final String? note;
  final DateTime? paidAt;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get isPaid => paidAt != null;

  /// Date-only local midnight, so comparisons never depend on time of day.
  DateTime get dueDate =>
      DateTime(dueYear, dueMonth, clampDay(dueYear, dueMonth, dueDay));

  factory Bill.fromJson(Map<String, dynamic> j) {
    final created = DateTime.parse(j['createdAt'] as String).toLocal();
    final updatedRaw = j['updatedAt'] as String?;
    final note = j['note'] as String?;
    return Bill(
      id: j['id'] as String,
      label: j['label'] as String,
      amount: (j['amount'] as num).toInt(),
      dueYear: j['dueYear'] as int,
      dueMonth: j['dueMonth'] as int,
      dueDay: j['dueDay'] as int,
      note: note == null || note.trim().isEmpty ? null : note,
      paidAt: j['paidAt'] == null
          ? null
          : DateTime.parse(j['paidAt'] as String).toLocal(),
      createdAt: created,
      updatedAt: updatedRaw == null
          ? created
          : DateTime.parse(updatedRaw).toLocal(),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'label': label,
    'amount': amount,
    'dueYear': dueYear,
    'dueMonth': dueMonth,
    'dueDay': dueDay,
    'note': note,
    'paidAt': paidAt?.toUtc().toIso8601String(),
    'createdAt': createdAt.toUtc().toIso8601String(),
    'updatedAt': updatedAt.toUtc().toIso8601String(),
  };

  Bill copyWith({
    String? label,
    int? amount,
    int? dueYear,
    int? dueMonth,
    int? dueDay,
    String? note,
    DateTime? paidAt,
    bool clearPaid = false,
    DateTime? updatedAt,
  }) => Bill(
    id: id,
    label: label ?? this.label,
    amount: amount ?? this.amount,
    dueYear: dueYear ?? this.dueYear,
    dueMonth: dueMonth ?? this.dueMonth,
    dueDay: dueDay ?? this.dueDay,
    note: note ?? this.note,
    paidAt: clearPaid ? null : (paidAt ?? this.paidAt),
    createdAt: createdAt,
    updatedAt: updatedAt ?? DateTime.now(),
  );
}

/// Last valid day-of-month for [day], e.g. the 31st becomes the 28th/29th in February.
int clampDay(int year, int month, int day) {
  final last = DateTime(year, month + 1, 0).day;
  return day > last ? last : day;
}

/// Whole days from [today] until the due date; negative when overdue.
int daysUntilDue(Bill bill, DateTime today) {
  final t = DateTime(today.year, today.month, today.day);
  final d = bill.dueDate;
  return DateTime(d.year, d.month, d.day).difference(t).inDays;
}

enum DueStatus { overdue, today, upcoming }

DueStatus dueStatus(Bill bill, DateTime today) {
  final d = daysUntilDue(bill, today);
  if (d < 0) return DueStatus.overdue;
  if (d == 0) return DueStatus.today;
  return DueStatus.upcoming;
}

String dueLabel(Bill bill, DateTime today) => switch (dueStatus(bill, today)) {
  DueStatus.overdue => 'Terlambat ${-daysUntilDue(bill, today)} hari',
  DueStatus.today => 'Jatuh tempo hari ini',
  DueStatus.upcoming => '${daysUntilDue(bill, today)} hari lagi',
};

enum TxType { expense, income }

enum TxStatus { pendingReview, confirmed, dismissed }

enum TxSource { mybcaNotification, emailPreview, manual }

TxType _typeFrom(String v) => v == 'income' ? TxType.income : TxType.expense;
String typeKey(TxType t) => t.name;

TxStatus _statusFrom(String v) => switch (v) {
  'confirmed' => TxStatus.confirmed,
  'dismissed' => TxStatus.dismissed,
  _ => TxStatus.pendingReview,
};

TxSource _sourceFrom(String v) => switch (v) {
  'email_preview' => TxSource.emailPreview,
  'manual' => TxSource.manual,
  _ => TxSource.mybcaNotification,
};

String sourceKey(TxSource s) => switch (s) {
  TxSource.mybcaNotification => 'mybca_notification',
  TxSource.emailPreview => 'email_preview',
  TxSource.manual => 'manual',
};

class Transaction {
  final String id;
  final int amount;
  final TxType type;
  final String category;
  final String? sourceCategory;
  final String? merchant;
  final DateTime occurredAt;
  final TxSource source;
  final TxStatus status;
  final double confidence;
  final String? fingerprint;
  final DateTime createdAt;
  final DateTime updatedAt;

  const Transaction({
    required this.id,
    required this.amount,
    required this.type,
    required this.category,
    this.sourceCategory,
    this.merchant,
    required this.occurredAt,
    required this.source,
    required this.status,
    required this.confidence,
    this.fingerprint,
    required this.createdAt,
    DateTime? updatedAt,
  }) : updatedAt = updatedAt ?? createdAt;

  factory Transaction.fromJson(Map<String, dynamic> j) {
    final created = DateTime.parse(j['createdAt'] as String).toLocal();
    final updatedRaw = j['updatedAt'] as String?;
    return Transaction(
      id: j['id'] as String,
      amount: (j['amount'] as num).toInt(),
      type: _typeFrom(j['type'] as String),
      category: j['category'] as String? ?? 'Lainnya',
      sourceCategory: j['sourceCategory'] as String?,
      merchant: (j['merchant'] as String?)?.trim().isNotEmpty == true
          ? j['merchant'] as String
          : null,
      occurredAt: DateTime.parse(j['occurredAt'] as String).toLocal(),
      source: _sourceFrom(j['source'] as String),
      status: _statusFrom(j['status'] as String),
      confidence: (j['confidence'] as num?)?.toDouble() ?? 1.0,
      fingerprint: j['fingerprint'] as String?,
      createdAt: created,
      updatedAt: updatedRaw == null
          ? created
          : DateTime.parse(updatedRaw).toLocal(),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'amount': amount,
    'type': typeKey(type),
    'category': category,
    'sourceCategory': sourceCategory,
    'merchant': merchant,
    'occurredAt': occurredAt.toUtc().toIso8601String(),
    'source': sourceKey(source),
    'status': switch (status) {
      TxStatus.pendingReview => 'pending_review',
      TxStatus.confirmed => 'confirmed',
      TxStatus.dismissed => 'dismissed',
    },
    'confidence': confidence,
    'fingerprint': fingerprint,
    'createdAt': createdAt.toUtc().toIso8601String(),
    'updatedAt': updatedAt.toUtc().toIso8601String(),
  };

  Transaction copyWith({
    int? amount,
    TxType? type,
    String? category,
    String? sourceCategory,
    String? merchant,
    DateTime? occurredAt,
    TxStatus? status,
    DateTime? updatedAt,
  }) => Transaction(
    id: id,
    amount: amount ?? this.amount,
    type: type ?? this.type,
    category: category ?? this.category,
    sourceCategory: sourceCategory ?? this.sourceCategory,
    merchant: merchant ?? this.merchant,
    occurredAt: occurredAt ?? this.occurredAt,
    source: source,
    status: status ?? this.status,
    confidence: confidence,
    fingerprint: fingerprint,
    createdAt: createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );

  String get sourceLabel => switch (source) {
    TxSource.mybcaNotification => 'Notifikasi myBCA',
    TxSource.emailPreview => 'Preview email',
    TxSource.manual => 'Manual',
  };
}

/// PRD §8: dismissed drafts expire after 30 days.
const kDismissedTtl = Duration(days: 30);

bool isExpiredDismissed(Transaction tx, DateTime now) =>
    tx.status == TxStatus.dismissed &&
    tx.updatedAt.isBefore(now.subtract(kDismissedTtl));

/// Parses the raw JSON string returned by the native channel.
List<Transaction> decodeTransactions(String raw) {
  final list = jsonDecode(raw) as List<dynamic>;
  return list
      .map((e) => Transaction.fromJson(e as Map<String, dynamic>))
      .toList();
}

/// Bills are stored and synced as one JSON document: a single account edits
/// the list, so last-write-wins on the whole document is enough.
List<Bill> decodeBills(String? raw) {
  if (raw == null || raw.trim().isEmpty) return const [];
  final list = jsonDecode(raw) as List<dynamic>;
  return list.map((e) => Bill.fromJson(e as Map<String, dynamic>)).toList();
}

String encodeBills(List<Bill> bills) =>
    jsonEncode(bills.map((b) => b.toJson()).toList());

String newId() =>
    '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}-${Random().nextInt(0x7fffffff).toRadixString(36)}';

String rupiah(int amount, {bool withSign = false}) {
  final negative = amount < 0;
  final digits = amount.abs().toString();
  final buf = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buf.write('.');
    buf.write(digits[i]);
  }
  final sign = negative ? '-' : (withSign && amount > 0 ? '+' : '');
  return '${sign}Rp$buf';
}

const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'Mei',
  'Jun',
  'Jul',
  'Agu',
  'Sep',
  'Okt',
  'Nov',
  'Des',
];
const _days = ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu'];

String formatDate(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';
String formatDayName(DateTime d) => _days[d.weekday - 1];
String formatTime(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

bool sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;
bool sameMonth(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month;

int totalExpense(Iterable<Transaction> txs) => txs
    .where((t) => t.type == TxType.expense)
    .fold(0, (sum, t) => sum + t.amount);

/// Expense totals per category, largest first.
Map<String, int> expenseByCategory(Iterable<Transaction> txs) {
  final map = <String, int>{};
  for (final t in txs.where((t) => t.type == TxType.expense)) {
    map[t.category] = (map[t.category] ?? 0) + t.amount;
  }
  final entries = map.entries.toList()
    ..sort((a, b) => b.value.compareTo(a.value));
  return Map.fromEntries(entries);
}
