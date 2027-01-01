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
      color: kInk,
      backgroundColor: kHighlight,
      onRefresh: repo.refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
        children: [
          ReceiptHead(
            title: 'Perlu dikonfirmasi',
            sub: pending.isEmpty ? null : '${pending.length} draf menunggu',
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(2, 4, 2, 14),
            child: Text(
              'Draf dari notifikasi. Periksa nominal dan kategori sebelum dicatat. '
              'Isi notifikasi mentah tidak disimpan.',
              style: TextStyle(
                fontSize: 12.5,
                height: 1.45,
                color: muted(context),
              ),
            ),
          ),
          if (pending.isEmpty)
            const EmptyState(
              icon: Icons.done_all_rounded,
              title: 'Tidak ada draf',
              message:
                  'Transaksi baru dari notifikasi myBCA akan muncul di sini untuk kamu tinjau.',
            )
          else
            for (final tx in pending)
              Padding(
                padding: const EdgeInsets.only(bottom: 20),
                child: _DraftRow(repo: repo, tx: tx),
              ),
          const ReceiptFoot('DRAF TERSIMPAN DI PERANGKAT INI'),
        ],
      ),
    );
  }
}

/// One draft as a highlighted receipt block: amount, meta lines, actions.
class _DraftRow extends StatelessWidget {
  const _DraftRow({required this.repo, required this.tx});

  final AppRepository repo;
  final Transaction tx;

  Future<void> _confirm(BuildContext context) async {
    try {
      await repo.confirm(tx);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Gagal konfirmasi: $e')));
      }
      return;
    }
    if (!context.mounted) return;
    showSuccessSnack(
      context,
      '${rupiah(tx.amount)} dikonfirmasi ke ${tx.category}.',
    );
  }

  Future<void> _dismiss(BuildContext context) async {
    try {
      await repo.dismiss(tx);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Gagal menghapus: $e')));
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
      child: Block(
        color: kDraft,
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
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
                        style: const TextStyle(
                          fontSize: 30,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.8,
                          height: 1.1,
                          color: kInk,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${formatDate(tx.occurredAt)} · ${formatTime(tx.occurredAt)}',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: kInk,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                SourcePill(
                  tx.sourceLabel,
                  positive: tx.source == TxSource.mybcaNotification,
                ),
              ],
            ),
            const SizedBox(height: 12),
            _MetaLine(label: 'Kategori', value: tx.category),
            if (tx.sourceCategory != null && tx.sourceCategory != tx.category)
              _MetaLine(label: 'myBCA', value: tx.sourceCategory!),
            if (tx.merchant != null)
              _MetaLine(label: 'Merchant', value: tx.merchant!),
            _MetaLine(
              label: 'Keyakinan parser',
              value: '${(tx.confidence * 100).round()}%',
              icon: tx.confidence >= 0.9
                  ? Icons.verified_outlined
                  : Icons.help_outline,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                OutlinedButton(
                  onPressed: () => _dismiss(context),
                  style: OutlinedButton.styleFrom(
                    backgroundColor: kDangerDeep,
                    foregroundColor: kPaper,
                    side: const BorderSide(color: kInk, width: 2),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    shape: const RoundedRectangleBorder(
                      borderRadius: BorderRadius.zero,
                    ),
                  ),
                  child: const Text(
                    'Hapus',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) =>
                          TransactionEditScreen(repo: repo, transaction: tx),
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    backgroundColor: kPaper,
                    foregroundColor: kInk,
                    side: const BorderSide(color: kInk, width: 2),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    shape: const RoundedRectangleBorder(
                      borderRadius: BorderRadius.zero,
                    ),
                  ),
                  child: const Text(
                    'Edit',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
                const Spacer(),
                FilledButton(
                  onPressed: () => _confirm(context),
                  style: FilledButton.styleFrom(
                    backgroundColor: kInk,
                    foregroundColor: kPaper,
                    side: const BorderSide(color: kInk, width: 2),
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    shape: const RoundedRectangleBorder(
                      borderRadius: BorderRadius.zero,
                    ),
                  ),
                  child: const Text(
                    'Konfirmasi',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Label/value line inside a draft block.
class _MetaLine extends StatelessWidget {
  const _MetaLine({required this.label, required this.value, this.icon});

  final String label;
  final String value;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      children: [
        if (icon != null) ...[
          Icon(icon, size: 14, color: kInk),
          const SizedBox(width: 4),
        ],
        SizedBox(
          width: 110,
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 11.5,
              color: kInk,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
              fontSize: 12.5,
              color: kInk,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    ),
  );
}
