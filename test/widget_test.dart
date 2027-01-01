import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rapicash/auth.dart';
import 'package:rapicash/main.dart';
import 'package:rapicash/models.dart';
import 'package:rapicash/native.dart';
import 'package:rapicash/receipt_parser.dart';
import 'package:rapicash/receipt_scanner.dart';
import 'package:rapicash/sync.dart';
import 'package:rapicash/ui/auth.dart';
import 'package:rapicash/ui/common.dart';
import 'package:rapicash/ui/dashboard.dart';
import 'package:rapicash/ui/history.dart';
import 'package:rapicash/ui/onboarding.dart';
import 'package:rapicash/ui/review.dart';
import 'package:rapicash/ui/splash.dart';
import 'package:rapicash/ui/transaction_edit.dart';

import 'fakes.dart';

Transaction _tx({
  required int amount,
  required TxStatus status,
  String category = 'Bisnis',
  TxType type = TxType.expense,
}) => Transaction(
  id: '$amount-$status-$category',
  amount: amount,
  type: type,
  category: category,
  occurredAt: DateTime.now(),
  source: TxSource.mybcaNotification,
  status: status,
  confidence: 0.95,
  createdAt: DateTime.now(),
);

AppRepository _repo(List<Transaction> txs) {
  final repo = AppRepository()
    ..loading = false
    ..onboarded = true
    ..enabled = true
    ..transactions = txs;
  return repo;
}

