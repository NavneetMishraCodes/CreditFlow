import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:credit_flow/auth/auth_repository.dart';
import 'package:credit_flow/database/app_database.dart';
import 'package:credit_flow/database/app_scope.dart';
import 'package:credit_flow/database/sync_store.dart';
import 'package:credit_flow/models/transaction.dart';
import 'package:credit_flow/models/user_profile.dart';
import 'package:credit_flow/repositories/ledger_repository.dart';
import 'package:credit_flow/sync/sync_api.dart';
import 'package:credit_flow/sync/sync_engine.dart';

const String _userA = '11111111-1111-4111-8111-111111111111';
const String _userB = '22222222-2222-4222-8222-222222222222';

/// In-memory stand-in for Supabase, so the engine's real logic runs offline.
class FakeBackend implements SyncBackend {
  final Map<String, Map<String, Map<String, Object?>>> tables =
      <String, Map<String, Map<String, Object?>>>{
        'profiles': <String, Map<String, Object?>>{},
        'businesses': <String, Map<String, Object?>>{},
        'customers': <String, Map<String, Object?>>{},
        'transactions': <String, Map<String, Object?>>{},
      };

  final List<String> calls = <String>[];
  Object? failWith;

  /// When false only writes fail (a server rejecting the request) instead of
  /// everything (a dead connection).
  bool failReads = true;

  @override
  Future<void> upsertProfile(Map<String, Object?> row) =>
      _upsert('profiles', row);

  @override
  Future<void> upsertBusiness(Map<String, Object?> row) =>
      _upsert('businesses', row);

  @override
  Future<void> upsertCustomer(Map<String, Object?> row) =>
      _upsert('customers', row);

  @override
  Future<void> upsertTransaction(Map<String, Object?> row) =>
      _upsert('transactions', row);

  Future<void> _upsert(String table, Map<String, Object?> row) async {
    if (failWith != null) throw failWith!;
    final id = row['id']! as String;
    calls.add('upsert:$table:$id');
    tables[table]![id] = <String, Object?>{...?tables[table]![id], ...row};
  }

  @override
  Future<void> deleteRow(String table, String id) async {
    if (failWith != null) throw failWith!;
    calls.add('delete:$table:$id');
    tables[table]!.remove(id);
  }

  @override
  Future<Map<String, Object?>?> fetchProfile(String userId) async =>
      tables['profiles']![userId];

  @override
  Future<List<Map<String, Object?>>> fetchRows(
    String table, {
    required String userId,
    String? since,
  }) async {
    if (failWith != null && failReads) throw failWith!;
    calls.add('fetch:$table');
    final ownerKey = table == 'businesses' ? 'owner_id' : 'user_id';
    final sinceDate = (since == null || since.isEmpty)
        ? null
        : DateTime.tryParse(since);
    return tables[table]!.values
        .where((row) {
          if (row[ownerKey] != userId) return false;
          if (sinceDate == null) return true;
          final updated = DateTime.tryParse(
            (row['updated_at'] ?? '').toString(),
          );
          return updated != null && updated.isAfter(sinceDate);
        })
        .map((row) => Map<String, Object?>.from(row))
        .toList();
  }
}

