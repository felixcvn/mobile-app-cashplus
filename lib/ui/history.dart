import 'package:flutter/material.dart';

import '../models.dart';
import '../native.dart';
import '../receipt_scanner.dart';
import 'common.dart';
import 'transaction_edit.dart';

enum _Filter { all, today, week, month }

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key, required this.repo, this.scanReceipt});

  final AppRepository repo;
  final ReceiptScan? scanReceipt;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final _search = TextEditingController();
  _Filter _filter = _Filter.all;
  bool _scanning = false;

  Future<void> _scan() async {
    final source = await showModalBottomSheet<ReceiptSource>(
      context: context,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final (icon, label, s) in const [
                (
                  Icons.photo_camera_outlined,
                  'Ambil foto struk',
                  ReceiptSource.camera,
                ),
                (
                  Icons.photo_library_outlined,
                  'Pilih dari galeri',
                  ReceiptSource.gallery,
                ),
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: OutlinedButton.icon(
                    onPressed: () => Navigator.pop(context, s),
                    icon: Icon(icon, size: 20),
                    label: Text(label),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (source == null || !mounted) return;
    setState(() => _scanning = true);
    try {
      final draft = await (widget.scanReceipt ?? scanReceipt)(source);
      if (!mounted || draft == null) return;
      if (draft.amount == null &&
          draft.merchant == null &&
          draft.date == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Struk tidak terbaca jelas. Coba foto ulang atau catat manual.',
            ),
          ),
        );
        return;
      }
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) =>
              TransactionEditScreen(repo: widget.repo, initialDraft: draft),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gagal memindai struk. Coba lagi.')),
      );
    } finally {
      if (mounted) setState(() => _scanning = false);
    }
  }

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
      _Filter.week => !d.isBefore(
        DateTime(
          now.year,
          now.month,
          now.day,
        ).subtract(const Duration(days: 6)),
      ),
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

    final income = items
        .where((t) => t.type == TxType.income)
        .fold(0, (s, t) => s + t.amount);
    final outcome = totalExpense(items);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
      children: [
        const ReceiptHead(
          title: 'Riwayat',
          sub: 'Transaksi yang sudah kamu konfirmasi',
        ),
        const SizedBox(height: 12),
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
        const SizedBox(height: 14),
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
        const SizedBox(height: 14),
        OutlinedButton.icon(
          onPressed: _scanning ? null : _scan,
          icon: _scanning
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2, color: kInk),
                )
              : const Icon(Icons.document_scanner_outlined, size: 18),
          label: Text(_scanning ? 'Memindai struk...' : 'Scan struk'),
        ),
        const SizedBox(height: 16),
        Block(
          color: paper(context),
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              ReceiptLine(
                label: 'Pengeluaran',
                sub:
                    '${items.where((t) => t.type == TxType.expense).length} transaksi',
                amount: rupiah(outcome),
              ),
              ReceiptLine(
                label: 'Pemasukan',
                sub:
                    '${items.where((t) => t.type == TxType.income).length} transaksi',
                amount: rupiah(income),
                income: true,
              ),
            ],
          ),
        ),
        const SectionLabel('Transaksi'),
        if (items.isEmpty)
          const EmptyState(
            icon: Icons.receipt_long_outlined,
            title: 'Belum ada transaksi',
            message:
                'Konfirmasi draf di tab Tinjau, atau catat transaksi manual lewat tombol di bawah.',
          )
        else
          Block(
            color: paper(context),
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
                ],
              ],
            ),
          ),
        const SizedBox(height: 28),
        const ReceiptFoot('TERSIMPAN DI PERANGKAT INI · SINKRON KE AKUN'),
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

class _HistoryTile extends StatelessWidget {
  const _HistoryTile({required this.tx, required this.onTap});

  final Transaction tx;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final income = tx.type == TxType.income;
    return Semantics(
      button: true,
      label:
          '${income ? 'Pemasukan' : 'Pengeluaran'} ${rupiah(tx.amount)}, ${tx.category}, '
          '${formatDate(tx.occurredAt)}',
      child: ReceiptLine(
        label: tx.merchant ?? tx.category,
        sub: '${tx.category} · ${formatDate(tx.occurredAt)}',
        amount: rupiah(tx.amount),
        income: income,
        onTap: onTap,
      ),
    );
  }
}
