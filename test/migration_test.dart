import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:credit_flow/database/app_database.dart';
import 'package:credit_flow/database/app_scope.dart';

/// Locks in the upgrade path from the shipped v1 schema (no UUIDs, no sync
/// metadata) to v2. Existing parties, entries, amounts, dates and relationships
/// must come through untouched.
void main() {
  late Directory tempDir;
  late String dbPath;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('creditflow_migration');
    dbPath = p.join(tempDir.path, 'khata.db');
    await AppDatabase.instance.close();
    AppDatabase.overridePath = dbPath;
    AppScope.reset();
  });

  tearDown(() async {
    await AppDatabase.instance.close();
    AppDatabase.overridePath = null;
    AppScope.reset();
    await tempDir.delete(recursive: true);
  });

  /// Writes a database exactly as version 1 left it.
  Future<void> seedV1() async {
    final db = await databaseFactory.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, version) async {
          await db.execute('''
            CREATE TABLE customers (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              name TEXT NOT NULL,
              phone TEXT,
              address TEXT,
              created_at TEXT NOT NULL
            )
          ''');
          await db.execute('''
            CREATE TABLE transactions (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              customer_id INTEGER NOT NULL REFERENCES customers(id) ON DELETE CASCADE,
              type TEXT NOT NULL CHECK(type IN ('credit','debit')),
              amount INTEGER NOT NULL,
              note TEXT,
              date TEXT NOT NULL,
              created_at TEXT NOT NULL
            )
          ''');
          await db.execute('''
            CREATE INDEX idx_transactions_customer_date
            ON transactions(customer_id, date)
          ''');
        },
      ),
    );

    final asha = await db.insert('customers', <String, Object?>{
      'name': 'Asha Devi',
      'phone': '+91 98765 43210',
      'address': 'Shop 4, Market Road',
      'created_at': '2026-01-01',
    });
    await db.insert('transactions', <String, Object?>{
      'customer_id': asha,
      'type': 'credit',
      'amount': 50000,
      'note': 'udhaar',
      'date': '2026-01-10',
      'created_at': '2026-01-10T10:00:00.000Z',
    });
    await db.insert('transactions', <String, Object?>{
      'customer_id': asha,
      'type': 'debit',
      'amount': 20000,
      'note': null,
      'date': '2026-01-11',
      'created_at': '2026-01-11T10:00:00.000Z',
    });
    await db.insert('customers', <String, Object?>{
      'name': 'Ravi',
      'phone': null,
      'address': null,
      'created_at': '2026-01-02',
    });
    await db.close();
  }

  test('v1 rows survive the upgrade with UUIDs and unchanged values', () async {
    await seedV1();

    final db = await AppDatabase.instance.db;
    expect(await db.getVersion(), AppDatabase.schemaVersion);

    final customers = await db.query('customers', orderBy: 'id');
    expect(customers, hasLength(2));
    expect(customers.map((c) => c['name']).toList(), <String>[
      'Asha Devi',
      'Ravi',
    ]);
    expect(
      customers.every((c) => ((c['uuid'] as String?) ?? '').isNotEmpty),
      isTrue,
      reason: 'every migrated row needs a stable UUID',
    );
    expect(customers.map((c) => c['uuid']).toSet(), hasLength(2));
    expect(customers.every((c) => c['owner_scope'] == AppScope.local), isTrue);
    expect(customers.every((c) => c['sync_state'] == 'local_only'), isTrue);
    expect(customers.first['phone'], '+91 98765 43210');
    expect(customers.first['address'], 'Shop 4, Market Road');

    final transactions = await db.query('transactions', orderBy: 'date');
    expect(transactions, hasLength(2));
    expect(transactions[0]['amount'], 50000);
    expect(transactions[1]['amount'], 20000);
    expect(transactions[0]['type'], 'credit');
    expect(transactions[1]['type'], 'debit');
    expect(transactions[0]['note'], 'udhaar');
    expect(transactions[0]['date'], '2026-01-10');
    expect(
      transactions.every((t) => t['customer_uuid'] == customers.first['uuid']),
      isTrue,
      reason: 'entries must stay attached to their party',
    );
    expect(transactions.every((t) => t['sync_state'] == 'local_only'), isTrue);

    // The derived balance is unchanged: 500.00 credited, 200.00 paid.
    final balances = await CustomerDao().getAllWithBalances();
    expect(balances.firstWhere((c) => c.name == 'Asha Devi').balance, 30000);
    expect(balances.firstWhere((c) => c.name == 'Ravi').balance, 0);
  });

  test('the upgrade never queues migrated rows for upload', () async {
    await seedV1();
    final db = await AppDatabase.instance.db;

    final outbox = await db.query('outbox');
    expect(
      outbox,
      isEmpty,
      reason: 'signing in must not silently adopt device data',
    );
  });

  test('reopening an already upgraded database changes nothing', () async {
    await seedV1();
    await AppDatabase.instance.db;
    await AppDatabase.instance.close();

    final db = await AppDatabase.instance.db;
    final customers = await db.query('customers');
    expect(customers, hasLength(2));
    expect(customers.map((c) => c['uuid']).toSet(), hasLength(2));
  });
}
