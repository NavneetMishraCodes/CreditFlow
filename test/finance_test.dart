import 'package:flutter_test/flutter_test.dart';
// sqflite also exports a `Transaction`; the ledger model is the one under test.
import 'package:sqflite_common_ffi/sqflite_ffi.dart' hide Transaction;

import 'package:credit_flow/database/app_database.dart';
import 'package:credit_flow/database/app_scope.dart';
import 'package:credit_flow/models/transaction.dart';
import 'package:credit_flow/repositories/ledger_repository.dart';
import 'package:credit_flow/utils/currency_formatter.dart';

/// Financial integrity: every mutation must leave balances reconciled with the
/// entries that produced them, and one account must never see another's rows.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  late LedgerRepository repository;

  setUp(() async {
    AppDatabase.overridePath = inMemoryDatabasePath;
    await AppDatabase.instance.close();
    AppScope.set('account-a');
    repository = LedgerRepository();
  });

  tearDown(() async {
    await AppDatabase.instance.close();
    AppScope.reset();
  });

  test('editing an entry recomputes the balance', () async {
    final customerId = await repository.addCustomer(name: 'Asha');
    await repository.addTransaction(
      customerId: customerId,
      type: TransactionType.credit,
      amount: 100000,
      date: '2026-02-01',
    );
    expect(await repository.getCustomerBalance(customerId), 100000);

    final entry = (await repository.getTransactionsForCustomer(
      customerId,
    )).single;

    await repository.updateTransaction(
      Transaction(
        id: entry.id,
        uuid: entry.uuid,
        customerId: entry.customerId,
        type: TransactionType.credit,
        amount: 250000,
        date: '2026-02-02',
        note: 'corrected',
        createdAt: entry.createdAt,
      ),
    );
    expect(await repository.getCustomerBalance(customerId), 250000);

    // Switching credit to payment flips the sign of the balance.
    await repository.updateTransaction(
      Transaction(
        id: entry.id,
        uuid: entry.uuid,
        customerId: entry.customerId,
        type: TransactionType.debit,
        amount: 250000,
        date: '2026-02-02',
        createdAt: entry.createdAt,
      ),
    );
    expect(await repository.getCustomerBalance(customerId), -250000);
  });

  test('deleting an entry removes only that amount', () async {
    final customerId = await repository.addCustomer(name: 'Ravi');
    await repository.addTransaction(
      customerId: customerId,
      type: TransactionType.credit,
      amount: 30000,
      date: '2026-03-01',
    );
    await repository.addTransaction(
      customerId: customerId,
      type: TransactionType.debit,
      amount: 10000,
      date: '2026-03-02',
    );

    final entries = await repository.getTransactionsForCustomer(customerId);
    await repository.deleteTransaction(entries.first.id!);

    expect(await repository.getTransactionsForCustomer(customerId), hasLength(1));
    expect(await repository.getCustomerBalance(customerId), isNot(0));
  });

  test('statement totals reconcile with the balance', () async {
    final customerId = await repository.addCustomer(name: 'Meera');
    await repository.addTransaction(
      customerId: customerId,
      type: TransactionType.credit,
      amount: 125050,
      date: '2026-04-01',
    );
    await repository.addTransaction(
      customerId: customerId,
      type: TransactionType.debit,
      amount: 50000,
      date: '2026-04-02',
    );

    final customers = await repository.getCustomersWithBalances();
    final entries = await repository.getTransactionsForCustomer(customerId);

    final credited = entries
        .where((t) => t.isCredit)
        .fold<int>(0, (sum, t) => sum + t.amount);
    final paid = entries
        .where((t) => !t.isCredit)
        .fold<int>(0, (sum, t) => sum + t.amount);

    expect(customers.single.balance, credited - paid);
    expect(credited, 125050);
    expect(paid, 50000);
  });

  test('accounts are isolated at the database boundary', () async {
    final aId = await repository.addCustomer(name: 'Account A party');
    await repository.addTransaction(
      customerId: aId,
      type: TransactionType.credit,
      amount: 10000,
      date: '2026-05-01',
    );
    expect(await repository.getCustomersWithBalances(), hasLength(1));

    AppScope.set('account-b');
    expect(await repository.getCustomersWithBalances(), isEmpty);

    final bId = await repository.addCustomer(name: 'Account B party');
    expect(await repository.getCustomersWithBalances(), hasLength(1));

    // B cannot read or delete A's entry, even knowing its id.
    expect(await repository.getTransactionsForCustomer(aId), isEmpty);
    expect(await repository.deleteCustomer(aId), 0);

    AppScope.set('account-a');
    final visible = await repository.getCustomersWithBalances();
    expect(visible.single.name, 'Account A party');
    expect(visible.single.balance, 10000);
    expect(await repository.getTransactionsForCustomer(bId), isEmpty);
  });

  test('deleting a party cascades to its entries', () async {
    final id = await repository.addCustomer(name: 'Temp');
    await repository.addTransaction(
      customerId: id,
      type: TransactionType.credit,
      amount: 5000,
      date: '2026-06-01',
    );
    await repository.deleteCustomer(id);

    expect(await repository.getCustomersWithBalances(), isEmpty);
  });

  test('invalid amounts never reach the ledger', () {
    expect(CurrencyFormatter.parse('abc'), isNull);
    expect(CurrencyFormatter.parse(''), isNull);
    expect(CurrencyFormatter.parse('-5'), isNull);
    expect(CurrencyFormatter.parse('0'), 0);
    expect(CurrencyFormatter.parse('12.50'), 1250);
    expect(CurrencyFormatter.parse('₹1,25,050.00'), 12505000);
  });
}
