import 'package:flutter_test/flutter_test.dart';
import 'package:rapicash/models.dart';

void main() {
  test('rupiah uses dot thousands separators', () {
    expect(rupiah(0), 'Rp0');
    expect(rupiah(20000), 'Rp20.000');
    expect(rupiah(1234567), 'Rp1.234.567');
    expect(rupiah(20000, withSign: true), '+Rp20.000');
  });

  test('expense totals count every expense passed in, in category order', () {
    final txs = [
      _tx(
        amount: 20000,
        type: TxType.expense,
        status: TxStatus.confirmed,
        category: 'Bisnis',
      ),
      _tx(
        amount: 5000,
        type: TxType.expense,
        status: TxStatus.confirmed,
        category: 'Bisnis',
      ),
      _tx(
        amount: 9000,
        type: TxType.expense,
        status: TxStatus.pendingReview,
        category: 'Belanja',
      ),
      _tx(
        amount: 100000,
        type: TxType.income,
        status: TxStatus.confirmed,
        category: 'Transfer',
      ),
    ];
    expect(totalExpense(txs), 34000);
    expect(expenseByCategory(txs), {'Bisnis': 25000, 'Belanja': 9000});
    final confirmedOnly = txs.where((t) => t.status == TxStatus.confirmed);
    expect(totalExpense(confirmedOnly), 25000);
  });

  test('decodeTransactions maps native json', () {
    const raw = '''
    [{"id":"abc","amount":20000,"type":"expense","category":"Bisnis",
      "sourceCategory":"Pengeluaran Bisnis","merchant":null,
      "occurredAt":"2026-12-10T07:15:00.000Z","source":"mybca_notification",
      "status":"pending_review","confidence":0.95,"fingerprint":"ff",
      "createdAt":"2026-12-10T07:15:00.000Z",
      "updatedAt":"2026-12-10T07:15:00.000Z"}]
    ''';
    final list = decodeTransactions(raw);
    expect(list, hasLength(1));
    final tx = list.single;
    expect(tx.amount, 20000);
    expect(tx.type, TxType.expense);
    expect(tx.status, TxStatus.pendingReview);
    expect(tx.source, TxSource.mybcaNotification);
    expect(tx.merchant, isNull);
    expect(tx.toJson()['occurredAt'], '2026-12-10T07:15:00.000Z');
  });
}

Transaction _tx({
  required int amount,
  required TxType type,
  required TxStatus status,
  required String category,
}) => Transaction(
  id: '$amount-$category',
  amount: amount,
  type: type,
  category: category,
  occurredAt: DateTime(2026, 12, 10),
  source: TxSource.manual,
  status: status,
  confidence: 1,
  createdAt: DateTime(2026, 12, 10),
);