void main() {
  testWidgets('dashboard shows confirmed total and pending banner', (
    tester,
  ) async {
    final repo = _repo([
      _tx(amount: 20000, status: TxStatus.confirmed),
      _tx(amount: 5000, status: TxStatus.pendingReview, category: 'Belanja'),
      _tx(
        amount: 90000,
        status: TxStatus.confirmed,
        type: TxType.income,
        category: 'Transfer',
      ),
    ]);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DashboardScreen(repo: repo, onOpenReview: () {}),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Rp20.000'), findsWidgets);
    expect(find.text('1 transaksi perlu dikonfirmasi'), findsOneWidget);
    expect(find.text('Belum ada pengeluaran terkunci'), findsNothing);
  });

  testWidgets('review shows draft amount and actions', (tester) async {
    final repo = _repo([_tx(amount: 20000, status: TxStatus.pendingReview)]);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: ReviewScreen(repo: repo)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('−Rp20.000'), findsOneWidget);
    expect(find.text('Konfirmasi'), findsOneWidget);
    expect(find.text('Hapus'), findsOneWidget);
  });

  testWidgets('confirming draft shows green success snackbar near top', (
    tester,
  ) async {
    final tx = _tx(amount: 20000, status: TxStatus.pendingReview);
    final repo = _repo([tx]);
    const channel = MethodChannel('id.rapicash/native');
    String? savedJson;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'updateTransaction') {
            savedJson = (call.arguments as Map)['json'] as String?;
          }
          if (call.method == 'listTransactions') return '[]';
          if (call.method == 'status')
            return '{"enabled":true,"onboarded":true}';
          return null;
        });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: ReviewScreen(repo: repo)),
      ),
    );

    await tester.tap(find.text('Konfirmasi'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(
      (jsonDecode(savedJson!) as Map<String, dynamic>)['status'],
      'confirmed',
    );
    final snackBar = tester.widget<SnackBar>(find.byType(SnackBar));
    expect(snackBar.backgroundColor, kSuccess);
    expect(snackBar.behavior, SnackBarBehavior.floating);
    expect(tester.getTopLeft(find.byType(SnackBar)).dy, lessThan(150));
    expect(find.text('Rp20.000 dikonfirmasi ke Bisnis.'), findsOneWidget);
  });

  testWidgets('onboarding asks for notification access', (tester) async {
    final repo = _repo(const [])..enabled = false;
    await tester.pumpWidget(MaterialApp(home: OnboardingScreen(repo: repo)));
    await tester.pumpAndSettle();

    expect(find.text('Aktifkan akses notifikasi'), findsOneWidget);
  });

  testWidgets('navigation bar switches tabs and shows pending badge', (
    tester,
  ) async {
    final repo = _repo(const []);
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
      repo.dispose();
    });
    repo.transactions = [_tx(amount: 20000, status: TxStatus.pendingReview)];

    await tester.pumpWidget(
      MaterialApp(
        home: HomeShell(repo: repo, auth: auth, sync: sync),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(Badge), findsOneWidget);
    expect(find.text('Tambah'), findsNothing);
    expect(find.text('Catat'), findsNothing);

    await tester.tap(find.text('Tinjau').last);
    await tester.pumpAndSettle();
    expect(find.text('Perlu dikonfirmasi'), findsOneWidget);
    expect(find.text('Catat'), findsOneWidget);
  });

  testWidgets('HomeShell switches tabs without parent data errors', (
    tester,
  ) async {
    final repo = _repo(const []);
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
      repo.dispose();
    });
    await tester.pumpWidget(
      MaterialApp(
        home: HomeShell(repo: repo, auth: auth, sync: sync),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Atur').last);
    await tester.pumpAndSettle();

    expect(find.text('Pengaturan'), findsOneWidget);
    expect(find.text('u1@example.com'), findsOneWidget);
    expect(find.text('Keluar'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Beranda').last);
    await tester.pumpAndSettle();
    expect(find.text('Total Pengeluaran Bulan Ini'), findsOneWidget);
  });

  testWidgets('login is required before HomeShell and sign-in starts sync', (
    tester,
  ) async {
    final repo = _repo(const []);
    final fake = FakeAuthApi();
    final auth = AuthController(fake);
    await auth.initialized;
    final cloud = FakeCloudBackend();
    final local = FakeLocalStore()..transactions = [makeTx(id: 'local')];
    final sync = SyncController(
      repo: repo,
      auth: auth,
      backend: cloud,
      local: local,
    );

    await tester.pumpWidget(RapiCashApp(repo: repo, auth: auth, sync: sync));
    await tester.pumpAndSettle();

    expect(find.textContaining('Masuk ke'), findsOneWidget);
    expect(find.text('Lanjutkan dengan Google'), findsOneWidget);
    expect(find.text('Beranda'), findsNothing);

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'u@example.com');
    await tester.enterText(fields.at(1), 'password123');
    await tester.ensureVisible(find.text('Masuk'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();

    expect(find.text('Beranda'), findsOneWidget);
    expect(local.owner, 'uid-u@example.com');
    expect(cloud.data['uid-u@example.com']!.containsKey('local'), isTrue);
  });

  testWidgets('register validates fields then calls auth service', (
    tester,
  ) async {
    final fake = FakeAuthApi();
    final auth = AuthController(fake);
    await auth.initialized;
    addTearDown(auth.dispose);

    await tester.pumpWidget(MaterialApp(home: AuthScreen(auth: auth)));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Daftar'));
    await tester.tap(find.text('Daftar'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Buat akun'), findsOneWidget);

    await tester.ensureVisible(find.text('Daftar'));
    await tester.tap(find.text('Daftar'));
    await tester.pumpAndSettle();
    expect(find.text('Nama wajib diisi.'), findsOneWidget);
    expect(fake.registerCalls, 0);

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Budi');
    await tester.enterText(fields.at(1), 'budi@example.com');
    await tester.enterText(fields.at(2), 'rahasia123');
    await tester.enterText(fields.at(3), 'rahasia123');
    await tester.ensureVisible(find.text('Daftar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Daftar'));
    await tester.pumpAndSettle();

    expect(fake.registerCalls, 1);
    expect(fake.lastName, 'Budi');
    expect(fake.lastEmail, 'budi@example.com');
    expect(auth.user?.email, 'budi@example.com');
  });

  testWidgets('scan receipt opens prefilled edit form and saves as manual', (
    tester,
  ) async {
    final repo = _repo(const []);
    const channel = MethodChannel('id.rapicash/native');
    String? savedJson;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'updateTransaction') {
            savedJson = (call.arguments as Map)['json'] as String?;
          }
          if (call.method == 'listTransactions') return '[]';
          if (call.method == 'status')
            return '{"enabled":true,"onboarded":true}';
          return null;
        });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HistoryScreen(
            repo: repo,
            scanReceipt: (source) async {
              expect(source, ReceiptSource.gallery);
              return ReceiptDraft(
                amount: 25000,
                merchant: 'Indomaret',
                date: DateTime(2026, 12, 15),
                category: 'Belanja',
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Scan struk'));
    await tester.tap(find.text('Scan struk'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pilih dari galeri'));
    await tester.pumpAndSettle();

    expect(find.text('Catat dari struk'), findsOneWidget);
    expect(find.text('25000'), findsOneWidget);
    expect(find.text('Indomaret'), findsOneWidget);
    expect(find.text('Belanja'), findsWidgets);

    await tester.ensureVisible(find.text('Simpan transaksi'));
    await tester.tap(find.text('Simpan transaksi'));
    await tester.pumpAndSettle();

    expect(savedJson, isNotNull);
    final saved = jsonDecode(savedJson!) as Map<String, dynamic>;
    expect(saved['amount'], 25000);
    expect(saved['merchant'], 'Indomaret');
    expect(saved['category'], 'Belanja');
    expect(saved['source'], 'manual');
    expect(saved['status'], 'confirmed');
  });

  testWidgets('scan receipt handles unreadable text without opening form', (
    tester,
  ) async {
    final repo = _repo(const []);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HistoryScreen(
            repo: repo,
            scanReceipt: (_) async => const ReceiptDraft(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Scan struk'));
    await tester.tap(find.text('Scan struk'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ambil foto struk'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Struk tidak terbaca jelas'), findsOneWidget);
    expect(find.text('Catat dari struk'), findsNothing);
  });

  testWidgets('dashboard renders recommendation section for range', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 3200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repo = _repo([
      _tx(amount: 20000, status: TxStatus.confirmed, category: 'Makan & Minum'),
    ]);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DashboardScreen(repo: repo, onOpenReview: () {}),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('REKOMENDASI'), findsOneWidget);
    expect(find.textContaining('Makan & Minum paling boros'), findsOneWidget);
  });

  testWidgets('edit screen prefilled draft keeps manual source', (
    tester,
  ) async {
    final repo = _repo(const []);
    await tester.pumpWidget(
      MaterialApp(
        home: TransactionEditScreen(
          repo: repo,
          initialDraft: ReceiptDraft(
            amount: 15000,
            merchant: 'Warung',
            date: DateTime(2026, 12, 1),
            category: 'Makan & Minum',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Catat dari struk'), findsOneWidget);
    expect(find.text('15000'), findsOneWidget);
  });

  testWidgets('splash shows logo and wordmark then settles', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: SplashScreen()));
    expect(find.text('Cash+'), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Cash+'), findsOneWidget);
  });

  testWidgets('Google button signs in through the auth service', (
    tester,
  ) async {
    final fake = FakeAuthApi();
    final auth = AuthController(fake);
    await auth.initialized;
    addTearDown(auth.dispose);

    await tester.pumpWidget(MaterialApp(home: AuthScreen(auth: auth)));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Lanjutkan dengan Google'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lanjutkan dengan Google'));
    await tester.pumpAndSettle();

    expect(fake.googleCalls, 1);
    expect(auth.user?.isGoogle, isTrue);
    expect(auth.user?.uid, 'uid-google');
  });
}