void main() {
  late FakeBackend backend;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    await AppDatabase.instance.close();
    AppDatabase.overridePath = inMemoryDatabasePath;
    AppScope.set(_userA);
    backend = FakeBackend();
  });

  tearDown(() async {
    await AppDatabase.instance.close();
    AppDatabase.overridePath = null;
    AppScope.reset();
  });

  Future<void> seedProfile() async {
    final now = DateTime.now().toUtc().toIso8601String();
    await AuthRepository().saveLocalProfile(
      UserProfile(
        id: _userA,
        email: 'asha@example.com',
        fullName: 'Asha Devi',
        createdAt: now,
        updatedAt: now,
      ),
    );
  }

  test('push uploads profile, then customer, then transaction', () async {
    final repository = LedgerRepository();
    final customerId = await repository.addCustomer(name: 'Asha Devi');
    await repository.addTransaction(
      customerId: customerId,
      type: TransactionType.credit,
      amount: 50000,
      date: '2026-01-10',
    );
    await seedProfile();

    final report = await SyncEngine(ownerId: _userA, backend: backend).run();

    expect(report.ok, isTrue, reason: report.error ?? '');
    expect(report.pushed, 3);

    final writes = backend.calls
        .where((call) => call.startsWith('upsert:'))
        .toList();
    expect(writes.map((call) => call.split(':')[1]).toList(), <String>[
      'profiles',
      'customers',
      'transactions',
    ], reason: 'a transaction must never reach the server before its party');
    expect(await SyncQueue.pendingCount(_userA), 0);
  });

  test('repeating a push is idempotent and creates no duplicates', () async {
    final repository = LedgerRepository();
    await repository.addCustomer(name: 'Asha Devi');
    await seedProfile();

    await SyncEngine(ownerId: _userA, backend: backend).run();

    // Queue the same row again, as if the upload response had been lost.
    final db = await AppDatabase.instance.db;
    final customer = (await db.query('customers')).first;
    await SyncQueue.enqueue(
      db,
      entity: 'customer',
      entityUuid: customer['uuid']! as String,
      op: 'upsert',
      scope: _userA,
    );

    final second = await SyncEngine(ownerId: _userA, backend: backend).run();

    expect(second.ok, isTrue);
    expect(second.pushed, 1);
    expect(backend.tables['customers'], hasLength(1));
  });

  test('a newer remote row replaces the local synced copy', () async {
    final repository = LedgerRepository();
    final id = await repository.addCustomer(name: 'Asha Devi');
    await seedProfile();
    await SyncEngine(ownerId: _userA, backend: backend).run();

    final uuid = backend.tables['customers']!.keys.first;
    backend.tables['customers']![uuid] = <String, Object?>{
      ...backend.tables['customers']![uuid]!,
      'name': 'Asha D. Sharma',
      'updated_at': DateTime.now()
          .toUtc()
          .add(const Duration(minutes: 5))
          .toIso8601String(),
    };

    final report = await SyncEngine(ownerId: _userA, backend: backend).run();

    expect(report.ok, isTrue);
    expect(report.pulled, greaterThanOrEqualTo(1));
    final local = (await repository.getCustomersWithBalances()).firstWhere(
      (customer) => customer.id == id,
    );
    expect(local.name, 'Asha D. Sharma');
  });

  test('a remote row newer than a pending edit wins and is recorded', () async {
    final repository = LedgerRepository();
    await repository.addCustomer(name: 'Asha Devi');
    await seedProfile();
    await SyncEngine(ownerId: _userA, backend: backend).run();

    // A local, not-yet-uploaded rename.
    final db = await AppDatabase.instance.db;
    final row = (await db.query('customers')).first;
    final current = (await repository.getCustomersWithBalances()).first;
    await repository.updateCustomer(current.copyWith(name: 'Local Rename'));

    // A newer rename from another device.
    final uuid = row['uuid']! as String;
    backend.tables['customers']![uuid] = <String, Object?>{
      ...backend.tables['customers']![uuid]!,
      'name': 'Remote Rename',
      'updated_at': DateTime.now()
          .toUtc()
          .add(const Duration(minutes: 10))
          .toIso8601String(),
    };

    final report = await SyncEngine(ownerId: _userA, backend: backend).run();

    expect(report.ok, isTrue);
    expect(report.conflicts, 1);
    final local = (await repository.getCustomersWithBalances()).first;
    expect(local.name, 'Remote Rename');
    expect(await SyncStore.conflictCount(_userA), 1);
    expect(
      await SyncQueue.pendingCount(_userA),
      0,
      reason: 'the losing local edit must not be pushed afterwards',
    );
  });

  test(
    'deleting a synced entry uploads a tombstone, not a silent drop',
    () async {
      final repository = LedgerRepository();
      final customerId = await repository.addCustomer(name: 'Asha Devi');
      final transactionId = await repository.addTransaction(
        customerId: customerId,
        type: TransactionType.credit,
        amount: 50000,
        date: '2026-01-10',
      );
      await seedProfile();
      await SyncEngine(ownerId: _userA, backend: backend).run();

      await repository.deleteTransaction(transactionId);

      final report = await SyncEngine(ownerId: _userA, backend: backend).run();

      expect(report.ok, isTrue);
      final remote = backend.tables['transactions']!.values.single;
      expect(remote['deleted_at'], isNotNull);
      expect(
        remote['amount'],
        50000,
        reason: 'the tombstone keeps the row, not just its deletion',
      );
      expect(await repository.getTransactionsForCustomer(customerId), isEmpty);
    },
  );

  test('a remote tombstone hides the row locally', () async {
    final repository = LedgerRepository();
    final customerId = await repository.addCustomer(name: 'Asha Devi');
    await repository.addTransaction(
      customerId: customerId,
      type: TransactionType.credit,
      amount: 25000,
      date: '2026-02-02',
    );
    await seedProfile();
    await SyncEngine(ownerId: _userA, backend: backend).run();

    final uuid = backend.tables['transactions']!.keys.first;
    backend.tables['transactions']![uuid] = <String, Object?>{
      ...backend.tables['transactions']![uuid]!,
      'deleted_at': DateTime.now().toUtc().toIso8601String(),
      'updated_at': DateTime.now()
          .toUtc()
          .add(const Duration(minutes: 3))
          .toIso8601String(),
    };

    await SyncEngine(ownerId: _userA, backend: backend).run();

    expect(await repository.getTransactionsForCustomer(customerId), isEmpty);
    expect(
      await repository.getCustomerBalance(customerId),
      0,
      reason: 'a deleted entry must stop counting towards the balance',
    );
  });

  test('device-only rows are never overwritten or uploaded', () async {
    AppScope.set(AppScope.local);
    final repository = LedgerRepository();
    final id = await repository.addCustomer(name: 'Device Only');
    final db = await AppDatabase.instance.db;
    final uuid = (await db.query('customers')).first['uuid']! as String;

    AppScope.set(_userA);
    await seedProfile();
    backend.tables['customers']![uuid] = <String, Object?>{
      'id': uuid,
      'user_id': _userA,
      'name': 'Cloud Copy',
      'created_at': '2026-01-01',
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    };

    await SyncEngine(ownerId: _userA, backend: backend).run();

    final row = (await db.query(
      'customers',
      where: 'id = ?',
      whereArgs: <Object?>[id],
    )).first;
    expect(row['name'], 'Device Only');
    expect(row['sync_state'], 'local_only');
    final outbox = await db.query('outbox');
    expect(
      outbox.map((task) => task['entity']),
      isNot(contains('customer')),
      reason: 'device-only parties are never queued for upload',
    );
  });

  test("accounts cannot see each other's local rows", () async {
    final repository = LedgerRepository();
    await repository.addCustomer(name: 'A party');

    AppScope.set(_userB);
    await repository.addCustomer(name: 'B party');

    AppScope.set(_userA);
    final forA = await repository.getCustomersWithBalances();
    expect(forA.map((customer) => customer.name), <String>['A party']);

    AppScope.set(_userB);
    final forB = await repository.getCustomersWithBalances();
    expect(forB.map((customer) => customer.name), <String>['B party']);
  });

  test('a failed push backs off instead of retrying in a tight loop', () async {
    final repository = LedgerRepository();
    await repository.addCustomer(name: 'Asha Devi');
    await repository.addCustomer(name: 'Ravi');
    await seedProfile();

    backend.failWith = Exception('server rejected the write');
    backend.failReads = false;
    final report = await SyncEngine(ownerId: _userA, backend: backend).run();

    expect(report.ok, isFalse);
    expect(report.pushed, 0);

    final db = await AppDatabase.instance.db;
    final tasks = await db.query('outbox', orderBy: 'id');
    expect(tasks, hasLength(3));

    // Push order is profile → customer, so the profile is the task that failed;
    // the customers behind it were not attempted at all.
    final profileTask = tasks.firstWhere((task) => task['entity'] == 'profile');
    final customerTasks = tasks
        .where((task) => task['entity'] == 'customer')
        .toList();
    expect(profileTask['attempt'], 1);
    expect(customerTasks, hasLength(2));
    expect(customerTasks.every((task) => task['attempt'] == 0), isTrue);

    final nextAttempt = DateTime.parse(
      profileTask['next_attempt_at']! as String,
    );
    expect(nextAttempt.isAfter(DateTime.now().toUtc()), isTrue);

    // Nothing is lost: the rows are still local and still pending.
    expect(await repository.getCustomersWithBalances(), hasLength(2));
    expect(await SyncQueue.pendingCount(_userA), 3);
  });

  test('resolved conflicts are scoped to the account that resolved them', () async {
    final repository = LedgerRepository();
    await repository.addCustomer(name: 'Asha Devi');
    await seedProfile();
    await SyncEngine(ownerId: _userA, backend: backend).run();

    // A local, not-yet-uploaded rename.
    final db = await AppDatabase.instance.db;
    final row = (await db.query('customers')).first;
    final current = (await repository.getCustomersWithBalances()).first;
    await repository.updateCustomer(current.copyWith(name: 'Local Rename'));

    // A newer rename from another device.
    final uuid = row['uuid']! as String;
    backend.tables['customers']![uuid] = <String, Object?>{
      ...backend.tables['customers']![uuid]!,
      'name': 'Remote Rename',
      'updated_at': DateTime.now()
          .toUtc()
          .add(const Duration(minutes: 10))
          .toIso8601String(),
    };

    final report = await SyncEngine(ownerId: _userA, backend: backend).run();
    expect(report.conflicts, 1);

    // The audit trail is account data: another account on the same device must
    // not see it after signing in.
    expect(await SyncStore.conflictCount(_userA), 1);
    expect(await SyncStore.conflictCount(_userB), 0);
    expect(await SyncStore.recentConflicts(_userB), isEmpty);
  });
}
