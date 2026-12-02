import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart' hide Transaction;

import 'package:credit_flow/models/customer.dart';
import 'package:credit_flow/models/transaction.dart';

/// Net balance for a customer, computed inside SQLite.
///
/// Positive = receivable (they owe you), negative = payable (you owe them).
const String _balanceExpression = '''
        COALESCE(SUM(CASE WHEN t.type = 'credit' THEN t.amount ELSE 0 END), 0) -
        COALESCE(SUM(CASE WHEN t.type = 'debit' THEN t.amount ELSE 0 END), 0)''';

/// Singleton SQLite database for CreditFlow.
///
/// All ledger data lives in a single on-device SQLite file (`khata.db`).
/// No network, no cloud sync — everything is local.
class AppDatabase {
  AppDatabase._();

  static final AppDatabase instance = AppDatabase._();

  /// Test hook: when set, the database opens at this path instead of the
  /// documents directory (tests use `inMemoryDatabasePath`). Production code
  /// leaves this null.
  static String? overridePath;

  static Database? _db;

  Future<Database> get db async => _db ??= await _open();

  Future<Database> _open() async {
    final path = overridePath ??
        join((await getApplicationDocumentsDirectory()).path, 'khata.db');
    return openDatabase(
      path,
      version: 1,
      onConfigure: _configure,
      onCreate: _createSchema,
    );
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

    // Serves both the per-customer history and its balance aggregate.
    await db.execute('''
      CREATE INDEX idx_transactions_customer_date
      ON transactions(customer_id, date)
    ''');
  }

  Future<void> close() async {
    final database = _db;
    _db = null;
    await database?.close();
  }
}

/// Data access object for customers.
class CustomerDao {
  /// Every customer with their balance, in one query (no per-row round trip).
  Future<List<Customer>> getAllWithBalances() async {
    final database = await AppDatabase.instance.db;
    final rows = await database.rawQuery('''
      SELECT
        c.id, c.name, c.phone, c.address, c.created_at,
        $_balanceExpression AS balance
      FROM customers c
      LEFT JOIN transactions t ON t.customer_id = c.id
      GROUP BY c.id
      ORDER BY c.name COLLATE NOCASE ASC
    ''');
    return rows.map(Customer.fromMap).toList(growable: false);
  }

  Future<Customer?> getWithBalance(int id) async {
    final database = await AppDatabase.instance.db;
    final rows = await database.rawQuery('''
      SELECT
        c.id, c.name, c.phone, c.address, c.created_at,
        $_balanceExpression AS balance
      FROM customers c
      LEFT JOIN transactions t ON t.customer_id = c.id
      WHERE c.id = ?
      GROUP BY c.id
      LIMIT 1
    ''', [id]);
    if (rows.isEmpty) return null;
    return Customer.fromMap(rows.first);
  }

  Future<int> insert(Customer customer) async {
    final database = await AppDatabase.instance.db;
    return database.insert('customers', customer.toMap());
  }

  Future<int> update(Customer customer) async {
    final database = await AppDatabase.instance.db;
    return database.update(
      'customers',
      customer.toMap(),
      where: 'id = ?',
      whereArgs: [customer.id],
    );
  }

  Future<int> delete(int id) async {
    final database = await AppDatabase.instance.db;
    // ON DELETE CASCADE (enabled in _configure) removes their transactions.
    return database.delete('customers', where: 'id = ?', whereArgs: [id]);
  }
}

/// Data access object for transactions.
class TransactionDao {
  Future<List<Transaction>> getAllForCustomer(int customerId) async {
    final database = await AppDatabase.instance.db;
    final rows = await database.query(
      'transactions',
      where: 'customer_id = ?',
      whereArgs: [customerId],
      orderBy: 'date DESC, id DESC',
    );
    return rows.map(Transaction.fromMap).toList(growable: false);
  }

  Future<int> insert(Transaction transaction) async {
    final database = await AppDatabase.instance.db;
    return database.insert('transactions', transaction.toMap());
  }

  Future<int> update(Transaction transaction) async {
    final database = await AppDatabase.instance.db;
    return database.update(
      'transactions',
      transaction.toMap(),
      where: 'id = ?',
      whereArgs: [transaction.id],
    );
  }

  Future<int> delete(int id) async {
    final database = await AppDatabase.instance.db;
    return database.delete('transactions', where: 'id = ?', whereArgs: [id]);
  }

  /// Running balance for one customer, in paise.
  Future<int> getBalanceForCustomer(int customerId) async {
    final database = await AppDatabase.instance.db;
    final rows = await database.rawQuery('''
      SELECT $_balanceExpression AS balance
      FROM transactions t
      WHERE t.customer_id = ?
    ''', [customerId]);
    return (rows.first['balance'] as num?)?.toInt() ?? 0;
  }
}
