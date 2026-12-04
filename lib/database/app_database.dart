import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart' hide Transaction;
import 'package:uuid/uuid.dart';

import 'package:credit_flow/database/app_scope.dart';
import 'package:credit_flow/database/sync_store.dart';
import 'package:credit_flow/models/customer.dart';
import 'package:credit_flow/models/transaction.dart';
import 'package:credit_flow/sync/sync_entities.dart';

/// Net balance for a customer, computed inside SQLite.
///
/// Positive = receivable (they owe you), negative = payable (you owe them).
const String _balanceExpression = '''
        COALESCE(SUM(CASE WHEN t.type = 'credit' THEN t.amount ELSE 0 END), 0) -
        COALESCE(SUM(CASE WHEN t.type = 'debit' THEN t.amount ELSE 0 END), 0)''';

/// Per-customer balance as a correlated aggregate.
///
/// A single `LEFT JOIN … GROUP BY c.id` has to build a grouping B-tree over
/// every party in the scope; this form walks the `idx_transactions_balance`
/// index once per party instead. Measured on 2,000 parties / 40,000 entries:
/// ~67 ms → ~43 ms for the whole list.
const String _balanceSubquery = '''
        COALESCE((
          SELECT SUM(CASE WHEN t.type = 'credit' THEN t.amount ELSE -t.amount END)
          FROM transactions t
          WHERE t.customer_id = c.id AND t.deleted_at IS NULL
        ), 0)''';

String nowIso() => DateTime.now().toUtc().toIso8601String();

/// Indirection so the sync store can reach the database without importing this
/// file (which imports it back).
class AppDatabaseHandle {
  AppDatabaseHandle._();

  static Future<Database> database() => AppDatabase.instance.db;
}

/// Singleton SQLite database for CreditFlow.
///
/// All ledger data lives in a single on-device file (`khata.db`). The cloud is a
/// second copy, never a prerequisite: every screen reads from here, so the app
/// opens and records entries with no network at all.
///
/// Schema v2 adds stable UUIDs, an owner scope per account, soft-delete
/// tombstones and sync metadata on top of the v1 tables. v1 rows are preserved
/// and marked [SyncState.localOnly] until the user explicitly imports them.
class AppDatabase {
  AppDatabase._();

  static final AppDatabase instance = AppDatabase._();

  /// Test hook: when set, the database opens at this path instead of the
  /// documents directory (tests use `inMemoryDatabasePath`). Production code
  /// leaves this null.
  static String? overridePath;

  static const int schemaVersion = 4;

  static Database? _db;
  static Future<Database>? _opening;

  /// Opens once. Concurrent first callers share the same in-flight open — the
  /// previous `_db ??= await _open()` could start two connections.
  Future<Database> get db {
    final open = _db;
    if (open != null) return Future<Database>.value(open);
    return _opening ??= _open();
  }

  Future<Database> _open() async {
    final path =
        overridePath ??
        join((await getApplicationDocumentsDirectory()).path, 'khata.db');
    try {
      final database = await openDatabase(
        path,
        version: schemaVersion,
        onConfigure: _configure,
        onCreate: _createSchema,
        onUpgrade: _upgrade,
      );
      _db = database;
      return database;
    } catch (_) {
      // Let the next call retry instead of caching a failed future forever.
      _opening = null;
      rethrow;
    }
  }

  static Future<void> _configure(Database db) async {
    // SQLite disables foreign keys on every new connection. Without this the
    // ON DELETE CASCADE on transactions is a no-op and deleting a customer
    // leaves orphaned ledger rows behind.
    await db.execute('PRAGMA foreign_keys = ON');
    // WAL keeps single-writer commits fast and survives a crash without
    // rewriting the whole file.
    await db.rawQuery('PRAGMA journal_mode = WAL');
  }

