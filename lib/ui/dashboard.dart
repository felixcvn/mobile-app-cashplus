import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../insights.dart';
import '../models.dart';
import '../native.dart';
import 'common.dart';
import 'transaction_edit.dart';

enum _RangeMode { today, week, month, custom }

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({
    super.key,
    required this.repo,
    required this.onOpenReview,
    this.onOpenTab,
  });

  final AppRepository repo;
  final VoidCallback onOpenReview;
  final ValueChanged<int>? onOpenTab;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  _RangeMode _mode = _RangeMode.month;
  DateTimeRange? _custom;

  DateTimeRange get _range {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return switch (_mode) {
      _RangeMode.today => DateTimeRange(start: today, end: today),
      _RangeMode.week => DateTimeRange(
        start: today.subtract(const Duration(days: 6)),
        end: today,
      ),
      _RangeMode.month => DateTimeRange(
        start: DateTime(now.year, now.month, 1),
        end: today,
      ),
      _RangeMode.custom =>
        _custom ??
            DateTimeRange(start: DateTime(now.year, now.month, 1), end: today),
    };
  }

  bool _inRange(DateTime d) {
    final r = _range;
    final start = DateTime(r.start.year, r.start.month, r.start.day);
    final endExclusive = DateTime(
      r.end.year,
      r.end.month,
      r.end.day,
    ).add(const Duration(days: 1));
    return !d.isBefore(start) && d.isBefore(endExclusive);
  }

  Future<void> _pickCustom() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 2),
      lastDate: now,
      initialDateRange: _custom,
      helpText: 'Pilih rentang tanggal',
      saveText: 'Terapkan',
    );
    if (picked != null) {
      setState(() {
        _custom = picked;
        _mode = _RangeMode.custom;
      });
    }
  }

  List<double> _sevenDaySeries(
    List<Transaction> txs,
    TxType type,
    DateTime endDay,
  ) {
    final end = DateTime(endDay.year, endDay.month, endDay.day);
    final start = end.subtract(const Duration(days: 6));
    return List.generate(7, (i) {
      final d = start.add(Duration(days: i));
      return txs
          .where((t) => t.type == type && sameDay(t.occurredAt, d))
          .fold<double>(0, (s, t) => s + t.amount);
    });
  }

  @override
  Widget build(BuildContext context) {
    final repo = widget.repo;
    final now = DateTime.now();
    final confirmed = repo.confirmed;
    final expense = confirmed.where((t) => t.type == TxType.expense).toList();
    final income = confirmed.where((t) => t.type == TxType.income).toList();

    final todayExpense = expense
        .where((t) => sameDay(t.occurredAt, now))
        .toList();
    final monthExpense = expense
        .where((t) => sameMonth(t.occurredAt, now))
        .toList();
    final periodExpense = expense.where((t) => _inRange(t.occurredAt)).toList();
    final periodIncome = income.where((t) => _inRange(t.occurredAt)).toList();

    final byCategory = expenseByCategory(periodExpense);
    final topCategory = byCategory.isEmpty ? null : byCategory.entries.first;
    final expenseSeries = _sevenDaySeries(
      confirmed,
      TxType.expense,
      _range.end,
    );
    final incomeSeries = _sevenDaySeries(confirmed, TxType.income, _range.end);
    final insights = buildMoneyInsights(
      confirmed,
      start: _range.start,
      end: _range.end,
    );

    return RefreshIndicator(
      color: kInk,
      backgroundColor: kHighlight,
      onRefresh: repo.refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          ReceiptHead(
            title: 'Cash+',
            sub: '${formatDayName(now)}, ${formatDate(now)}',
          ),
          const SizedBox(height: 16),
          if (repo.pending.isNotEmpty) ...[
            _DraftBanner(
              count: repo.pending.length,
              amount: rupiah(repo.pending.fold<int>(0, (s, t) => s + t.amount)),
              onTap: widget.onOpenReview,
            ),
            const SizedBox(height: 20),
          ],
          _Total(
            label: 'Total Pengeluaran Bulan Ini',
            amount: rupiah(totalExpense(monthExpense)),
            sub:
                'Hari ini ${rupiah(totalExpense(todayExpense))} · ${monthExpense.length} terkunci',
          ),
          const SizedBox(height: 24),
          if (confirmed.isEmpty && repo.pending.isEmpty)
            const EmptyState(
              icon: Icons.receipt_long_outlined,
              title: 'Belum ada transaksi',
              message:
                  'Konfirmasi draf di tab Tinjau, atau catat transaksi manual lewat tombol Catat.',
            ),
          if (confirmed.isNotEmpty) ...[
            const SectionLabel('Transaksi terbaru', padTop: false),
            Block(
              color: paper(context),
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (final tx in confirmed.take(6))
                    _ActivityTile(repo: repo, tx: tx),
                ],
              ),
            ),
          ],
          if (confirmed.length > 6)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => widget.onOpenTab?.call(3),
                child: const Text('Lihat semua di Riwayat'),
              ),
            ),
          const SectionLabel('Ringkasan periode'),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                GlassChip(
                  label: 'Hari ini',
                  selected: _mode == _RangeMode.today,
                  onTap: () => setState(() => _mode = _RangeMode.today),
                ),
                const SizedBox(width: 8),
                GlassChip(
                  label: '7 hari',
                  selected: _mode == _RangeMode.week,
                  onTap: () => setState(() => _mode = _RangeMode.week),
                ),
                const SizedBox(width: 8),
                GlassChip(
                  label: 'Bulan ini',
                  selected: _mode == _RangeMode.month,
                  onTap: () => setState(() => _mode = _RangeMode.month),
                ),
                const SizedBox(width: 8),
                GlassChip(
                  label: _mode == _RangeMode.custom && _custom != null
                      ? '${_custom!.start.day}â€“${_custom!.end.day} ${formatDate(_custom!.end).split(' ').skip(1).join(' ')}'
                      : 'Kustom',
                  selected: _mode == _RangeMode.custom,
                  onTap: _pickCustom,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Block(
            color: paper(context),
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                ReceiptLine(
                  label: 'Pengeluaran',
                  sub:
                      '${periodExpense.length} transaksi · ${_rangeLabel(_range)}',
                  amount: rupiah(totalExpense(periodExpense)),
                ),
                ReceiptLine(
                  label: 'Pemasukan',
                  sub: '${periodIncome.length} transaksi',
                  amount: rupiah(periodIncome.fold(0, (s, t) => s + t.amount)),
                  income: true,
                ),
              ],
            ),
          ),
          const SectionLabel('Tren arus kas'),
          Block(
            color: paper(context),
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (topCategory != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(
                      'Terbesar: ${topCategory.key} · ${rupiah(topCategory.value)}',
                      style: TextStyle(
                        fontSize: 12,
                        color: muted(context),
                        fontWeight: FontWeight.w700,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                _TrendsChart(
                  expenseSeries: expenseSeries,
                  incomeSeries: incomeSeries,
                  endDay: _range.end,
                ),
              ],
            ),
          ),
          const SectionLabel('Rekomendasi'),
          for (var i = 0; i < insights.length; i++) ...[
            _InsightTile(insight: insights[i]),
            if (i != insights.length - 1)
              const ReceiptRule(padding: EdgeInsets.symmetric(vertical: 2)),
          ],
          const SectionLabel('Kategori'),
          if (byCategory.isEmpty)
            const EmptyState(
              icon: Icons.pie_chart_outline_rounded,
              title: 'Belum ada pengeluaran terkunci',
              message:
                  'Transaksi yang sudah dikonfirmasi akan muncul di sini, terpisah dari draf.',
            )
          else
            Block(
              color: paper(context),
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
              child: Column(
                children: [
                  for (final entry in byCategory.entries.take(6)) ...[
                    _CategoryBar(
                      label: entry.key,
                      amount: entry.value,
                      max: byCategory.values.first,
                    ),
                    if (entry.key != byCategory.entries.take(6).last.key)
                      const SizedBox(height: 14),
                  ],
                ],
              ),
            ),
          const SizedBox(height: 28),
          const ReceiptFoot('DATA TERSIMPAN DI PERANGKAT INI'),
        ],
      ),
    );
  }

  String _rangeLabel(DateTimeRange r) {
    if (sameDay(r.start, r.end)) return formatDate(r.start);
    return '${r.start.day} ${formatDate(r.start).split(' ').skip(1).join(' ')} â€“ ${formatDate(r.end)}';
  }
}

