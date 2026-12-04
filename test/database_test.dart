import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:credit_flow/database/app_database.dart';
import 'package:credit_flow/models/transaction.dart';
import 'package:credit_flow/repositories/ledger_repository.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() {
    AppDatabase.overridePath = inMemoryDatabasePath;
  });

  tearDown(() async {
    await AppDatabase.instance.close();
  });

  test(
    'balance is computed in SQLite and cascade delete clears entries',
    () async {
      final repository = LedgerRepository();
      final id = await repository.addCustomer(name: 'Asha');

      await repository.addTransaction(
        customerId: id,
        type: TransactionType.credit,
        amount: 50000,
        date: '2026-01-10',
      );
      await repository.addTransaction(
        customerId: id,
        type: TransactionType.debit,
        amount: 20000,
        date: '2026-01-11',
      );

      final customers = await repository.getCustomersWithBalances();
      expect(customers, hasLength(1));
      expect(customers.single.balance, 30000);
      expect(await repository.getTransactionsForCustomer(id), hasLength(2));

      await repository.deleteCustomer(id);
      expect(await repository.getCustomersWithBalances(), isEmpty);
      // Only true when PRAGMA foreign_keys is enabled on the connection.
      expect(await repository.getTransactionsForCustomer(id), isEmpty);
    },
  );

  test('a party with no entries balances to zero', () async {
    final repository = LedgerRepository();
    final id = await repository.addCustomer(name: 'Ravi');

    final customers = await repository.getCustomersWithBalances();
    expect(customers.single.balance, 0);
    expect(await repository.getCustomerBalance(id), 0);
  });
}