  static Future<void> _createSchema(Database db, int version) async {
    await db.execute('''
      CREATE TABLE customers (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        uuid TEXT,
        owner_scope TEXT NOT NULL DEFAULT 'local',
        name TEXT NOT NULL,
        phone TEXT,
        address TEXT,
        business_uuid TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT,
        deleted_at TEXT,
        sync_state TEXT NOT NULL DEFAULT 'pending',
        remote_version INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE transactions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        uuid TEXT,
        owner_scope TEXT NOT NULL DEFAULT 'local',
        customer_id INTEGER NOT NULL REFERENCES customers(id) ON DELETE CASCADE,
        customer_uuid TEXT,
        type TEXT NOT NULL CHECK(type IN ('credit','debit')),
        amount INTEGER NOT NULL,
        note TEXT,
        date TEXT NOT NULL,
        created_at TEXT NOT NULL,
        updated_at TEXT,
        deleted_at TEXT,
        sync_state TEXT NOT NULL DEFAULT 'pending',
        remote_version INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await _createSyncTables(db);
    await _createIndexes(db);
  }

  /// v1 → v2. Additive only: no table is dropped and no row is deleted.
  static Future<void> _upgrade(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
    if (oldVersion < 2) {
      await _addColumn(db, 'customers', 'uuid', 'TEXT');
      await _addColumn(
        db,
        'customers',
        'owner_scope',
        "TEXT NOT NULL DEFAULT 'local'",
      );
      await _addColumn(db, 'customers', 'business_uuid', 'TEXT');
      await _addColumn(db, 'customers', 'updated_at', 'TEXT');
      await _addColumn(db, 'customers', 'deleted_at', 'TEXT');
      await _addColumn(
        db,
        'customers',
        'sync_state',
        "TEXT NOT NULL DEFAULT 'pending'",
      );
      await _addColumn(
        db,
        'customers',
        'remote_version',
        'INTEGER NOT NULL DEFAULT 0',
      );

      await _addColumn(db, 'transactions', 'uuid', 'TEXT');
      await _addColumn(
        db,
        'transactions',
        'owner_scope',
        "TEXT NOT NULL DEFAULT 'local'",
      );
      await _addColumn(db, 'transactions', 'customer_uuid', 'TEXT');
      await _addColumn(db, 'transactions', 'updated_at', 'TEXT');
      await _addColumn(db, 'transactions', 'deleted_at', 'TEXT');
      await _addColumn(
        db,
        'transactions',
        'sync_state',
        "TEXT NOT NULL DEFAULT 'pending'",
      );
      await _addColumn(
        db,
        'transactions',
        'remote_version',
        'INTEGER NOT NULL DEFAULT 0',
      );

      await _createSyncTables(db);
      await _backfillV1(db);
      await _createIndexes(db);
    }
    // v3 adds only indexes; `IF NOT EXISTS` keeps this a no-op on databases
    // that already have them.
    if (oldVersion < 3) await _createIndexes(db);
    if (oldVersion < 4) {
      await _addColumn(
        db,
        'sync_conflicts',
        'owner_scope',
        "TEXT NOT NULL DEFAULT 'local'",
      );
      // Rows written before conflicts were scoped cannot be attributed to an
      // account, so they are dropped instead of being shown to the next one.
      await db.delete('sync_conflicts');
    }
  }

  static Future<void> _addColumn(
    Database db,
    String table,
    String column,
    String definition,
  ) async {
    // Idempotent: sqflite's `onUpgrade` can run against a database whose
    // schema already contains the column (e.g. a table freshly created by an
    // earlier step of the same upgrade), so adding it again would throw
    // "duplicate column name". Check the table's columns first.
    final columns = await db.rawQuery('PRAGMA table_info($table)');
    final exists = columns.any((row) => row['name'] == column);
    if (exists) return;
    await db.execute('ALTER TABLE $table ADD COLUMN $column $definition');
  }

  static Future<void> _createSyncTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS profiles (
        id TEXT PRIMARY KEY,
        email TEXT,
        full_name TEXT NOT NULL DEFAULT '',
        business_name TEXT,
        phone TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        is_complete INTEGER NOT NULL DEFAULT 1,
        sync_state TEXT NOT NULL DEFAULT 'pending'
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS businesses (
        uuid TEXT PRIMARY KEY,
        owner_scope TEXT NOT NULL,
        name TEXT NOT NULL,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        deleted_at TEXT,
        sync_state TEXT NOT NULL DEFAULT 'pending'
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS outbox (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        entity TEXT NOT NULL,
        entity_uuid TEXT NOT NULL,
        owner_scope TEXT NOT NULL,
        op TEXT NOT NULL,
        attempt INTEGER NOT NULL DEFAULT 0,
        next_attempt_at TEXT NOT NULL,
        last_error TEXT,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS sync_state (
        scope TEXT PRIMARY KEY,
        last_pulled_at TEXT,
        last_synced_at TEXT,
        last_status TEXT,
        last_error TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS sync_conflicts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        owner_scope TEXT NOT NULL DEFAULT 'local',
        entity TEXT NOT NULL,
        entity_uuid TEXT NOT NULL,
        resolution TEXT NOT NULL,
        detail TEXT,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS app_meta (
        key TEXT PRIMARY KEY,
        value TEXT
      )
    ''');
  }

