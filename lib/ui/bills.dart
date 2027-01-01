import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models.dart';
import '../native.dart';
import 'common.dart';

class BillsScreen extends StatelessWidget {
  const BillsScreen({super.key, required this.repo});

  final AppRepository repo;

  Future<void> _edit(BuildContext context, [Bill? bill]) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => BillEditScreen(repo: repo, bill: bill),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final open = repo.bills.where((b) => !b.isPaid).toList()
      ..sort((a, b) => a.dueDate.compareTo(b.dueDate));
    final paid = repo.bills.where((b) => b.isPaid).toList()
      ..sort((a, b) => b.paidAt!.compareTo(a.paidAt!));
    final totalOpen = open.fold<int>(0, (sum, b) => sum + b.amount);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
      children: [
        const ReceiptHead(
          title: 'Cicilan',
          sub: 'Pantau tagihan paylater dan kartu kredit',
        ),
        const SizedBox(height: 16),
        if (repo.bills.isEmpty)
          const EmptyState(
            icon: Icons.event_repeat_rounded,
            title: 'Belum ada cicilan',
            message:
                'Tambahkan GoPayLater, ShopeePinjam, YUP, atau tagihan lainnya '
                'beserta tanggal jatuh temponya.',
          )
        else ...[
          Block(
            color: open.isEmpty ? kIncome : kDangerDeep,
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Total tagihan belum dibayar',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                    color: kPaper,
                  ),
                ),
                const SizedBox(height: 6),
                FittedBox(
                  alignment: Alignment.centerLeft,
                  fit: BoxFit.scaleDown,
                  child: Text(
                    rupiah(totalOpen),
                    style: const TextStyle(
                      fontSize: 38,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -1.2,
                      height: 1.05,
                      color: kPaper,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                if (open.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    '${open.length} tagihan menunggu',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: kPaper,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SectionLabel('Perlu dibayar'),
          if (open.isEmpty)
            const Padding(
              padding: EdgeInsets.fromLTRB(4, 0, 4, 4),
              child: Text(
                'Semua tagihan lunas.',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
              ),
            )
          else
            for (final b in open)
              Padding(
                padding: const EdgeInsets.only(bottom: 20),
                child: _BillLine(
                  repo: repo,
                  bill: b,
                  today: now,
                  onEdit: () => _edit(context, b),
                ),
              ),
          if (paid.isNotEmpty) ...[
            const SectionLabel('Riwayat'),
            Block(
              color: paper(context),
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (final b in paid)
                    _BillLine(
                      repo: repo,
                      bill: b,
                      today: now,
                      onEdit: () => _edit(context, b),
                      shadow: false,
                    ),
                ],
              ),
            ),
          ],
        ],
        const SizedBox(height: 28),
        const ReceiptFoot('TAGIHAN TERSIMPAN DI PERANGKAT INI'),
      ],
    );
  }
}

/// One bill as a receipt line: label, due date, amount right-aligned, actions.
class _BillLine extends StatelessWidget {
  const _BillLine({
    required this.repo,
    required this.bill,
    required this.today,
    required this.onEdit,
    this.shadow = true,
  });

  final AppRepository repo;
  final Bill bill;
  final DateTime today;
  final VoidCallback onEdit;

  /// False inside an outlined group so blocks do not nest.
  final bool shadow;

