import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rapicash/auth.dart';
import 'package:rapicash/main.dart';
import 'package:rapicash/models.dart';
import 'package:rapicash/native.dart';
import 'package:rapicash/sync.dart';

import 'fakes.dart';

void main() {
  final t0 = DateTime.utc(2026, 5, 1, 10);
  final t1 = t0.add(const Duration(minutes: 1));

  Bill bill({
    String id = 'b1',
    int amount = 250000,
    int year = 2026,
    int month = 2,
    int day = 31,
    String? note,
    DateTime? paidAt,
    DateTime? updatedAt,
  }) => Bill(
    id: id,
    label: 'GoPayLater',
    amount: amount,
    dueYear: year,
    dueMonth: month,
    dueDay: day,
    note: note,
    paidAt: paidAt,
    createdAt: t0,
    updatedAt: updatedAt ?? t0,
  );

  test('clampDay keeps the last valid day of short months', () {
    expect(clampDay(2026, 2, 31), 28);
    expect(clampDay(2028, 2, 31), 29);
    expect(clampDay(2026, 4, 31), 30);
    expect(clampDay(2026, 1, 15), 15);
  });

  test('dueStatus distinguishes overdue, today and upcoming', () {
    final today = DateTime(2026, 2, 10);
    expect(dueStatus(bill(day: 9), today), DueStatus.overdue);
    expect(dueStatus(bill(day: 10), today), DueStatus.today);
    expect(dueStatus(bill(day: 25), today), DueStatus.upcoming);
    expect(dueLabel(bill(day: 9), today), 'Terlambat 1 hari');
    expect(dueLabel(bill(day: 10), today), 'Jatuh tempo hari ini');
    expect(dueLabel(bill(day: 25), today), '15 hari lagi');
  });

  test('bill json round-trips and drops blank notes', () {
    final b = bill(note: 'Angsuran ke 3', paidAt: t1);
    final back = Bill.fromJson(b.toJson());
    expect(back.label, 'GoPayLater');
    expect(back.amount, 250000);
    expect(back.note, 'Angsuran ke 3');
    expect(back.paidAt, isNotNull);
    expect(Bill.fromJson(bill(note: '   ').toJson()).note, isNull);
  });

  test('mergeBills picks whichever list was updated most recently', () {
    final local = [bill(id: 'a', updatedAt: t1)];
    final remote = [bill(id: 'b', updatedAt: t0)];
    expect(mergeBills(local, remote).single.id, 'a');
    expect(mergeBills(remote, local).single.id, 'a');
  });

  testWidgets('add a bill through the form and mark it paid', (tester) async {
    final repo = AppRepository()
      ..loading = false
      ..onboarded = true
      ..enabled = true;
    const channel = MethodChannel('id.rapicash/native');
    final saved = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'saveBills')
            saved.add((call.arguments as Map)['json'] as String);
          if (call.method == 'listBills') return saved.last;
          return null;
        });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
      repo.dispose();
    });

    final auth = AuthController(
      FakeAuthApi(
        initial: const AuthUser(uid: 'u1', email: 'u1@example.com'),
      ),
    );
    await auth.initialized;
    final sync = SyncController(
      repo: repo,
      auth: auth,
      backend: FakeCloudBackend(),
      local: FakeLocalStore(),
    );
    addTearDown(() {
      sync.dispose();
      auth.dispose();
    });

    await tester.pumpWidget(
      MaterialApp(
        home: HomeShell(repo: repo, auth: auth, sync: sync),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cicilan').last);
    await tester.pumpAndSettle();
    expect(find.text('Belum ada cicilan'), findsOneWidget);

    // Only the floating glass button adds a bill, same look as "Catat".
    expect(find.text('Catat'), findsNothing);
    await tester.tap(find.text('Tambah'));
    await tester.pumpAndSettle();
    expect(find.text('Simpan cicilan'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).at(0), 'GoPayLater');
    await tester.enterText(find.byType(TextFormField).at(1), '250000');
    await tester.ensureVisible(find.text('Simpan cicilan'));
    await tester.tap(find.text('Simpan cicilan'));
    await tester.pumpAndSettle();

    final bills = decodeBills(saved.single);
    expect(bills.single.label, 'GoPayLater');
    expect(bills.single.amount, 250000);
    expect(repo.bills, hasLength(1));

    expect(find.text('Rp250.000'), findsNWidgets(2));
    await tester.tap(find.text('Tandai lunas'));
    await tester.pumpAndSettle();
    expect(repo.bills.single.isPaid, isTrue);
    expect(find.text('Semua tagihan lunas.'), findsOneWidget);
  });
}
