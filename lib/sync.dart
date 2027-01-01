import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart'
    show CollectionReference, FirebaseFirestore;
import 'package:firebase_core/firebase_core.dart' show FirebaseException;
import 'package:flutter/foundation.dart';

import 'auth.dart';
import 'models.dart';
import 'native.dart';

class LocalSnapshot {
  const LocalSnapshot({
    required this.transactions,
    required this.tombstones,
    this.bills = const [],
  });
  final List<Transaction> transactions;
  final Map<String, DateTime> tombstones;
  final List<Bill> bills;
}

/// Whole-document LWW for the single `bills` doc: newest `updatedAt` wins.
List<Bill> mergeBills(List<Bill> local, List<Bill> remote) {
  DateTime newest(List<Bill> bills) => bills.fold(
    DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
    (m, b) => b.updatedAt.isAfter(m) ? b.updatedAt : m,
  );
  return newest(remote).isAfter(newest(local)) ? remote : local;
}

class SyncPlan {
  const SyncPlan({
    required this.transactions,
    required this.tombstones,
    required this.clearTombstones,
    required this.upserts,
    required this.downloaded,
  });

  /// Alive transactions after merging local + remote.
  final List<Transaction> transactions;

  /// Every deletion that must be reflected locally (pending + remote tombstones).
  final Map<String, DateTime> tombstones;

  /// Local tombstones safe to drop once [upserts] are stored in the cloud.
  final Set<String> clearTombstones;

  /// Firestore docs to write under `users/{uid}/transactions/{id}`.
  final Map<String, Map<String, dynamic>> upserts;

  /// Remote records applied over local ones.
  final int downloaded;
}

class _Remote {
  const _Remote._({this.tx, this.deletedAt, this.expired = false});
  final Transaction? tx;
  final DateTime? deletedAt;
  final bool expired;

  bool get isDeleted => deletedAt != null;
}

Map<String, dynamic> _tombstoneDoc(String id, DateTime at) => {
  'id': id,
  'deleted': true,
  'updatedAt': at.toUtc().toIso8601String(),
};

DateTime? _parseTime(dynamic value) =>
    value is String ? DateTime.tryParse(value)?.toUtc() : null;

_Remote? _parseRemote(String id, Map<String, dynamic> raw, DateTime now) {
  if (raw['deleted'] == true) {
    final at = _parseTime(raw['updatedAt']);
    return at == null ? null : _Remote._(deletedAt: at);
  }
  try {
    final tx = Transaction.fromJson({'id': id, ...raw});
    if (isExpiredDismissed(tx, now)) {
      // PRD §8 TTL: treat expired dismissed drafts as deleted everywhere.
      return _Remote._(deletedAt: tx.updatedAt, expired: true);
    }
    return _Remote._(tx: tx);
  } catch (_) {
    return null;
  }
}

/// Pure last-write-wins merge. Deterministic, no I/O, unit-tested.
SyncPlan planSync({
  required List<Transaction> local,
  required Map<String, DateTime> tombstones,
  required Map<String, Map<String, dynamic>> remote,
  DateTime? now,
}) {
  final clock = now ?? DateTime.now();
  final remoteStates = <String, _Remote>{};
  final upserts = <String, Map<String, dynamic>>{};

  remote.forEach((id, raw) {
    final state = _parseRemote(id, raw, clock);
    if (state == null) return;
    remoteStates[id] = state;
    if (state.expired) upserts[id] = _tombstoneDoc(id, clock);
  });

  final localById = {for (final t in local) t.id: t};
  final localTombs = {
    for (final e in tombstones.entries) e.key: e.value.toUtc(),
  };
  final ids = <String>{
    ...localById.keys,
    ...localTombs.keys,
    ...remoteStates.keys,
  };

  final merged = <String, Transaction>{};
  final deleted = <String, DateTime>{};
  var downloaded = 0;

  void pushAlive(Transaction tx) {
    merged[tx.id] = tx;
    upserts[tx.id] = {...tx.toJson(), 'deleted': false};
  }

  void pushDeleted(String id, DateTime at) {
    final utc = at.toUtc();
    deleted[id] = utc;
    upserts[id] = _tombstoneDoc(id, utc);
  }

  for (final id in ids) {
    var lTx = localById[id];
    var lDel = localTombs[id];
    if (lTx != null && lDel != null) {
      if (!lDel.isBefore(lTx.updatedAt)) {
        lTx = null;
      } else {
        lDel = null;
      }
    }
    final r = remoteStates[id];
    final rTx = r?.tx;
    final rDel = r?.deletedAt;

    if (lTx != null) {
      if (rTx != null) {
        if (rTx.updatedAt.isAfter(lTx.updatedAt)) {
          merged[id] = rTx;
          downloaded++;
        } else {
          merged[id] = lTx;
          if (lTx.updatedAt.isAfter(rTx.updatedAt)) pushAlive(lTx);
        }
      } else if (rDel != null) {
        // Remote delete wins on ties; a strictly newer local edit resurrects it.
        if (lTx.updatedAt.isAfter(rDel)) {
          merged[id] = lTx;
          pushAlive(lTx);
        } else {
          deleted[id] = rDel;
        }
      } else {
        merged[id] = lTx;
        pushAlive(lTx);
      }
    } else if (lDel != null) {
      if (rTx != null) {
        if (rTx.updatedAt.isAfter(lDel)) {
          merged[id] = rTx;
          downloaded++;
        } else {
          pushDeleted(id, lDel);
        }
      } else if (rDel != null) {
        if (lDel.isAfter(rDel)) pushDeleted(id, lDel);
      } else {
        pushDeleted(id, lDel);
      }
    } else if (rTx != null) {
      merged[id] = rTx;
      downloaded++;
    }
  }

  return SyncPlan(
    transactions: merged.values.toList(),
    tombstones: deleted,
    clearTombstones: {...tombstones.keys, ...deleted.keys},
    upserts: upserts,
    downloaded: downloaded,
  );
}