  Future<void> _markPaid(BuildContext context) async {
    final updated = repo.bills
        .map((b) => b.id == bill.id ? b.copyWith(paidAt: DateTime.now()) : b)
        .toList();
    try {
      await repo.saveBills(updated);
      if (context.mounted)
        showSuccessSnack(context, '${bill.label} ditandai lunas.');
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Gagal menandai lunas: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = dueStatus(bill, today);
    final ink = groundText(context);
    final (badgeText, badgeColor) = switch (status) {
      DueStatus.overdue => (dueLabel(bill, today), kInk),
      DueStatus.today => (dueLabel(bill, today), kHighlight),
      DueStatus.upcoming => (dueLabel(bill, today), kDraft),
    };
    final sub = bill.isPaid
        ? 'Lunas ${formatDate(bill.paidAt!)}'
        : 'Jatuh tempo ${formatDate(bill.dueDate)}';
    return Block(
      color: paper(context),
      shadow: shadow,
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: InkWell(
                  onTap: onEdit,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        bill.label,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: ink,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        sub,
                        style: TextStyle(
                          fontSize: 12,
                          color: muted(context),
                          height: 1.3,
                        ),
                      ),
                      if (bill.note != null)
                        Text(
                          bill.note!,
                          style: TextStyle(
                            fontSize: 12,
                            color: muted(context),
                            height: 1.3,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      rupiah(bill.amount),
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: ink,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  if (!bill.isPaid)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: badgeColor,
                        border: Border.all(color: kInk, width: 2),
                      ),
                      child: Text(
                        badgeText,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: status == DueStatus.overdue ? kPaper : kInk,
                        ),
                      ),
                    )
                  else
                    const SourcePill('Lunas', positive: true),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              if (!bill.isPaid)
                FilledButton.icon(
                  onPressed: () => _markPaid(context),
                  style: FilledButton.styleFrom(
                    backgroundColor: kIncome,
                    foregroundColor: kInk,
                    iconColor: kInk,
                    side: const BorderSide(color: kInk, width: 2),
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 14,
                    ),
                    shape: const RoundedRectangleBorder(
                      borderRadius: BorderRadius.zero,
                    ),
                  ),
                  icon: const Icon(Icons.check_rounded, size: 18),
                  label: const Text(
                    'Tandai lunas',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                )
              else
                const SizedBox.shrink(),
              const Spacer(),
              OutlinedButton(
                onPressed: onEdit,
                style: OutlinedButton.styleFrom(
                  backgroundColor: paper(context),
                  foregroundColor: kInk,
                  side: const BorderSide(color: kInk, width: 2),
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 14,
                  ),
                  shape: const RoundedRectangleBorder(
                    borderRadius: BorderRadius.zero,
                  ),
                ),
                child: const Text(
                  'Edit',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class BillEditScreen extends StatefulWidget {
  const BillEditScreen({super.key, required this.repo, this.bill});

  final AppRepository repo;
  final Bill? bill;

  @override
  State<BillEditScreen> createState() => _BillEditScreenState();
}

class _BillEditScreenState extends State<BillEditScreen> {
  AppRepository get repo => widget.repo;
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _label;
  late final TextEditingController _amount;
  late final TextEditingController _note;
  late DateTime _due;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final b = widget.bill;
    _label = TextEditingController(text: b?.label ?? '');
    _amount = TextEditingController(text: b == null ? '' : '${b.amount}');
    _note = TextEditingController(text: b?.note ?? '');
    _due = b?.dueDate ?? DateTime.now();
  }

  @override
  void dispose() {
    _label.dispose();
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickDue() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _due,
      firstDate: DateTime(2020),
      lastDate: DateTime(DateTime.now().year + 5),
      helpText: 'Tanggal jatuh tempo',
    );
    if (picked != null && mounted) setState(() => _due = picked);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final base = widget.bill;
    final note = _note.text.trim();
    final bill = base == null
        ? Bill(
            id: newId(),
            label: _label.text.trim(),
            amount: int.parse(_amount.text),
            dueYear: _due.year,
            dueMonth: _due.month,
            dueDay: _due.day,
            note: note.isEmpty ? null : note,
            createdAt: DateTime.now(),
            updatedAt: DateTime.now(),
          )
        : base.copyWith(
            label: _label.text.trim(),
            amount: int.parse(_amount.text),
            dueYear: _due.year,
            dueMonth: _due.month,
            dueDay: _due.day,
            note: note.isEmpty ? null : note,
          );
    final list = repo.bills.toList();
    final idx = list.indexWhere((b) => b.id == bill.id);
    if (idx >= 0) {
      list[idx] = bill;
    } else {
      list.add(bill);
    }
    try {
      await repo.saveBills(list);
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
    final base = widget.bill;
    if (base == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus cicilan?'),
        content: const Text('Tagihan ini akan dihapus dari daftar cicilanmu.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: kDangerDeep,
              foregroundColor: kPaper,
              side: const BorderSide(color: kInk, width: 2),
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await repo.saveBills(repo.bills.where((b) => b.id != base.id).toList());
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Gagal menghapus: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final base = widget.bill;
    return Scaffold(
      appBar: AppBar(
        title: Text(base == null ? 'Tambah cicilan' : 'Edit cicilan'),
      ),
      body: ReceiptPaper(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              SurfaceCard(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
                child: Column(
                  children: [
                    TextFormField(
                      controller: _label,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Jenis tagihan',
                        hintText: 'Contoh: GoPayLater, ShopeePinjam',
                      ),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'Masukkan jenis tagihan'
                          : null,
                    ),
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          for (final p in kBillPlatforms)
                            GlassChip(
                              label: p,
                              selected: _label.text == p,
                              onTap: () => setState(() => _label.text = p),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _amount,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: groundText(context),
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Nominal tagihan bulan ini',
                        prefixText: 'Rp ',
                        hintText: '250000',
                      ),
                      validator: (v) {
                        final n = int.tryParse(v ?? '');
                        if (n == null || n <= 0)
                          return 'Masukkan nominal lebih dari 0';
                        return null;
                      },
                    ),
                    const SizedBox(height: 14),
                    InkWell(
                      onTap: _pickDue,
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'Tanggal jatuh tempo',
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.event_outlined, size: 18),
                            const SizedBox(width: 8),
                            Text(formatDate(_due)),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _note,
                      decoration: const InputDecoration(
                        labelText: 'Catatan (opsional)',
                        hintText: 'Periode atau angsuran ke berapa',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              GradientButton(
                onPressed: _saving ? null : _save,
                child: Text(
                  base == null ? 'Simpan cicilan' : 'Simpan perubahan',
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
                  label: const Text('Hapus cicilan'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
