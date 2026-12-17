import 'package:flutter/material.dart';

import '../models.dart';
import '../native.dart';
import 'common.dart';
import 'transaction_edit.dart';

enum _Filter { all, today, week, month }

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key, required this.repo});

  final AppRepository repo;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final _search = TextEditingController();
  _Filter _filter = _Filter.all;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool _matchesFilter(DateTime d) {
    final now = DateTime.now();
    return switch (_filter) {
      _Filter.all => true,
      _Filter.today => sameDay(d, now),
      _Filter.week =>
        !d.isBefore(DateTime(now.year, now.month, now.day).subtract(const Duration(days: 6))),
      _Filter.month => sameMonth(d, now),
    };
  }

  @override
  Widget build(BuildContext context) {
    final query = _search.text.trim().toLowerCase();
    final items = widget.repo.confirmed.where((t) {
      if (!_matchesFilter(t.occurredAt)) return false;
      if (query.isEmpty) return true;
      return t.category.toLowerCase().contains(query) ||
          (t.merchant?.toLowerCase().contains(query) ?? false);
    }).toList();

    final income = items.where((t) => t.type == TxType.income).fold(0, (s, t) => s + t.amount);
    final outcome = totalExpense(items);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 160),
      children: [
        const Text('Riwayat', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: kInk)),
        const SizedBox(height: 6),
        const Text(
          'Transaksi yang sudah kamu konfirmasi. Draf tidak dihitung di sini.',
          style: TextStyle(fontSize: 13, color: kMuted),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _search,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: 'Cari kategori atau merchant',
            prefixIcon: const Icon(Icons.search_rounded, size: 20),
            suffixIcon: query.isEmpty
                ? null
                : IconButton(
                    icon: const Icon(Icons.close_rounded, size: 18),
                    onPressed: () {
                      _search.clear();
                      setState(() {});
                    },
                  ),
          ),
        ),
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final f in _Filter.values) ...[
                GlassChip(
                  label: _filterLabel(f),
                  selected: _filter == f,
                  onTap: () => setState(() => _filter = f),
                ),
                const SizedBox(width: 8),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        SurfaceCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Expanded(child: _MiniStat(label: 'Pengeluaran', value: outcome, negative: true)),
              Container(width: 1, height: 32, color: kLine),
              Expanded(child: _MiniStat(label: 'Pemasukan', value: income, negative: false)),
            ],
          ),
        ),
        const SizedBox(height: 20),
        if (items.isEmpty)
          const SurfaceCard(
            child: EmptyState(
              icon: Icons.receipt_long_outlined,
              title: 'Belum ada transaksi',
              message: 'Konfirmasi draf di tab Tinjau, atau catat transaksi manual lewat tombol di bawah.',
            ),
          )
        else
          SurfaceCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (var i = 0; i < items.length; i++) ...[
                  _HistoryTile(
                    tx: items[i],
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => TransactionEditScreen(
                          repo: widget.repo,
                          transaction: items[i],
                        ),
                      ),
                    ),
                  ),
                  if (i != items.length - 1)
                    const Divider(height: 1, indent: 64, color: kLine),
                ],
              ],
            ),
          ),
      ],
    );
  }

  String _filterLabel(_Filter f) => switch (f) {
        _Filter.all => 'Semua',
        _Filter.today => 'Hari ini',
        _Filter.week => '7 hari',
        _Filter.month => 'Bulan ini',
      };
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.label, required this.value, required this.negative});

  final String label;
  final int value;
  final bool negative;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(fontSize: 11, color: kMuted)),
            const SizedBox(height: 3),
            Text(
              '${negative ? '−' : '+'}${rupiah(value)}',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: negative ? kInk : kMint,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      );
}

class _HistoryTile extends StatelessWidget {
  const _HistoryTile({required this.tx, required this.onTap});

  final Transaction tx;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final income = tx.type == TxType.income;
    final accent = income ? kMint : kCyan;
    return Semantics(
      button: true,
      label:
          '${income ? 'Pemasukan' : 'Pengeluaran'} ${rupiah(tx.amount)}, ${tx.category}, '
          '${formatDate(tx.occurredAt)}',
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
        leading: Container(
          width: 40,
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: accent.withValues(alpha: 0.14),
            border: Border.all(color: accent.withValues(alpha: 0.32)),
          ),
          child: Text(
            tx.category.substring(0, 1).toUpperCase(),
            style: TextStyle(fontWeight: FontWeight.w800, color: accent),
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
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 11, color: kMuted),
        ),
        trailing: Text(
          '${income ? '+' : '−'}${rupiah(tx.amount)}',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: income ? kMint : kInk,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }
}