/// Draft banner: blue block, the pending count as a headline, one black
/// button that opens review. The tested label is kept verbatim.
class _DraftBanner extends StatelessWidget {
  const _DraftBanner({
    required this.count,
    required this.amount,
    required this.onTap,
  });

  final int count;
  final String amount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Block(
    color: kDraft,
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$count transaksi perlu dikonfirmasi',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: kInk,
                  height: 1.2,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Draf dari notifikasi · $amount',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: kInk,
                  height: 1.3,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        FilledButton(
          onPressed: onTap,
          style: FilledButton.styleFrom(
            backgroundColor: kInk,
            foregroundColor: kPaper,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            minimumSize: const Size(64, 48),
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.zero,
            ),
          ),
          child: const Text(
            'Tinjau',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
        ),
      ],
    ),
  );
}

/// The month's spending as a headline on yellow.
class _Total extends StatelessWidget {
  const _Total({required this.label, required this.amount, required this.sub});

  final String label;
  final String amount;
  final String sub;

  @override
  Widget build(BuildContext context) => Block(
    color: kHighlight,
    padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.6,
            color: kInk,
          ),
        ),
        const SizedBox(height: 6),
        FittedBox(
          alignment: Alignment.centerLeft,
          fit: BoxFit.scaleDown,
          child: Text(
            amount,
            style: const TextStyle(
              fontSize: 40,
              fontWeight: FontWeight.w800,
              letterSpacing: -1.2,
              height: 1.05,
              color: kInk,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          sub,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: kInk,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
      ],
    ),
  );
}

