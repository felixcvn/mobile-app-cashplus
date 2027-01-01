import 'package:flutter_test/flutter_test.dart';
import 'package:rapicash/insights.dart';
import 'package:rapicash/models.dart';

Transaction _tx({
  String id = 't',
  int amount = 10000,
  TxType type = TxType.expense,
  String category = 'Makan & Minum',
  String? merchant,
  TxStatus status = TxStatus.confirmed,
  DateTime? at,
}) => Transaction(
  id: id,
  amount: amount,
  type: type,
  category: category,
  merchant: merchant,
  occurredAt: at ?? DateTime(2026, 12, 10),
  source: TxSource.manual,
  status: status,
  confidence: 1,
  createdAt: at ?? DateTime(2026, 12, 10),
);

void main() {
  final start = DateTime(2026, 12, 1);
  final end = DateTime(2026, 12, 10);

  test('empty range yields empty insight', () {
    final out = buildMoneyInsights(const [], start: start, end: end);
    expect(out, hasLength(1));
    expect(out.single.kind, InsightKind.empty);
  });

  test('surplus, top category, average, largest', () {
    final out = buildMoneyInsights(
      [
        _tx(
          id: 'a',
          amount: 30000,
          category: 'Makan & Minum',
          merchant: 'Warung',
          at: DateTime(2026, 12, 2),
        ),
        _tx(
          id: 'b',
          amount: 10000,
          category: 'Transportasi',
          at: DateTime(2026, 12, 3),
        ),
        _tx(
          id: 'c',
          amount: 100000,
          type: TxType.income,
          category: 'Transfer',
          at: DateTime(2026, 12, 4),
        ),
        _tx(
          id: 'd',
          amount: 99999,
          status: TxStatus.pendingReview,
          at: DateTime(2026, 12, 4),
        ),
        _tx(id: 'e', amount: 50000, at: DateTime(2026, 11, 30)),
      ],
      start: start,
      end: end,
    );

    expect(out.first.kind, InsightKind.balance);
    expect(out.first.title, contains('Surplus'));
    expect(
      out.any(
        (i) =>
            i.kind == InsightKind.category && i.title.contains('Makan & Minum'),
      ),
      isTrue,
    );
    final avg = out.firstWhere((i) => i.kind == InsightKind.average);
    expect(avg.title, contains('Rp4.000/hari'));
    expect(avg.detail, contains('Rp120.000'));
    final largest = out.firstWhere((i) => i.kind == InsightKind.largest);
    expect(largest.title, contains('Rp30.000'));
    expect(largest.detail, contains('Warung'));
  });

  test('deficit and rising trend vs previous equal period', () {
    final out = buildMoneyInsights(
      [
        _tx(id: 'prev', amount: 10000, at: DateTime(2026, 11, 25)),
        _tx(id: 'now', amount: 20000, at: DateTime(2026, 12, 5)),
      ],
      start: start,
      end: end,
    );

    expect(out.first.title, contains('Defisit'));
    final trend = out.firstWhere((i) => i.kind == InsightKind.trend);
    expect(trend.title, contains('Naik 100%'));
    expect(trend.detail, contains('Rp10.000'));
  });

  test('falling trend', () {
    final out = buildMoneyInsights(
      [
        _tx(id: 'prev', amount: 40000, at: DateTime(2026, 11, 25)),
        _tx(id: 'now', amount: 20000, at: DateTime(2026, 12, 5)),
      ],
      start: start,
      end: end,
    );
    final trend = out.firstWhere((i) => i.kind == InsightKind.trend);
    expect(trend.title, contains('Turun 50%'));
  });

  test('income only produces no category or largest', () {
    final out = buildMoneyInsights(
      [
        _tx(
          id: 'i',
          amount: 50000,
          type: TxType.income,
          at: DateTime(2026, 12, 2),
        ),
      ],
      start: start,
      end: end,
    );
    expect(out.any((i) => i.kind == InsightKind.category), isFalse);
    expect(out.any((i) => i.kind == InsightKind.largest), isFalse);
    expect(out.any((i) => i.kind == InsightKind.balance), isTrue);
  });
}
