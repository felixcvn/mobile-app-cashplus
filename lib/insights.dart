import 'models.dart';

enum InsightKind { balance, category, average, trend, largest, empty }

class MoneyInsight {
  const MoneyInsight({
    required this.title,
    required this.detail,
    required this.kind,
  });

  final String title;
  final String detail;
  final InsightKind kind;
}

/// Deterministic, on-device recommendations from confirmed transactions in
/// [start]..[end] (inclusive, day granularity). No LLM, no network.
List<MoneyInsight> buildMoneyInsights(
  List<Transaction> transactions, {
  required DateTime start,
  required DateTime end,
}) {
  final from = DateTime(start.year, start.month, start.day);
  final to = DateTime(end.year, end.month, end.day);
  final days = to.difference(from).inDays + 1;
  if (days <= 0) return const [];

  final inRange = transactions.where((t) {
    if (t.status != TxStatus.confirmed) return false;
    final d = DateTime(t.occurredAt.year, t.occurredAt.month, t.occurredAt.day);
    return !d.isBefore(from) && !d.isAfter(to);
  }).toList();

  if (inRange.isEmpty) {
    return const [
      MoneyInsight(
        title: 'Belum ada data',
        detail:
            'Konfirmasi transaksi di rentang ini agar rekomendasi bisa dihitung.',
        kind: InsightKind.empty,
      ),
    ];
  }

  final out = <MoneyInsight>[];
  final expenses = inRange.where((t) => t.type == TxType.expense).toList();
  final expense = expenses.fold(0, (s, t) => s + t.amount);
  final income = inRange
      .where((t) => t.type == TxType.income)
      .fold(0, (s, t) => s + t.amount);

  if (income > 0 || expense > 0) {
    final net = income - expense;
    if (net >= 0) {
      out.add(
        MoneyInsight(
          title: net == 0 ? 'Arus kas seimbang' : 'Surplus ${rupiah(net)}',
          detail: net == 0
              ? 'Pemasukan dan pengeluaran sama besar di periode ini.'
              : 'Pemasukan ${rupiah(income)} menutup pengeluaran ${rupiah(expense)}.',
          kind: InsightKind.balance,
        ),
      );
    } else {
      out.add(
        MoneyInsight(
          title: 'Defisit ${rupiah(-net)}',
          detail:
              'Pengeluaran ${rupiah(expense)} melebihi pemasukan ${rupiah(income)}.',
          kind: InsightKind.balance,
        ),
      );
    }
  }

  if (expenses.isNotEmpty && expense > 0) {
    final byCategory = expenseByCategory(expenses);
    final top = byCategory.entries.first;
    final share = ((top.value / expense) * 100).round();
    out.add(
      MoneyInsight(
        title: '${top.key} paling boros',
        detail:
            '${rupiah(top.value)} ($share% dari pengeluaran). '
            'Pertimbangkan batas bulanan untuk kategori ini.',
        kind: InsightKind.category,
      ),
    );

    final avg = expense / days;
    out.add(
      MoneyInsight(
        title: 'Rata-rata ${rupiah(avg.round())}/hari',
        detail:
            'Proyeksi 30 hari: ${rupiah((avg * 30).round())} '
            'berdasarkan $days hari di periode ini.',
        kind: InsightKind.average,
      ),
    );

    final prevTo = from.subtract(const Duration(days: 1));
    final prevFrom = prevTo.subtract(Duration(days: days - 1));
    final prevExpense = transactions
        .where((t) {
          if (t.status != TxStatus.confirmed || t.type != TxType.expense)
            return false;
          final d = DateTime(
            t.occurredAt.year,
            t.occurredAt.month,
            t.occurredAt.day,
          );
          return !d.isBefore(prevFrom) && !d.isAfter(prevTo);
        })
        .fold(0, (s, t) => s + t.amount);
    if (prevExpense > 0) {
      final delta = ((expense - prevExpense) / prevExpense * 100).round();
      if (delta > 0) {
        out.add(
          MoneyInsight(
            title: 'Naik $delta% dari periode sebelumnya',
            detail:
                'Periode lalu ${rupiah(prevExpense)}, sekarang ${rupiah(expense)}.',
            kind: InsightKind.trend,
          ),
        );
      } else if (delta < 0) {
        out.add(
          MoneyInsight(
            title: 'Turun ${-delta}% dari periode sebelumnya',
            detail:
                'Periode lalu ${rupiah(prevExpense)}, sekarang ${rupiah(expense)}. Bagus, pertahankan.',
            kind: InsightKind.trend,
          ),
        );
      } else {
        out.add(
          MoneyInsight(
            title: 'Stabil dari periode sebelumnya',
            detail:
                'Pengeluaran sama dengan periode lalu: ${rupiah(prevExpense)}.',
            kind: InsightKind.trend,
          ),
        );
      }
    }

    final largest = expenses.reduce((a, b) => a.amount >= b.amount ? a : b);
    out.add(
      MoneyInsight(
        title: 'Terbesar: ${rupiah(largest.amount)}',
        detail:
            '${largest.merchant ?? largest.category} · '
            '${largest.category}, ${formatDate(largest.occurredAt)}.',
        kind: InsightKind.largest,
      ),
    );
  } else if (income > 0) {
    out.add(
      MoneyInsight(
        title: 'Belum ada pengeluaran',
        detail:
            'Pemasukan ${rupiah(income)} tercatat tanpa pengeluaran di periode ini.',
        kind: InsightKind.average,
      ),
    );
  }

  return out;
}
