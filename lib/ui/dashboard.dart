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
      _RangeMode.custom => _custom ??
          DateTimeRange(start: DateTime(now.year, now.month, 1), end: today),
    };
  }

  bool _inRange(DateTime d) {
    final r = _range;
    final start = DateTime(r.start.year, r.start.month, r.start.day);
    final endExclusive =
        DateTime(r.end.year, r.end.month, r.end.day).add(const Duration(days: 1));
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

  List<double> _sevenDaySeries(List<Transaction> txs, TxType type, DateTime endDay) {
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

    final todayExpense = expense.where((t) => sameDay(t.occurredAt, now)).toList();
    final monthExpense = expense.where((t) => sameMonth(t.occurredAt, now)).toList();
    final periodExpense = expense.where((t) => _inRange(t.occurredAt)).toList();
    final periodIncome = income.where((t) => _inRange(t.occurredAt)).toList();

    final byCategory = expenseByCategory(periodExpense);
    final topCategory = byCategory.isEmpty ? null : byCategory.entries.first;
    final expenseSeries = _sevenDaySeries(confirmed, TxType.expense, _range.end);
    final incomeSeries = _sevenDaySeries(confirmed, TxType.income, _range.end);
    final insights = buildMoneyInsights(
      confirmed,
      start: _range.start,
      end: _range.end,
    );

    return RefreshIndicator(
      color: kCyan,
      backgroundColor: const Color(0xFF1C1C1E),
      onRefresh: repo.refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 130),
        children: [
          Row(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Cash+',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.4,
                      color: kInk,
                    ),
                  ),
                  Text(
                    '${formatDayName(now)}, ${formatDate(now)}',
                    style: const TextStyle(fontSize: 10.5, color: kMuted),
                  ),
                ],
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(99),
                  color: (repo.enabled ? kMint : kAmber).withValues(alpha: 0.12),
                  border: Border.all(
                    color: (repo.enabled ? kMint : kAmber).withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: repo.enabled ? kMint : kAmber,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      repo.enabled ? 'myBCA Aktif' : 'Manual',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: repo.enabled ? kMint : kAmber,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          SurfaceCard(
            tint: kCyan,
            blurred: false,
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Total Pengeluaran Bulan Ini',
                  style: TextStyle(fontSize: 12, color: kMuted, fontWeight: FontWeight.w500),
                ),
                const SizedBox(height: 6),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Text(
                        rupiah(totalExpense(monthExpense)),
                        style: const TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -1,
                          color: kInk,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    RepaintBoundary(
                      child: SizedBox(
                        width: 96,
                        height: 44,
                        child: CustomPaint(
                          painter: _SparklinePainter(
                            values: expenseSeries,
                            color: kCyan,
                            secondary: kViolet,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Text(
                      'Hari ini ${rupiah(totalExpense(todayExpense))}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: kMint,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      '· ${monthExpense.length} terkunci',
                      style: const TextStyle(fontSize: 12, color: kMuted),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              _QuickAction(
                icon: Icons.add_rounded,
                label: 'Catat',
                glow: kViolet,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => TransactionEditScreen(repo: repo)),
                ),
              ),
              _QuickAction(
                icon: Icons.fact_check_outlined,
                label: 'Tinjau',
                glow: kCyan,
                badge: repo.pending.length,
                onTap: widget.onOpenReview,
              ),
              _QuickAction(
                icon: Icons.history_rounded,
                label: 'Riwayat',
                glow: kMint,
                onTap: () => widget.onOpenTab?.call(2),
              ),
              _QuickAction(
                icon: Icons.tune_rounded,
                label: 'Atur',
                glow: const Color(0xFF8E8E93),
                onTap: () => widget.onOpenTab?.call(3),
              ),
            ],
          ),
          if (repo.pending.isNotEmpty) ...[
            const SizedBox(height: 16),
            _PendingBanner(count: repo.pending.length, onTap: widget.onOpenReview),
          ],
          const SizedBox(height: 22),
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
                      ? '${_custom!.start.day}–${_custom!.end.day} ${formatDate(_custom!.end).split(' ').skip(1).join(' ')}'
                      : 'Kustom',
                  selected: _mode == _RangeMode.custom,
                  onTap: _pickCustom,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _BreakdownCard(
                  title: 'Pengeluaran',
                  amount: totalExpense(periodExpense),
                  subtitle: '${periodExpense.length} transaksi',
                  accent: kCyan,
                  series: expenseSeries,
                  icon: Icons.north_east_rounded,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _BreakdownCard(
                  title: 'Pemasukan',
                  amount: periodIncome.fold(0, (s, t) => s + t.amount),
                  subtitle: '${periodIncome.length} transaksi',
                  accent: kMint,
                  series: incomeSeries,
                  icon: Icons.south_west_rounded,
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          SurfaceCard(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Tren Arus Kas',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: kInk),
                      ),
                    ),
                    Text(
                      _rangeLabel(_range),
                      style: const TextStyle(fontSize: 11, color: kMuted),
                    ),
                  ],
                ),
                if (topCategory != null) ...[
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(Icons.local_fire_department_rounded, size: 15, color: kAmber),
                      const SizedBox(width: 5),
                      Text(
                        'Terbesar: ${topCategory.key} · ${rupiah(topCategory.value)}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: kAmber,
                          fontWeight: FontWeight.w600,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 16),
                _TrendsChart(
                  expenseSeries: expenseSeries,
                  incomeSeries: incomeSeries,
                  endDay: _range.end,
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          const SectionLabel('Rekomendasi'),
          SurfaceCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Column(
              children: [
                for (var i = 0; i < insights.length; i++) ...[
                  _InsightTile(insight: insights[i]),
                  if (i != insights.length - 1)
                    const Divider(height: 1, color: kLine),
                ],
              ],
            ),
          ),
          const SizedBox(height: 22),
          const SectionLabel('Kategori'),
          if (byCategory.isEmpty)
            const SurfaceCard(
              child: EmptyState(
                icon: Icons.pie_chart_outline_rounded,
                title: 'Belum ada pengeluaran terkunci',
                message: 'Transaksi yang sudah dikonfirmasi akan muncul di sini, terpisah dari draf.',
              ),
            )
          else
            SurfaceCard(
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
          if (confirmed.isNotEmpty) ...[
            const SizedBox(height: 22),
            const SectionLabel('Aktivitas terkini'),
            SurfaceCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (var i = 0; i < math.min(3, confirmed.length); i++) ...[
                    _ActivityTile(tx: confirmed[i]),
                    if (i != math.min(3, confirmed.length) - 1)
                      const Divider(height: 1, indent: 64, color: kLine),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _rangeLabel(DateTimeRange r) {
    if (sameDay(r.start, r.end)) return formatDate(r.start);
    return '${r.start.day} ${formatDate(r.start).split(' ').skip(1).join(' ')} – ${formatDate(r.end)}';
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.glow,
    required this.onTap,
    this.badge = 0,
  });

  final IconData icon;
  final String label;
  final Color glow;
  final VoidCallback onTap;
  final int badge;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: onTap,
                    borderRadius: BorderRadius.circular(18),
                    child: Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: glow.withValues(alpha: 0.42)),
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            glow.withValues(alpha: 0.22),
                            Colors.white.withValues(alpha: 0.04),
                          ],
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: glow.withValues(alpha: 0.20),
                            blurRadius: 16,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Icon(icon, color: Colors.white, size: 23),
                    ),
                  ),
                ),
                if (badge > 0)
                  Positioned(
                    right: -4,
                    top: -4,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(99),
                        gradient: const LinearGradient(colors: [kCyan, kViolet]),
                      ),
                      child: Text(
                        '$badge',
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: kPaper,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 7),
            Text(label, style: const TextStyle(fontSize: 11.5, color: kMuted, fontWeight: FontWeight.w600)),
          ],
        ),
      );
}