class _InsightTile extends StatelessWidget {
  const _InsightTile({required this.insight});

  final MoneyInsight insight;

  IconData get _icon => switch (insight.kind) {
    InsightKind.balance => Icons.account_balance_wallet_outlined,
    InsightKind.category => Icons.pie_chart_outline_rounded,
    InsightKind.average => Icons.show_chart_rounded,
    InsightKind.trend => Icons.trending_up_rounded,
    InsightKind.largest => Icons.receipt_long_outlined,
    InsightKind.empty => Icons.lightbulb_outline_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final ink = groundText(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: blockDecoration(kPaper, context),
            child: Icon(_icon, size: 20, color: kInk),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    insight.title,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: ink,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    insight.detail,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.4,
                      color: muted(context),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryBar extends StatelessWidget {
  const _CategoryBar({
    required this.label,
    required this.amount,
    required this.max,
  });

  final String label;
  final int amount;
  final int max;

  @override
  Widget build(BuildContext context) {
    final ratio = max == 0 ? 0.0 : (amount / max).clamp(0.0, 1.0);
    final ink = groundText(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  color: ink,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Text(
              rupiah(amount),
              style: TextStyle(
                fontSize: 12.5,
                color: ink,
                fontWeight: FontWeight.w800,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        const SizedBox(height: 7),
        Container(
          height: 14,
          decoration: BoxDecoration(
            border: Border.all(color: outline(context), width: 2),
          ),
          child: Align(
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: ratio,
              child: const ColoredBox(color: kDanger),
            ),
          ),
        ),
      ],
    );
  }
}

class _ActivityTile extends StatelessWidget {
  const _ActivityTile({required this.repo, required this.tx});

  final AppRepository repo;
  final Transaction tx;

  @override
  Widget build(BuildContext context) {
    final income = tx.type == TxType.income;
    return ReceiptLine(
      label: tx.merchant ?? tx.category,
      sub: '${tx.category} · ${formatDate(tx.occurredAt)}',
      amount: rupiah(tx.amount),
      income: income,
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => TransactionEditScreen(repo: repo, transaction: tx),
        ),
      ),
    );
  }
}

class _TrendsChart extends StatelessWidget {
  const _TrendsChart({
    required this.expenseSeries,
    required this.incomeSeries,
    required this.endDay,
  });

  final List<double> expenseSeries;
  final List<double> incomeSeries;
  final DateTime endDay;

  @override
  Widget build(BuildContext context) {
    final end = DateTime(endDay.year, endDay.month, endDay.day);
    final days = List.generate(7, (i) => end.subtract(Duration(days: 6 - i)));
    final ink = outline(context);
    final empty = [...expenseSeries, ...incomeSeries].every((v) => v <= 0);
    return Column(
      children: [
        SizedBox(
          height: 136,
          width: double.infinity,
          child: empty
              ? Center(
                  child: Text(
                    'Belum ada data 7 hari ini',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: muted(context),
                    ),
                  ),
                )
              : CustomPaint(
                  painter: _BarsPainter(
                    expense: expenseSeries,
                    income: incomeSeries,
                    ink: ink,
                  ),
                ),
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (final d in days)
              Text(
                formatDayName(d).substring(0, 3),
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: muted(context),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// Paired bars per day: expense red, income green, thick black outlines.
/// Straight lines and hard edges only (no gradients, no curves).
class _BarsPainter extends CustomPainter {
  _BarsPainter({
    required this.expense,
    required this.income,
    required this.ink,
  });

  final List<double> expense;
  final List<double> income;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    final maxVal = math.max(
      1.0,
      [...expense, ...income].fold<double>(0, (m, v) => math.max(m, v)),
    );
    final n = expense.length;
    final slot = size.width / n;
    final barW = (slot * 0.56).clamp(0.0, 26.0);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = ink;
    // Baseline.
    canvas.drawLine(
      Offset(0, size.height - 1),
      Offset(size.width, size.height - 1),
      stroke,
    );

    for (var i = 0; i < n; i++) {
      final cx = slot * i + slot / 2;
      for (final (values, color) in [(income, kIncome), (expense, kDanger)]) {
        if (values[i] <= 0) continue;
        final h = (values[i] / maxVal) * (size.height - 8);
        final rect = Rect.fromLTWH(cx - barW, size.height - h, barW * 2, h);
        canvas.drawRect(rect, Paint()..color = color);
        canvas.drawRect(rect, stroke);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _BarsPainter oldDelegate) =>
      oldDelegate.expense != expense ||
      oldDelegate.income != income ||
      oldDelegate.ink != ink;
}
