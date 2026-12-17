import 'package:flutter/material.dart';

import '../models.dart';
import '../native.dart';
import 'common.dart';
import 'transaction_edit.dart';

class ReviewScreen extends StatelessWidget {
  const ReviewScreen({super.key, required this.repo});

  final AppRepository repo;

  @override
  Widget build(BuildContext context) {
    final pending = repo.pending;
    return RefreshIndicator(
      color: kCyan,
      backgroundColor: const Color(0xFF0E1824),
      onRefresh: repo.refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 160),
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Perlu dikonfirmasi',
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: kInk),
                ),
              ),
              if (pending.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: kAmber.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(color: kAmber.withValues(alpha: 0.35)),
                  ),
                  child: Text(
                    '${pending.length} draf',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: kAmber,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Draf dari notifikasi. Periksa nominal dan kategori sebelum dicatat. '
            'Isi notifikasi mentah tidak disimpan.',
            style: TextStyle(fontSize: 13, height: 1.45, color: kMuted),
          ),
          const SizedBox(height: 20),
          if (pending.isEmpty)
            const SurfaceCard(
              child: EmptyState(
                icon: Icons.done_all_rounded,
                title: 'Tidak ada draf',
                message: 'Transaksi baru dari notifikasi myBCA akan muncul di sini untuk kamu tinjau.',
              ),
            )
          else
            for (final tx in pending) ...[
              _DraftCard(repo: repo, tx: tx),
              const SizedBox(height: 14),
            ],
        ],
      ),
    );
  }
}

class _DraftCard extends StatelessWidget {
  const _DraftCard({required this.repo, required this.tx});

  final AppRepository repo;
  final Transaction tx;

  Future<void> _confirm(BuildContext context) async {
    try {
      await repo.confirm(tx);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal konfirmasi: $e')));
      }
      return;
    }
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${rupiah(tx.amount)} dikonfirmasi ke ${tx.category}.')),
    );
  }

  Future<void> _dismiss(BuildContext context) async {
    try {
      await repo.dismiss(tx);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal menghapus: $e')));
      }
      return;
    }
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Draf dihapus dan tidak akan muncul lagi.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isIncome = tx.type == TxType.income;
    return Semantics(
      container: true,
      label:
          '${isIncome ? 'Pemasukan' : 'Pengeluaran'} ${rupiah(tx.amount)}, kategori ${tx.category}, '
          '${formatDate(tx.occurredAt)} ${formatTime(tx.occurredAt)}, sumber ${tx.sourceLabel}',
      child: SurfaceCard(
        tint: isIncome ? kMint : kCyan,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${isIncome ? '+' : '−'}${rupiah(tx.amount)}',
                        style: TextStyle(
                          fontSize: 27,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.6,
                          color: isIncome ? kMint : kInk,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        '${formatDate(tx.occurredAt)} · ${formatTime(tx.occurredAt)}',
                        style: const TextStyle(fontSize: 12, color: kMuted),
                      ),
                    ],
                  ),
                ),
                SourcePill(tx.sourceLabel, positive: tx.source == TxSource.mybcaNotification),
              ],
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                SourcePill(tx.category, positive: true),
                if (tx.sourceCategory != null && tx.sourceCategory != tx.category)
                  SourcePill('myBCA: ${tx.sourceCategory}'),
                if (tx.merchant != null) SourcePill(tx.merchant!),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Icon(
                  tx.confidence >= 0.9 ? Icons.verified_outlined : Icons.help_outline,
                  size: 14,
                  color: kMuted,
                ),
                const SizedBox(width: 5),
                Text(
                  'Keyakinan parser ${(tx.confidence * 100).round()}%',
                  style: const TextStyle(fontSize: 11, color: kMuted),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(height: 1, color: kLine),
            const SizedBox(height: 10),
            Row(
              children: [
                TextButton(
                  onPressed: () => _dismiss(context),
                  style: TextButton.styleFrom(foregroundColor: kMuted),
                  child: const Text('Hapus'),
                ),
                TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => TransactionEditScreen(repo: repo, transaction: tx),
                    ),
                  ),
                  child: const Text('Edit'),
                ),
                const Spacer(),
                FilledButton(
                  onPressed: () => _confirm(context),
                  child: const Text('Konfirmasi'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