class _PendingBanner extends StatelessWidget {
  const _PendingBanner({required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => SurfaceCard(
        tint: kAmber,
        radius: 18,
        padding: EdgeInsets.zero,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                const Icon(Icons.fact_check_outlined, color: kAmber, size: 20),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    '$count transaksi perlu dikonfirmasi',
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: kAmber),
                  ),
                ),
                const Icon(Icons.arrow_forward_rounded, size: 18, color: kAmber),
              ],
            ),
          ),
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
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(11),
                color: kCyan.withValues(alpha: 0.10),
                border: Border.all(color: kCyan.withValues(alpha: 0.24)),
              ),
              child: Icon(_icon, size: 18, color: kCyan),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    insight.title,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: kInk,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    insight.detail,
                    style: const TextStyle(fontSize: 12, height: 1.4, color: kMuted),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
}

class _BreakdownCard extends StatelessWidget {
  const _BreakdownCard({
    required this.title,
    required this.amount,
    required this.subtitle,
    required this.accent,
    required this.series,
    required this.icon,
  });

  final String title;
  final int amount;
  final String subtitle;
  final Color accent;
  final List<double> series;
  final IconData icon;

  @override
  Widget build(BuildContext context) => SurfaceCard(
        tint: accent,
        radius: 20,
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(title, style: const TextStyle(fontSize: 12, color: kMuted)),
                ),
                Icon(icon, size: 16, color: accent),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              rupiah(amount),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.5,
                color: kInk,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Text(
                    subtitle,
                    style: TextStyle(fontSize: 11, color: accent, fontWeight: FontWeight.w600),
                  ),
                ),
                RepaintBoundary(
                  child: SizedBox(
                    width: 54,
                    height: 24,
                    child: CustomPaint(
                      painter: _SparklinePainter(values: series, color: accent),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
}

class _CategoryBar extends StatelessWidget {
  const _CategoryBar({required this.label, required this.amount, required this.max});

  final String label;
  final int amount;
  final int max;

  @override
  Widget build(BuildContext context) {
    final ratio = max == 0 ? 0.0 : (amount / max).clamp(0.0, 1.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(fontSize: 13, color: kInk, fontWeight: FontWeight.w600),
              ),
            ),
            Text(
              rupiah(amount),
              style: const TextStyle(
                fontSize: 12.5,
                color: kInk,
                fontWeight: FontWeight.w700,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        const SizedBox(height: 7),
        Container(
          height: 7,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.07),
            borderRadius: BorderRadius.circular(99),
          ),
          child: Align(
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: ratio,
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(99),
                  gradient: const LinearGradient(colors: [kCyan, kViolet]),
                  boxShadow: [
                    BoxShadow(color: kCyan.withValues(alpha: 0.35), blurRadius: 8),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ActivityTile extends StatelessWidget {
  const _ActivityTile({required this.tx});

  final Transaction tx;

  @override
  Widget build(BuildContext context) {
    final income = tx.type == TxType.income;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: Container(
        width: 40,
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          color: (income ? kMint : kCyan).withValues(alpha: 0.14),
          border: Border.all(color: (income ? kMint : kCyan).withValues(alpha: 0.32)),
        ),
        child: Text(
          tx.category.substring(0, 1).toUpperCase(),
          style: TextStyle(fontWeight: FontWeight.w800, color: income ? kMint : kCyan),
        ),
      ),
      title: Text(
        tx.merchant ?? tx.category,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: kInk),
      ),
      subtitle: Text(
        '${tx.category} · ${formatDate(tx.occurredAt)}',
        style: const TextStyle(fontSize: 11, color: kMuted),
      ),
      trailing: Text(
        '${income ? '+' : '−'}${rupiah(tx.amount)}',
        style: TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w700,
          color: income ? kMint : kInk,
          fontFeatures: const [FontFeature.tabularFigures()],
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
    return Column(
      children: [
        RepaintBoundary(
          child: SizedBox(
            height: 136,
            width: double.infinity,
            child: CustomPaint(
              painter: _TrendsPainter(expense: expenseSeries, income: incomeSeries),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (final d in days)
              Text(
                formatDayName(d).substring(0, 3),
                style: const TextStyle(fontSize: 10.5, color: kMuted),
              ),
          ],
        ),
      ],
    );
  }
}

class _TrendsPainter extends CustomPainter {
  _TrendsPainter({required this.expense, required this.income});

  final List<double> expense;
  final List<double> income;

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.08)
      ..strokeWidth = 1;
    for (var i = 0; i <= 3; i++) {
      final y = size.height * (i / 3);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final maxVal = math.max(
      1.0,
      [...expense, ...income].fold<double>(0, (m, v) => math.max(m, v)),
    );

    _drawCurve(canvas, size, income, maxVal, kMint, kCyan);
    _drawCurve(canvas, size, expense, maxVal, kCyan, kViolet);
  }

  void _drawCurve(
    Canvas canvas,
    Size size,
    List<double> values,
    double maxVal,
    Color start,
    Color end,
  ) {
    if (values.isEmpty) return;
    final pts = <Offset>[];
    final step = values.length == 1 ? 0.0 : size.width / (values.length - 1);
    for (var i = 0; i < values.length; i++) {
      final ratio = (values[i] / maxVal).clamp(0.0, 1.0);
      final y = size.height - 10 - ratio * (size.height - 22);
      pts.add(Offset(i * step, y));
    }

    final path = _smoothPath(pts);
    final fill = Path.from(path)
      ..lineTo(pts.last.dx, size.height)
      ..lineTo(pts.first.dx, size.height)
      ..close();

    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [start.withValues(alpha: 0.20), start.withValues(alpha: 0)],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height)),
    );

    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round
        ..shader = LinearGradient(colors: [start, end])
            .createShader(Rect.fromLTWH(0, 0, size.width, size.height)),
    );
  }

  @override
  bool shouldRepaint(covariant _TrendsPainter oldDelegate) =>
      oldDelegate.expense != expense || oldDelegate.income != income;
}

class _SparklinePainter extends CustomPainter {
  _SparklinePainter({required this.values, required this.color, this.secondary});

  final List<double> values;
  final Color color;
  final Color? secondary;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    final maxVal = values.fold<double>(0, (m, v) => math.max(m, v));
    final pts = <Offset>[];
    final step = values.length == 1 ? 0.0 : size.width / (values.length - 1);
    for (var i = 0; i < values.length; i++) {
      final ratio = maxVal == 0 ? 0.25 : (values[i] / maxVal).clamp(0.0, 1.0);
      pts.add(Offset(i * step, size.height - 4 - ratio * (size.height - 8)));
    }
    final path = _smoothPath(pts);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round
        ..shader = LinearGradient(colors: [secondary ?? color, color])
            .createShader(Rect.fromLTWH(0, 0, size.width, size.height)),
    );
  }

  @override
  bool shouldRepaint(covariant _SparklinePainter oldDelegate) =>
      oldDelegate.values != values || oldDelegate.color != color;
}

Path _smoothPath(List<Offset> pts) {
  final path = Path()..moveTo(pts.first.dx, pts.first.dy);
  for (var i = 0; i < pts.length - 1; i++) {
    final midX = (pts[i].dx + pts[i + 1].dx) / 2;
    path.cubicTo(midX, pts[i].dy, midX, pts[i + 1].dy, pts[i + 1].dx, pts[i + 1].dy);
  }
  return path;
}