abstract class CloudBackend {
  Future<Map<String, Map<String, dynamic>>> fetchAll(String uid);
  Future<void> putAll(String uid, Map<String, Map<String, dynamic>> docs);
  Future<void> deleteAll(String uid);

  /// Remote bill list, or null when the account has none yet.
  Future<List<Bill>?> fetchBills(String uid);
  Future<void> putBills(String uid, List<Bill> bills);
}

class FirestoreBackend implements CloudBackend {
  FirestoreBackend(this._db);

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> _col(String uid) =>
      _db.collection('users').doc(uid).collection('transactions');

  @override
  Future<Map<String, Map<String, dynamic>>> fetchAll(String uid) async {
    final snap = await _col(uid).get();
    return {for (final doc in snap.docs) doc.id: doc.data()};
  }

  @override
  Future<void> putAll(
    String uid,
    Map<String, Map<String, dynamic>> docs,
  ) async {
    final entries = docs.entries.toList();
    // Firestore batches are capped at 500 writes.
    for (var i = 0; i < entries.length; i += 400) {
      final batch = _db.batch();
      for (final e in entries.skip(i).take(400)) {
        batch.set(_col(uid).doc(e.key), e.value);
      }
      await batch.commit();
    }
  }

  @override
  Future<void> deleteAll(String uid) async {
    final snap = await _col(uid).get();
    final docs = snap.docs;
    for (var i = 0; i < docs.length; i += 400) {
      final batch = _db.batch();
      for (final doc in docs.skip(i).take(400)) {
        batch.delete(doc.reference);
      }
      await batch.commit();
    }
    await _db
        .collection('users')
        .doc(uid)
        .collection('bills')
        .doc('doc')
        .delete();
  }

  @override
  Future<List<Bill>?> fetchBills(String uid) async {
    final snap = await _db
        .collection('users')
        .doc(uid)
        .collection('bills')
        .doc('doc')
        .get();
    if (!snap.exists) return null;
    return decodeBills(snap.data()?['json'] as String?);
  }

  @override
  Future<void> putBills(String uid, List<Bill> bills) => _db
      .collection('users')
      .doc(uid)
      .collection('bills')
      .doc('doc')
      .set({'json': encodeBills(bills)});
}

abstract class LocalSyncStore {
  Future<bool> ensureOwner(String uid);
  Future<LocalSnapshot> snapshot();
  Future<void> apply(
    List<Transaction> transactions,
    Map<String, DateTime> tombstones,
  );
  Future<void> clearTombstones(Set<String> ids);
  Future<void> clearForSignOut();
  Future<void> clearUserData();
  Future<void> saveBills(List<Bill> bills);
}

class NativeLocalSyncStore implements LocalSyncStore {
  const NativeLocalSyncStore();

  @override
  Future<bool> ensureOwner(String uid) => NativeApi.ensureOwner(uid);

  @override
  Future<LocalSnapshot> snapshot() async => LocalSnapshot(
    transactions: await NativeApi.listTransactions(),
    tombstones: await NativeApi.listTombstones(),
    bills: await NativeApi.listBills(),
  );

  @override
  Future<void> apply(
    List<Transaction> transactions,
    Map<String, DateTime> tombstones,
  ) => NativeApi.applySync(transactions, tombstones);

  @override
  Future<void> saveBills(List<Bill> bills) => NativeApi.saveBills(bills);

  @override
  Future<void> clearTombstones(Set<String> ids) =>
      NativeApi.clearTombstones(ids);

  @override
  Future<void> clearForSignOut() => NativeApi.clearForSignOut();

  @override
  Future<void> clearUserData() => NativeApi.deleteAllData();
}

