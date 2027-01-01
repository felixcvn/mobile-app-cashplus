import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models.dart';
import '../native.dart';
import '../receipt_parser.dart';
import 'common.dart';

class TransactionEditScreen extends StatefulWidget {
  const TransactionEditScreen({
    super.key,
    required this.repo,
    this.transaction,
    this.initialDraft,
  });

  final AppRepository repo;
  final Transaction? transaction;

  /// Prefill from on-device receipt OCR; still requires manual save.
  final ReceiptDraft? initialDraft;

  @override
  State<TransactionEditScreen> createState() => _TransactionEditScreenState();
}

class _TransactionEditScreenState extends State<TransactionEditScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _amount;
  late final TextEditingController _merchant;
  late TxType _type;
  late String _category;
  late DateTime _occurredAt;
  bool _saving = false;

  Transaction? get _base => widget.transaction;

  @override
  void initState() {
    super.initState();
    final base = _base;
    final draft = base == null ? widget.initialDraft : null;
    _amount = TextEditingController(
      text: base == null ? (draft?.amount?.toString() ?? '') : '${base.amount}',
    );
    _merchant = TextEditingController(
      text: base?.merchant ?? draft?.merchant ?? '',
    );
    _type = base?.type ?? TxType.expense;
    _category = normalizeCategory(
      base?.category ?? draft?.category ?? 'Lainnya',
    );
    _occurredAt = base?.occurredAt ?? draft?.date ?? DateTime.now();
  }

  @override
  void dispose() {
    _amount.dispose();
    _merchant.dispose();
    super.dispose();
  }

  Future<void> _pickDateTime() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _occurredAt,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 1)),
      helpText: 'Tanggal transaksi',
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_occurredAt),
      helpText: 'Waktu transaksi',
    );
    if (time == null || !mounted) return;
    setState(() {
      _occurredAt = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
    });
  }

  Transaction _build(TxStatus status) {
    final base = _base;
    return Transaction(
      id: base?.id ?? newId(),
      amount: int.parse(_amount.text),
      type: _type,
      category: _category,
      sourceCategory: base?.sourceCategory,
      merchant: _merchant.text.trim().isEmpty ? null : _merchant.text.trim(),
      occurredAt: _occurredAt,
      source: base?.source ?? TxSource.manual,
      status: status,
      confidence: base?.confidence ?? 1.0,
      fingerprint: base?.fingerprint,
      createdAt: base?.createdAt ?? DateTime.now(),
    );
  }

  Future<void> _save({bool confirm = false}) async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final base = _base;
    final status = (base?.status == TxStatus.pendingReview)
        ? (confirm ? TxStatus.confirmed : TxStatus.pendingReview)
        : base?.status ?? TxStatus.confirmed;
    final tx = _build(status);
    try {
      if (base == null) {
        await widget.repo.addManual(tx);
      } else if (status == TxStatus.confirmed &&
          base.status == TxStatus.pendingReview) {
        await widget.repo.confirm(tx);
      } else {
        await widget.repo.save(tx);
      }
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Gagal menyimpan: $e')));
    }
  }

  Future<void> _delete() async {
    final base = _base;
    if (base == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus transaksi?'),
        content: Text(
          base.status == TxStatus.pendingReview
              ? 'Draf ini akan dihapus dan tidak muncul lagi dari notifikasi yang sama.'
              : 'Transaksi ini akan dihapus dari riwayat.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: kDanger,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    if (base.status == TxStatus.pendingReview) {
      await widget.repo.dismiss(base);
    } else {
      await widget.repo.delete(base);
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final base = _base;
    final isPending = base?.status == TxStatus.pendingReview;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          base == null
              ? (widget.initialDraft == null
                    ? 'Catat manual'
                    : 'Catat dari struk')
              : (isPending ? 'Edit draf' : 'Edit transaksi'),
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            if (base != null) ...[
              Wrap(
                spacing: 8,
                children: [
                  SourcePill(
                    base.sourceLabel,
                    positive: base.source == TxSource.mybcaNotification,
                  ),
                  if (base.sourceCategory != null)
                    SourcePill('myBCA: ${base.sourceCategory}'),
                ],
              ),
              const SizedBox(height: 16),
            ],
            SegmentedButton<TxType>(
              segments: const [
                ButtonSegment(
                  value: TxType.expense,
                  label: Text('Pengeluaran'),
                ),
                ButtonSegment(value: TxType.income, label: Text('Pemasukan')),
              ],
              selected: {_type},
              onSelectionChanged: (s) => setState(() => _type = s.first),
            ),
            const SizedBox(height: 20),
            SurfaceCard(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
              child: Column(
                children: [
                  TextFormField(
                    controller: _amount,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: groundText(context),
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Nominal',
                      prefixText: 'Rp ',
                      hintText: '20000',
                    ),
                    validator: (v) {
                      final n = int.tryParse(v ?? '');
                      if (n == null || n <= 0)
                        return 'Masukkan nominal lebih dari 0';
                      return null;
                    },
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<String>(
                    value: kCategories.contains(_category)
                        ? _category
                        : 'Lainnya',
                    dropdownColor: paper(context),
                    decoration: const InputDecoration(labelText: 'Kategori'),
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: groundText(context),
                    ),
                    items: [
                      for (final c in kCategories)
                        DropdownMenuItem(value: c, child: Text(c)),
                    ],
                    onChanged: (v) =>
                        setState(() => _category = v ?? 'Lainnya'),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _merchant,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Merchant (opsional)',
                      hintText: 'Kosongkan jika tidak tersedia',
                    ),
                  ),
                  const SizedBox(height: 14),
                  InkWell(
                    onTap: _pickDateTime,
                    child: InputDecorator(
                      decoration: const InputDecoration(
                        labelText: 'Waktu transaksi',
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.event_outlined, size: 18),
                          const SizedBox(width: 8),
                          Text(
                            '${formatDate(_occurredAt)} · ${formatTime(_occurredAt)}',
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            if (isPending) ...[
              OutlinedButton(
                onPressed: _saving ? null : () => _save(),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                ),
                child: const Text(
                  'Simpan draf',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              const SizedBox(height: 10),
              GradientButton(
                onPressed: _saving ? null : () => _save(confirm: true),
                child: const Text('Simpan & konfirmasi'),
              ),
            ] else
              GradientButton(
                onPressed: _saving ? null : () => _save(),
                child: Text(
                  base == null ? 'Simpan transaksi' : 'Simpan perubahan',
                ),
              ),
            if (base != null) ...[
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: _saving ? null : _delete,
                style: OutlinedButton.styleFrom(
                  backgroundColor: paper(context),
                  foregroundColor: kDanger,
                  side: const BorderSide(color: kInk, width: 2),
                ),
                icon: const Icon(Icons.delete_outline),
                label: const Text(
                  'Hapus transaksi',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
