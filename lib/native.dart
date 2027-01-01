import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'models.dart';

class NativeStatus {
  final bool enabled;
  final bool onboarded;

  /// "light", "dark" or "system".
  final String theme;
  const NativeStatus({
    required this.enabled,
    required this.onboarded,
    this.theme = 'system',
  });
}

class NativeApi {
  static const _channel = MethodChannel('id.rapicash/native');

  static bool get supported => !kIsWeb && Platform.isAndroid;

  static void onTransactionsChanged(VoidCallback callback) {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'transactionsChanged') callback();
      return null;
    });
  }

  static Future<NativeStatus> status() async {
    final raw = await _channel.invokeMethod<String>('status');
    final j = jsonDecode(raw ?? '{}') as Map<String, dynamic>;
    return NativeStatus(
      enabled: j['enabled'] as bool? ?? false,
      onboarded: j['onboarded'] as bool? ?? false,
      theme: j['theme'] as String? ?? 'system',
    );
  }

  static Future<void> setTheme(String mode) =>
      _channel.invokeMethod('setTheme', {'mode': mode});

  static Future<void> openNotificationSettings() =>
      _channel.invokeMethod('openNotificationSettings');

  static Future<void> requestPostNotifications() =>
      _channel.invokeMethod('requestPostNotifications');

  static Future<List<Transaction>> listTransactions() async =>
      decodeTransactions(
        await _channel.invokeMethod<String>('listTransactions') ?? '[]',
      );

  static Future<void> update(Transaction tx) => _channel.invokeMethod(
    'updateTransaction',
    {'json': jsonEncode(tx.toJson())},
  );

  static Future<void> dismiss(String id) =>
      _channel.invokeMethod('dismissTransaction', {'id': id});

  static Future<void> delete(String id) =>
      _channel.invokeMethod('deleteTransaction', {'id': id});

  static Future<void> markOnboarded() => _channel.invokeMethod('markOnboarded');

  static Future<Map<String, DateTime>> listTombstones() async {
    final raw = await _channel.invokeMethod<String>('listTombstones') ?? '{}';
    final j = jsonDecode(raw) as Map<String, dynamic>;
    return {
      for (final e in j.entries)
        e.key: DateTime.fromMillisecondsSinceEpoch(
          (e.value as num).toInt(),
          isUtc: true,
        ),
    };
  }

  /// Replaces the local ledger with a cloud-merged snapshot, preserving updatedAt.
  static Future<void> applySync(
    List<Transaction> transactions,
    Map<String, DateTime> tombstones,
  ) => _channel.invokeMethod('applySync', {
    'transactions': jsonEncode(transactions.map((t) => t.toJson()).toList()),
    'tombstones': jsonEncode({
      for (final e in tombstones.entries)
        e.key: e.value.toUtc().millisecondsSinceEpoch,
    }),
  });

  static Future<void> clearTombstones(Set<String> ids) =>
      _channel.invokeMethod('clearTombstones', {'ids': ids.toList()});

  /// Returns true when a cache owned by a different account was wiped.
  static Future<bool> ensureOwner(String uid) async =>
      await _channel.invokeMethod<bool>('ensureOwner', {'uid': uid}) ?? false;

  static Future<void> clearForSignOut() =>
      _channel.invokeMethod('clearForSignOut');

  static Future<void> deleteAllData() => _channel.invokeMethod('deleteAllData');

  static Future<List<Bill>> listBills() async =>
      decodeBills(await _channel.invokeMethod<String>('listBills'));

  static Future<void> saveBills(List<Bill> bills) =>
      _channel.invokeMethod('saveBills', {'json': encodeBills(bills)});
}

class AppRepository extends ChangeNotifier {
  List<Transaction> transactions = const [];
  List<Bill> bills = const [];
  bool loading = true;
  bool enabled = false;
  bool onboarded = false;

  /// "light", "dark" or "system"; mirrored from the native store.
  String themeMode = 'system';
  String? error;

  /// Fired after a local mutation (or native draft insert) so cloud sync can push it.
  VoidCallback? onLocalChange;

  List<Transaction> get pending =>
      transactions.where((t) => t.status == TxStatus.pendingReview).toList()
        ..sort((a, b) => b.occurredAt.compareTo(a.occurredAt));

  List<Transaction> get confirmed =>
      transactions.where((t) => t.status == TxStatus.confirmed).toList()
        ..sort((a, b) => b.occurredAt.compareTo(a.occurredAt));

  AppRepository() {
    if (NativeApi.supported) {
      NativeApi.onTransactionsChanged(() async {
        if (loading) return;
        await refresh();
        onLocalChange?.call();
      });
    }
  }

  Future<void> refresh() async {
    if (!NativeApi.supported) {
      loading = false;
      error =
          'Cash+ hanya berjalan di Android. Jalankan di emulator/perangkat Android.';
      notifyListeners();
      return;
    }
    try {
      final status = await NativeApi.status();
      final txs = await NativeApi.listTransactions();
      final bills = await NativeApi.listBills();
      transactions = txs;
      this.bills = bills;
      enabled = status.enabled;
      onboarded = status.onboarded;
      themeMode = status.theme;
      error = null;
    } catch (e) {
      error = 'Gagal membaca data lokal: $e';
    }
    loading = false;
    notifyListeners();
  }

  /// Saves the display mode and repaints immediately.
  Future<void> setThemeMode(String mode) async {
    themeMode = mode;
    notifyListeners();
    if (NativeApi.supported) await NativeApi.setTheme(mode);
  }

  Future<void> openNotificationSettings() async {
    if (!NativeApi.supported) return;
    await NativeApi.openNotificationSettings();
  }

  Future<void> markOnboarded() async {
    if (NativeApi.supported) await NativeApi.markOnboarded();
    onboarded = true;
    notifyListeners();
  }

  Future<void> _mutated() async {
    await refresh();
    onLocalChange?.call();
  }

  Future<void> confirm(Transaction tx) async {
    await NativeApi.update(tx.copyWith(status: TxStatus.confirmed));
    await _mutated();
  }

  Future<void> save(Transaction tx) async {
    await NativeApi.update(tx);
    await _mutated();
  }

  Future<void> addManual(Transaction tx) async {
    await NativeApi.update(tx);
    await _mutated();
  }

  /// Saves the whole bill list, then lets cloud sync pick it up.
  Future<void> saveBills(List<Bill> bills) async {
    await NativeApi.saveBills(bills);
    this.bills = bills;
    notifyListeners();
    onLocalChange?.call();
  }

  Future<void> dismiss(Transaction tx) async {
    await NativeApi.dismiss(tx.id);
    await _mutated();
  }

  Future<void> delete(Transaction tx) async {
    await NativeApi.delete(tx.id);
    await _mutated();
  }

  Future<void> deleteAllData() async {
    await NativeApi.deleteAllData();
    await refresh();
  }
}