class SyncFailure implements Exception {
  const SyncFailure(this.message);
  final String message;

  @override
  String toString() => message;
}

enum SyncStatus { idle, syncing, synced, failed }

class SyncController extends ChangeNotifier {
  SyncController({
    required this.repo,
    required this.auth,
    required this.backend,
    this.local = const NativeLocalSyncStore(),
    this.timeout = const Duration(seconds: 20),
  });

  final AppRepository repo;
  final AuthController auth;
  final CloudBackend? backend;
  final LocalSyncStore local;
  final Duration timeout;

  SyncStatus status = SyncStatus.idle;
  DateTime? lastSyncedAt;
  String? error;

  Future<void>? _inFlight;
  bool _again = false;

  bool get canSync => backend != null && auth.configured;

  /// Runs a sync, coalescing overlapping calls into one follow-up pass so a
  /// mutation made while a sync is in flight is never left behind.
  Future<void> syncNow() {
    final user = auth.user;
    final cloud = backend;
    if (user == null || cloud == null) return Future.value();
    final running = _inFlight;
    if (running != null) {
      _again = true;
      return running;
    }
    final future = _loop(user.uid, cloud).whenComplete(() => _inFlight = null);
    _inFlight = future;
    return future;
  }

  Future<void> _loop(String uid, CloudBackend cloud) async {
    do {
      _again = false;
      final ok = await _runOnce(uid, cloud);
      if (!ok) break;
    } while (_again && auth.user?.uid == uid);
  }

  Future<bool> _runOnce(String uid, CloudBackend cloud) async {
    status = SyncStatus.syncing;
    error = null;
    notifyListeners();
    try {
      await local.ensureOwner(uid);
      final snap = await local.snapshot();
      final remote = await cloud.fetchAll(uid).timeout(timeout);
      final plan = planSync(
        local: snap.transactions,
        tombstones: snap.tombstones,
        remote: remote,
      );
      // Local apply is an LWW merge on the native side, so concurrent edits
      // made while the network call was in flight are preserved.
      await local.apply(plan.transactions, plan.tombstones);
      if (plan.upserts.isNotEmpty) {
        await cloud.putAll(uid, plan.upserts).timeout(timeout);
      }
      if (plan.clearTombstones.isNotEmpty) {
        await local.clearTombstones(plan.clearTombstones);
      }
      // Bills live in one document, merged newest-wins against the remote copy.
      final remoteBills = await cloud.fetchBills(uid).timeout(timeout);
      final mergedBills = mergeBills(snap.bills, remoteBills ?? const []);
      await local.saveBills(mergedBills);
      if (encodeBills(mergedBills) != encodeBills(remoteBills ?? const [])) {
        await cloud.putBills(uid, mergedBills).timeout(timeout);
      }
      lastSyncedAt = DateTime.now();
      status = SyncStatus.synced;
      error = null;
      notifyListeners();
      await repo.refresh();
      return true;
    } catch (e) {
      error = _messageFor(e);
      status = SyncStatus.failed;
      notifyListeners();
      return false;
    }
  }

  /// Deletes the account's cloud backup first, then the local cache.
  Future<void> deleteAllData() async {
    final user = auth.user;
    final cloud = backend;
    if (user == null || cloud == null) {
      throw const SyncFailure('Belum login atau Firebase belum dikonfigurasi.');
    }
    final running = _inFlight;
    if (running != null) {
      try {
        await running;
      } catch (_) {}
    }
    status = SyncStatus.syncing;
    error = null;
    notifyListeners();
    try {
      await cloud.deleteAll(user.uid).timeout(timeout);
      await local.clearUserData();
      await local.saveBills(const []);
      await repo.refresh();
      lastSyncedAt = DateTime.now();
      status = SyncStatus.synced;
    } catch (e) {
      final message = _messageFor(e);
      error = message;
      status = SyncStatus.failed;
      throw SyncFailure(message);
    } finally {
      notifyListeners();
    }
  }

  Future<void> clearLocalForSignOut() async {
    await local.clearForSignOut();
    await repo.refresh();
    status = SyncStatus.idle;
    lastSyncedAt = null;
    error = null;
    notifyListeners();
  }

  static String _messageFor(Object e) {
    if (e is TimeoutException) {
      return 'Tidak ada koneksi internet. Perubahan tersimpan lokal dan akan disinkronkan nanti.';
    }
    if (e is FirebaseException) {
      if (e.code == 'unavailable' || e.code == 'network-request-failed') {
        return 'Tidak ada koneksi internet. Perubahan tersimpan lokal dan akan disinkronkan nanti.';
      }
      if (e.code == 'permission-denied') {
        return 'Akses cloud ditolak. Periksa Firestore Security Rules (lihat FIREBASE_SETUP.md).';
      }
    }
    return 'Sinkronisasi gagal: $e';
  }
}
