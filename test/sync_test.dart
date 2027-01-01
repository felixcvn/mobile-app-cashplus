import 'package:flutter_test/flutter_test.dart';
import 'package:rapicash/auth.dart';
import 'package:rapicash/models.dart';
import 'package:rapicash/native.dart';
import 'package:rapicash/sync.dart';

import 'fakes.dart';

Map<String, dynamic> remoteAlive(Transaction tx) => {
  ...tx.toJson(),
  'deleted': false,
};

Map<String, dynamic> remoteDeleted(String id, DateTime at) => {
  'id': id,
  'deleted': true,
  'updatedAt': at.toUtc().toIso8601String(),
};

Set<String> idsOf(Iterable<Transaction> txs) => txs.map((t) => t.id).toSet();

void main() {
  final t0 = DateTime.utc(2026, 5, 1, 10);
  final t1 = t0.add(const Duration(minutes: 1));
  final t2 = t0.add(const Duration(minutes: 2));

  group('planSync', () {
    test('new phone pulls all remote transactions without writing back', () {
      final remoteTx = makeTx(id: 'r1', updatedAt: t0);
      final plan = planSync(
        local: const [],
        tombstones: const {},
        remote: {'r1': remoteAlive(remoteTx)},
        now: t1,
      );

      expect(idsOf(plan.transactions), {'r1'});
      expect(plan.upserts, isEmpty);
      expect(plan.downloaded, 1);
    });

    test('local-only transaction is pushed as alive', () {
      final tx = makeTx(id: 'l1', updatedAt: t0);
      final plan = planSync(
        local: [tx],
        tombstones: const {},
        remote: const {},
        now: t1,
      );

      expect(plan.upserts['l1']!['deleted'], false);
      expect(plan.upserts['l1']!['amount'], tx.amount);
      expect(plan.tombstones, isEmpty);
    });

    test('newer local edit wins and is pushed', () {
      final localTx = makeTx(id: 'x', amount: 50000, updatedAt: t2);
      final remoteTx = makeTx(id: 'x', amount: 20000, updatedAt: t0);
      final plan = planSync(
        local: [localTx],
        tombstones: const {},
        remote: {'x': remoteAlive(remoteTx)},
        now: t2,
      );

      expect(plan.transactions.single.amount, 50000);
      expect(plan.upserts['x']!['amount'], 50000);
      expect(plan.downloaded, 0);
    });

    test('newer remote edit wins over local', () {
      final localTx = makeTx(id: 'x', amount: 20000, updatedAt: t0);
      final remoteTx = makeTx(id: 'x', amount: 75000, updatedAt: t2);
      final plan = planSync(
        local: [localTx],
        tombstones: const {},
        remote: {'x': remoteAlive(remoteTx)},
        now: t2,
      );

      expect(plan.transactions.single.amount, 75000);
      expect(plan.upserts, isEmpty);
      expect(plan.downloaded, 1);
    });

    test(
      'local delete pushes a tombstone instead of hard-deleting the cloud doc',
      () {
        final plan = planSync(
          local: const [],
          tombstones: {'d1': t1},
          remote: const {},
          now: t2,
        );

        expect(plan.transactions, isEmpty);
        expect(plan.tombstones['d1'], t1);
        expect(plan.upserts['d1']!['deleted'], true);
        expect(plan.clearTombstones, contains('d1'));
      },
    );

    test('remote tombstone deletes local copy on another phone', () {
      final localTx = makeTx(id: 'd1', updatedAt: t0);
      final plan = planSync(
        local: [localTx],
        tombstones: const {},
        remote: {'d1': remoteDeleted('d1', t1)},
        now: t2,
      );

      expect(plan.transactions, isEmpty);
      expect(plan.tombstones['d1'], t1);
      expect(plan.upserts, isEmpty);
      expect(plan.clearTombstones, contains('d1'));
    });

    test('newer local edit resurrects a remote tombstone', () {
      final localTx = makeTx(id: 'd1', amount: 30000, updatedAt: t2);
      final plan = planSync(
        local: [localTx],
        tombstones: const {},
        remote: {'d1': remoteDeleted('d1', t1)},
        now: t2,
      );

      expect(idsOf(plan.transactions), {'d1'});
      expect(plan.upserts['d1']!['deleted'], false);
      expect(plan.tombstones, isEmpty);
    });

    test('newer remote edit resurrects a stale local tombstone', () {
      final remoteTx = makeTx(id: 'd1', amount: 90000, updatedAt: t2);
      final plan = planSync(
        local: const [],
        tombstones: {'d1': t1},
        remote: {'d1': remoteAlive(remoteTx)},
        now: t2,
      );

      expect(plan.transactions.single.amount, 90000);
      expect(plan.tombstones, isEmpty);
      expect(plan.clearTombstones, contains('d1'));
      expect(plan.upserts, isEmpty);
    });

    test('expired dismissed draft is purged from cloud as a tombstone', () {
      final now = DateTime.utc(2026, 6, 1);
      final oldDismissed = makeTx(
        id: 'old',
        status: TxStatus.dismissed,
        updatedAt: DateTime.utc(2026, 4, 1),
      );
      final plan = planSync(
        local: const [],
        tombstones: const {},
        remote: {'old': remoteAlive(oldDismissed)},
        now: now,
      );

      expect(plan.transactions, isEmpty);
      expect(plan.upserts['old']!['deleted'], true);
      expect(plan.upserts['old']!['updatedAt'], now.toIso8601String());
    });
  });

  group('SyncController', () {
    late AppRepository repo;
    late FakeAuthApi api;
    late AuthController auth;
    late FakeCloudBackend cloud;
    late FakeLocalStore local;
    late SyncController sync;

    Future<void> setUpSync({AuthUser? user}) async {
      repo = AppRepository()..loading = false;
      api = FakeAuthApi(initial: user);
      auth = AuthController(api);
      await auth.initialized;
      cloud = FakeCloudBackend();
      local = FakeLocalStore();
      sync = SyncController(
        repo: repo,
        auth: auth,
        backend: cloud,
        local: local,
      );
      addTearDown(() {
        sync.dispose();
        auth.dispose();
        repo.dispose();
      });
    }

    test('first sync claims owner, pushes local and pulls remote', () async {
      await setUpSync(
        user: const AuthUser(uid: 'u1', email: 'u1@example.com'),
      );
      local.transactions = [makeTx(id: 'local', updatedAt: t0)];
      cloud.data['u1'] = {
        'remote': remoteAlive(makeTx(id: 'remote', updatedAt: t1)),
      };

      await sync.syncNow();

      expect(sync.status, SyncStatus.synced);
      expect(sync.lastSyncedAt, isNotNull);
      expect(local.owner, 'u1');
      expect(idsOf(local.transactions), {'local', 'remote'});
      expect(cloud.data['u1']!.keys.toSet(), {'local', 'remote'});
      expect(cloud.data['u1']!['local']!['deleted'], false);
    });

    test(
      'account switch wipes previous account cache and never uploads it',
      () async {
        await setUpSync(
          user: const AuthUser(uid: 'new', email: 'new@example.com'),
        );
        local.owner = 'old';
        local.transactions = [makeTx(id: 'old-secret', updatedAt: t0)];
        cloud.data['new'] = {
          'new-tx': remoteAlive(makeTx(id: 'new-tx', updatedAt: t1)),
        };

        await sync.syncNow();

        expect(local.owner, 'new');
        expect(idsOf(local.transactions), {'new-tx'});
        expect(cloud.data.containsKey('old'), isFalse);
        expect(cloud.data['new']!.containsKey('old-secret'), isFalse);
        expect(cloud.putCalls, 0);
      },
    );

    test('offline sync keeps local changes and exposes an error', () async {
      await setUpSync(
        user: const AuthUser(uid: 'u1', email: 'u1@example.com'),
      );
      local.transactions = [makeTx(id: 'l1', updatedAt: t0)];
      cloud.failFetch = true;

      await sync.syncNow();

      expect(sync.status, SyncStatus.failed);
      expect(sync.error, contains('koneksi internet'));
      expect(local.transactions, hasLength(1));
      expect(cloud.putCalls, 0);

      cloud.failFetch = false;
      await sync.syncNow();

      expect(sync.status, SyncStatus.synced);
      expect(cloud.data['u1']!.containsKey('l1'), isTrue);
    });

    test('failed push keeps the tombstone so deletion retries later', () async {
      await setUpSync(
        user: const AuthUser(uid: 'u1', email: 'u1@example.com'),
      );
      local.owner = 'u1';
      local.tombstones = {'d1': t1};
      cloud.data['u1'] = {'d1': remoteAlive(makeTx(id: 'd1', updatedAt: t0))};
      cloud.failPut = true;

      await sync.syncNow();

      expect(sync.status, SyncStatus.failed);
      expect(local.tombstones.containsKey('d1'), isTrue);
      expect(local.clearTombstoneCalls, 0);

      cloud.failPut = false;
      await sync.syncNow();

      expect(sync.status, SyncStatus.synced);
      expect(local.tombstones, isEmpty);
      expect(cloud.data['u1']!['d1']!['deleted'], true);
      expect(idsOf(local.transactions), isEmpty);
    });

    test(
      'deleteAllData clears cloud and local but keeps account owner',
      () async {
        await setUpSync(
          user: const AuthUser(uid: 'u1', email: 'u1@example.com'),
        );
        local.owner = 'u1';
        local.transactions = [makeTx(id: 'x', updatedAt: t0)];
        cloud.data['u1'] = {'x': remoteAlive(makeTx(id: 'x', updatedAt: t0))};

        cloud.failDelete = true;
        await expectLater(sync.deleteAllData(), throwsA(isA<SyncFailure>()));
        expect(local.transactions, hasLength(1));
        expect(sync.status, SyncStatus.failed);

        cloud.failDelete = false;
        await sync.deleteAllData();

        expect(cloud.data['u1'], isEmpty);
        expect(local.transactions, isEmpty);
        expect(local.tombstones, isEmpty);
        expect(local.owner, 'u1');
        expect(sync.status, SyncStatus.synced);
      },
    );

    test('clearLocalForSignOut clears cache and owner', () async {
      await setUpSync(
        user: const AuthUser(uid: 'u1', email: 'u1@example.com'),
      );
      local.owner = 'u1';
      local.transactions = [makeTx(id: 'x', updatedAt: t0)];
      local.tombstones = {'y': t1};

      await sync.clearLocalForSignOut();

      expect(local.owner, isNull);
      expect(local.transactions, isEmpty);
      expect(local.tombstones, isEmpty);
      expect(sync.status, SyncStatus.idle);
      expect(sync.lastSyncedAt, isNull);
    });

    test('no-op when signed out', () async {
      await setUpSync();
      await sync.syncNow();
      expect(cloud.fetchCalls, 0);
      expect(local.applyCalls, 0);
      expect(sync.status, SyncStatus.idle);
    });
  });
}
