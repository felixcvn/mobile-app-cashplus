import 'dart:async';

import 'package:rapicash/auth.dart';
import 'package:rapicash/models.dart';
import 'package:rapicash/sync.dart';

Transaction makeTx({
  String id = 't1',
  int amount = 20000,
  TxType type = TxType.expense,
  String category = 'Makan & Minum',
  TxStatus status = TxStatus.confirmed,
  TxSource source = TxSource.mybcaNotification,
  DateTime? occurredAt,
  DateTime? createdAt,
  DateTime? updatedAt,
}) {
  final base = DateTime.utc(2026, 5, 1, 10);
  return Transaction(
    id: id,
    amount: amount,
    type: type,
    category: category,
    merchant: 'Warung',
    occurredAt: occurredAt ?? base,
    source: source,
    status: status,
    confidence: 0.95,
    createdAt: createdAt ?? base,
    updatedAt: updatedAt ?? createdAt ?? base,
  );
}

class FakeAuthApi implements AuthApi {
  FakeAuthApi({AuthUser? initial}) : _current = initial;

  AuthUser? _current;
  final _changes = StreamController<AuthUser?>.broadcast();

  int signInCalls = 0;
  int registerCalls = 0;
  int googleCalls = 0;
  int resetCalls = 0;
  int signOutCalls = 0;
  String? lastEmail;
  String? lastPassword;
  String? lastName;
  AuthFailure? error;

  void setUser(AuthUser? user) {
    _current = user;
    _changes.add(user);
  }

  @override
  Stream<AuthUser?> authStateChanges() => Stream<AuthUser?>.multi((listener) {
    listener.add(_current);
    final sub = _changes.stream.listen(
      listener.add,
      onError: listener.addError,
    );
    listener.onCancel = sub.cancel;
  });

  @override
  AuthUser? get currentUser => _current;

  @override
  Future<void> signInWithEmail(String email, String password) async {
    signInCalls++;
    lastEmail = email;
    lastPassword = password;
    if (error != null) throw error!;
    setUser(AuthUser(uid: 'uid-$email', email: email));
  }

  @override
  Future<void> registerWithEmail(
    String email,
    String password,
    String name,
  ) async {
    registerCalls++;
    lastEmail = email;
    lastPassword = password;
    lastName = name;
    if (error != null) throw error!;
    setUser(AuthUser(uid: 'uid-$email', email: email, displayName: name));
  }

  @override
  Future<void> signInWithGoogle() async {
    googleCalls++;
    if (error != null) throw error!;
    setUser(
      const AuthUser(
        uid: 'uid-google',
        email: 'google@example.com',
        displayName: 'Google User',
        isGoogle: true,
      ),
    );
  }

  @override
  Future<void> sendPasswordReset(String email) async {
    resetCalls++;
    lastEmail = email;
    if (error != null) throw error!;
  }

  @override
  Future<void> signOut() async {
    signOutCalls++;
    setUser(null);
  }
}

class FakeCloudBackend implements CloudBackend {
  final Map<String, Map<String, Map<String, dynamic>>> data = {};
  List<Bill>? bills;
  int fetchCalls = 0;
  int putCalls = 0;
  int putDocs = 0;
  int deleteCalls = 0;
  bool failFetch = false;
  bool failPut = false;
  bool failDelete = false;

  Map<String, Map<String, dynamic>> _bucket(String uid) =>
      data.putIfAbsent(uid, () => {});

  @override
  Future<List<Bill>?> fetchBills(String uid) async {
    if (failFetch) throw TimeoutException('offline');
    return bills == null ? null : List<Bill>.of(bills!);
  }

  @override
  Future<void> putBills(String uid, List<Bill> bills) async {
    if (failPut) throw TimeoutException('offline');
    this.bills = List<Bill>.of(bills);
  }

  @override
  Future<Map<String, Map<String, dynamic>>> fetchAll(String uid) async {
    fetchCalls++;
    if (failFetch) throw TimeoutException('offline');
    return {
      for (final e in _bucket(uid).entries)
        e.key: Map<String, dynamic>.from(e.value),
    };
  }

  @override
  Future<void> putAll(
    String uid,
    Map<String, Map<String, dynamic>> docs,
  ) async {
    putCalls++;
    if (failPut) throw TimeoutException('offline');
    final bucket = _bucket(uid);
    for (final e in docs.entries) {
      bucket[e.key] = Map<String, dynamic>.from(e.value);
      putDocs++;
    }
  }

  @override
  Future<void> deleteAll(String uid) async {
    deleteCalls++;
    if (failDelete) throw TimeoutException('offline');
    _bucket(uid).clear();
    bills = null;
  }
}

class FakeLocalStore implements LocalSyncStore {
  List<Transaction> transactions = [];
  Map<String, DateTime> tombstones = {};
  List<Bill> bills = [];
  String? owner;
  int applyCalls = 0;
  int clearTombstoneCalls = 0;
  int signOutClears = 0;
  int userDataClears = 0;

  @override
  Future<bool> ensureOwner(String uid) async {
    if (owner == uid) return false;
    final switched = owner != null;
    if (switched) {
      transactions = [];
      tombstones = {};
      bills = [];
    }
    owner = uid;
    return switched;
  }

  @override
  Future<LocalSnapshot> snapshot() async => LocalSnapshot(
    transactions: List<Transaction>.of(transactions),
    tombstones: Map<String, DateTime>.of(tombstones),
    bills: List<Bill>.of(bills),
  );

  @override
  Future<void> saveBills(List<Bill> bills) async {
    this.bills = List<Bill>.of(bills);
  }

  @override
  Future<void> apply(List<Transaction> txs, Map<String, DateTime> tombs) async {
    applyCalls++;
    transactions = List<Transaction>.of(txs);
    tombstones = Map<String, DateTime>.of(tombs);
  }

  @override
  Future<void> clearTombstones(Set<String> ids) async {
    clearTombstoneCalls++;
    for (final id in ids) {
      tombstones.remove(id);
    }
  }

  @override
  Future<void> clearForSignOut() async {
    signOutClears++;
    transactions = [];
    tombstones = {};
    bills = [];
    owner = null;
  }

  @override
  Future<void> clearUserData() async {
    userDataClears++;
    transactions = [];
    tombstones = {};
    bills = [];
  }
}
