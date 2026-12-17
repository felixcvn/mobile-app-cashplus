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
      updatedAt: updatedRaw == null ? created : DateTime.parse(updatedRaw).toLocal(),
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
  }) =>
      Transaction(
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
    tx.status == TxStatus.dismissed && tx.updatedAt.isBefore(now.subtract(kDismissedTtl));

/// Parses the raw JSON string returned by the native channel.
List<Transaction> decodeTransactions(String raw) {
  final list = jsonDecode(raw) as List<dynamic>;
  return list
      .map((e) => Transaction.fromJson(e as Map<String, dynamic>))
      .toList();
}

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
  'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
  'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
];
const _days = [
  'Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu',
];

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