  static Future<void> _createIndexes(Database db) async {
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_transactions_customer_date
      ON transactions(customer_id, date)
    ''');
    await db.execute(
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_customers_uuid ON customers(uuid)',
    );
    await db.execute(
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_transactions_uuid '
      'ON transactions(uuid)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_customers_scope '
      'ON customers(owner_scope, deleted_at)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_transactions_scope '
      'ON transactions(owner_scope, deleted_at)',
    );
    await db.execute(
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_outbox_entity '
      'ON outbox(entity, entity_uuid)',
    );
    // Covering index for the balance aggregate: every column the sum reads,
    // tombstones excluded so the index only holds live entries.
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_transactions_balance
      ON transactions(customer_id, type, amount) WHERE deleted_at IS NULL
    ''');
    // Lets `ORDER BY name COLLATE NOCASE` come off the index instead of a sort.
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_customers_scope_name
      ON customers(owner_scope, name COLLATE NOCASE)
    ''');
  }

  /// Gives every pre-existing row a stable UUID and marks it device-only.
  ///
  /// The financial values, dates and relationships are copied verbatim; only the
  /// metadata columns are filled in. `local_only` means "not queued for upload",
  /// which is what stops the first Google account to sign in from silently
  /// adopting this device's khata.
  static Future<void> _backfillV1(Database db) async {
    const uuid = Uuid();
    final customers = await db.query(
      'customers',
      columns: <String>['id', 'created_at'],
    );
    final customerUuids = <int, String>{};

    for (final row in customers) {
      final id = row['id'] as int;
      final value = uuid.v4();
      customerUuids[id] = value;
      await db.update(
        'customers',
        <String, Object?>{
          'uuid': value,
          'owner_scope': AppScope.local,
          'updated_at': row['created_at'],
          'sync_state': SyncState.localOnly,
        },
        where: 'id = ?',
        whereArgs: <Object?>[id],
      );
    }

    final transactions = await db.query(
      'transactions',
      columns: <String>['id', 'customer_id', 'created_at'],
    );
    for (final row in transactions) {
      final id = row['id'] as int;
      await db.update(
        'transactions',
        <String, Object?>{
          'uuid': uuid.v4(),
          'owner_scope': AppScope.local,
          'customer_uuid': customerUuids[row['customer_id'] as int],
          'updated_at': row['created_at'],
          'sync_state': SyncState.localOnly,
        },
        where: 'id = ?',
        whereArgs: <Object?>[id],
      );
    }
  }

  Future<void> close() async {
    final database = _db;
    _db = null;
    _opening = null;
    await database?.close();
  }
}

/// Data access object for customers.
class CustomerDao {
  /// Every customer of the active account with their balance, in one query.
  Future<List<Customer>> getAllWithBalances() async {
    final database = await AppDatabase.instance.db;
    final rows = await database.rawQuery(
      '''
            SELECT
        c.id, c.uuid, c.name, c.phone, c.address, c.created_at, c.updated_at,
        c.sync_state, c.business_uuid,
        $_balanceSubquery AS balance
      FROM customers c
      WHERE c.owner_scope = ? AND c.deleted_at IS NULL
      ORDER BY c.name COLLATE NOCASE ASC
      ''',
      <Object?>[AppScope.current],
    );
    return rows.map(Customer.fromMap).toList(growable: false);
  }

  Future<Customer?> getWithBalance(int id) async {
    final database = await AppDatabase.instance.db;
    final rows = await database.rawQuery(
      '''
      SELECT
        c.id, c.uuid, c.name, c.phone, c.address, c.created_at, c.updated_at,
        c.sync_state, c.business_uuid,
        $_balanceSubquery AS balance
      FROM customers c
      WHERE c.id = ? AND c.owner_scope = ? AND c.deleted_at IS NULL
      LIMIT 1
    ''',
      <Object?>[id, AppScope.current],
    );
    if (rows.isEmpty) return null;
    return Customer.fromMap(rows.first);
  }

  /// Local-first write: the row lands in SQLite and, for a signed-in account,
  /// the outbox gets a task that survives a crash.
  Future<int> insert(Customer customer) async {
    final database = await AppDatabase.instance.db;
    final scope = AppScope.current;
    final uuid = customer.uuid ?? const Uuid().v4();
    final stamp = nowIso();

    return database.transaction((txn) async {
      final id = await txn.insert('customers', <String, Object?>{
        'uuid': uuid,
        'owner_scope': scope,
        'name': customer.name,
        'phone': customer.phone,
        'address': customer.address,
        'business_uuid': customer.businessUuid,
        'created_at': customer.createdAt,
        'updated_at': stamp,
        'sync_state': AppScope.isSignedIn
            ? SyncState.pending
            : SyncState.localOnly,
      });
      if (AppScope.isSignedIn) {
        await SyncQueue.enqueue(
          txn,
          entity: SyncEntity.customer,
          entityUuid: uuid,
          op: SyncOp.upsert,
          scope: scope,
        );
      }
      return id;
    });
  }

  Future<int> update(Customer customer) async {
    final database = await AppDatabase.instance.db;
    final scope = AppScope.current;
    final stamp = nowIso();

    return database.transaction((txn) async {
      final rows = await txn.query(
        'customers',
        columns: <String>['uuid'],
        where: 'id = ? AND owner_scope = ?',
        whereArgs: <Object?>[customer.id, scope],
        limit: 1,
      );
      if (rows.isEmpty) return 0;
      final uuid = rows.first['uuid'] as String?;

      final count = await txn.update(
        'customers',
        <String, Object?>{
          'name': customer.name,
          'phone': customer.phone,
          'address': customer.address,
          'business_uuid': customer.businessUuid,
          'updated_at': stamp,
          if (AppScope.isSignedIn) 'sync_state': SyncState.pending,
        },
        where: 'id = ?',
        whereArgs: <Object?>[customer.id],
      );

      if (AppScope.isSignedIn && uuid != null && count > 0) {
        await SyncQueue.enqueue(
          txn,
          entity: SyncEntity.customer,
          entityUuid: uuid,
          op: SyncOp.upsert,
          scope: scope,
        );
      }
      return count;
    });
  }

  /// Device-only scopes still hard-delete (SQL cascade removes the entries).
  /// A synced row is tombstoned instead, so the deletion can be propagated.
  Future<int> delete(int id) async {
    final database = await AppDatabase.instance.db;
    if (!AppScope.isSignedIn) {
      return database.delete(
        'customers',
        where: 'id = ?',
        whereArgs: <Object?>[id],
      );
    }

    final scope = AppScope.current;
    final stamp = nowIso();
    return database.transaction((txn) async {
      final rows = await txn.query(
        'customers',
        columns: <String>['uuid'],
        where: 'id = ? AND owner_scope = ? AND deleted_at IS NULL',
        whereArgs: <Object?>[id, scope],
        limit: 1,
      );
      if (rows.isEmpty) return 0;
      final uuid = rows.first['uuid'] as String?;

      final children = await txn.query(
        'transactions',
        columns: <String>['uuid'],
        where: 'customer_id = ? AND deleted_at IS NULL',
        whereArgs: <Object?>[id],
      );
      await txn.update(
        'transactions',
        <String, Object?>{
          'deleted_at': stamp,
          'updated_at': stamp,
          'sync_state': SyncState.pending,
        },
        where: 'customer_id = ?',
        whereArgs: <Object?>[id],
      );
      for (final child in children) {
        final childUuid = child['uuid'] as String?;
        if (childUuid == null) continue;
        await SyncQueue.enqueue(
          txn,
          entity: SyncEntity.transaction,
          entityUuid: childUuid,
          op: SyncOp.delete,
          scope: scope,
        );
      }

      await txn.update(
        'customers',
        <String, Object?>{
          'deleted_at': stamp,
          'updated_at': stamp,
          'sync_state': SyncState.pending,
        },
        where: 'id = ?',
        whereArgs: <Object?>[id],
      );
      if (uuid != null) {
        await SyncQueue.enqueue(
          txn,
          entity: SyncEntity.customer,
          entityUuid: uuid,
          op: SyncOp.delete,
          scope: scope,
        );
      }
      return 1;
    });
  }

  /// Copies device-only rows into the signed-in account's scope.
  ///
  /// The rows keep their values and their UUIDs; only `owner_scope` changes and
  /// the rows become pending uploads. Returns how many parties moved.
  Future<int> adoptLocalRows({required String scope}) async {
    final database = await AppDatabase.instance.db;
    final stamp = nowIso();

    return database.transaction((txn) async {
      final customers = await txn.query(
        'customers',
        columns: <String>['id', 'uuid', 'created_at'],
        where: 'owner_scope = ? AND deleted_at IS NULL',
        whereArgs: <Object?>[AppScope.local],
      );
      if (customers.isEmpty) return 0;

      for (final row in customers) {
        final id = row['id'] as int;
        final uuid = (row['uuid'] as String?) ?? const Uuid().v4();
        await txn.update(
          'customers',
          <String, Object?>{
            'uuid': uuid,
            'owner_scope': scope,
            'updated_at': stamp,
            'sync_state': SyncState.pending,
          },
          where: 'id = ?',
          whereArgs: <Object?>[id],
        );
        await SyncQueue.enqueue(
          txn,
          entity: SyncEntity.customer,
          entityUuid: uuid,
          op: SyncOp.upsert,
          scope: scope,
        );

        final transactions = await txn.query(
          'transactions',
          columns: <String>['id', 'uuid'],
          where: 'customer_id = ? AND deleted_at IS NULL',
          whereArgs: <Object?>[id],
        );
        for (final entry in transactions) {
          final entryUuid = (entry['uuid'] as String?) ?? const Uuid().v4();
          await txn.update(
            'transactions',
            <String, Object?>{
              'uuid': entryUuid,
              'owner_scope': scope,
              'customer_uuid': uuid,
              'updated_at': stamp,
              'sync_state': SyncState.pending,
            },
            where: 'id = ?',
            whereArgs: <Object?>[entry['id']],
          );
          await SyncQueue.enqueue(
            txn,
            entity: SyncEntity.transaction,
            entityUuid: entryUuid,
            op: SyncOp.upsert,
            scope: scope,
          );
        }
      }
      return customers.length;
    });
  }

  /// Whether this device holds ledger rows recorded before any sign-in.
  Future<int> countLocalRows() async {
    final database = await AppDatabase.instance.db;
    final rows = await database.rawQuery(
      'SELECT COUNT(*) AS c FROM customers '
      'WHERE owner_scope = ? AND deleted_at IS NULL',
      <Object?>[AppScope.local],
    );
    return (rows.first['c'] as num?)?.toInt() ?? 0;
  }
}

/// Data access object for transactions.
class TransactionDao {
  Future<List<Transaction>> getAllForCustomer(int customerId) async {
    final database = await AppDatabase.instance.db;
    final rows = await database.query(
      'transactions',
      where: 'customer_id = ? AND owner_scope = ? AND deleted_at IS NULL',
      whereArgs: <Object?>[customerId, AppScope.current],
      orderBy: 'date DESC, id DESC',
    );
    return rows.map(Transaction.fromMap).toList(growable: false);
  }

  Future<int> insert(Transaction transaction) async {
    final database = await AppDatabase.instance.db;
    final scope = AppScope.current;
    final uuid = transaction.uuid ?? const Uuid().v4();
    final stamp = nowIso();

    return database.transaction((txn) async {
      final parent = await txn.query(
        'customers',
        columns: <String>['uuid'],
        where: 'id = ?',
        whereArgs: <Object?>[transaction.customerId],
        limit: 1,
      );
      final customerUuid = parent.isEmpty
          ? null
          : parent.first['uuid'] as String?;

      final id = await txn.insert('transactions', <String, Object?>{
        'uuid': uuid,
        'owner_scope': scope,
        'customer_id': transaction.customerId,
        'customer_uuid': customerUuid,
        'type': transaction.type.name,
        'amount': transaction.amount,
        'note': transaction.note,
        'date': transaction.date,
        'created_at': transaction.createdAt,
        'updated_at': stamp,
        'sync_state': AppScope.isSignedIn
            ? SyncState.pending
            : SyncState.localOnly,
      });
      if (AppScope.isSignedIn) {
        await SyncQueue.enqueue(
          txn,
          entity: SyncEntity.transaction,
          entityUuid: uuid,
          op: SyncOp.upsert,
          scope: scope,
        );
      }
      return id;
    });
  }

  Future<int> update(Transaction transaction) async {
    final database = await AppDatabase.instance.db;
    final scope = AppScope.current;
    final stamp = nowIso();

    return database.transaction((txn) async {
      final rows = await txn.query(
        'transactions',
        columns: <String>['uuid'],
        where: 'id = ? AND owner_scope = ?',
        whereArgs: <Object?>[transaction.id, scope],
        limit: 1,
      );
      if (rows.isEmpty) return 0;
      final uuid = rows.first['uuid'] as String?;

      final count = await txn.update(
        'transactions',
        <String, Object?>{
          'type': transaction.type.name,
          'amount': transaction.amount,
          'note': transaction.note,
          'date': transaction.date,
          'updated_at': stamp,
          if (AppScope.isSignedIn) 'sync_state': SyncState.pending,
        },
        where: 'id = ?',
        whereArgs: <Object?>[transaction.id],
      );

      if (AppScope.isSignedIn && uuid != null && count > 0) {
        await SyncQueue.enqueue(
          txn,
          entity: SyncEntity.transaction,
          entityUuid: uuid,
          op: SyncOp.upsert,
          scope: scope,
        );
      }
      return count;
    });
  }

  Future<int> delete(int id) async {
    final database = await AppDatabase.instance.db;
    if (!AppScope.isSignedIn) {
      return database.delete(
        'transactions',
        where: 'id = ?',
        whereArgs: <Object?>[id],
      );
    }

    final scope = AppScope.current;
    final stamp = nowIso();
    return database.transaction((txn) async {
      final rows = await txn.query(
        'transactions',
        columns: <String>['uuid'],
        where: 'id = ? AND owner_scope = ? AND deleted_at IS NULL',
        whereArgs: <Object?>[id, scope],
        limit: 1,
      );
      if (rows.isEmpty) return 0;
      final uuid = rows.first['uuid'] as String?;

      final count = await txn.update(
        'transactions',
        <String, Object?>{
          'deleted_at': stamp,
          'updated_at': stamp,
          'sync_state': SyncState.pending,
        },
        where: 'id = ?',
        whereArgs: <Object?>[id],
      );
      if (uuid != null) {
        await SyncQueue.enqueue(
          txn,
          entity: SyncEntity.transaction,
          entityUuid: uuid,
          op: SyncOp.delete,
          scope: scope,
        );
      }
      return count;
    });
  }

  /// Running balance for one customer, in paise.
  Future<int> getBalanceForCustomer(int customerId) async {
    final database = await AppDatabase.instance.db;
    final rows = await database.rawQuery(
      '''
      SELECT $_balanceExpression AS balance
      FROM transactions t
      WHERE t.customer_id = ? AND t.owner_scope = ? AND t.deleted_at IS NULL
    ''',
      <Object?>[customerId, AppScope.current],
    );
    return (rows.first['balance'] as num?)?.toInt() ?? 0;
  }
}
