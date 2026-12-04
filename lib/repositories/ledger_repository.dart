import 'package:credit_flow/database/app_database.dart';
import 'package:credit_flow/database/app_scope.dart';
import 'package:credit_flow/models/customer.dart';
import 'package:credit_flow/models/transaction.dart';
import 'package:credit_flow/utils/date_formatter.dart';

/// Single source of truth for all ledger operations.
///
/// Wraps the DAOs; providers and screens talk to this layer only. Every write
/// goes to SQLite first and, for a signed-in account, also queues a sync task —
/// the UI never waits for the network.
class LedgerRepository {
  LedgerRepository({CustomerDao? customerDao, TransactionDao? transactionDao})
    : _customerDao = customerDao ?? CustomerDao(),
      _transactionDao = transactionDao ?? TransactionDao();

  final CustomerDao _customerDao;
  final TransactionDao _transactionDao;

  // ---- Customers ----

  /// All customers of the active account with their current balance, resolved in
  /// a single query.
  Future<List<Customer>> getCustomersWithBalances() =>
      _customerDao.getAllWithBalances();

  /// Inserts a customer, stamped with today's date.
  Future<int> addCustomer({
    required String name,
    String? phone,
    String? address,
  }) {
    return _customerDao.insert(
      Customer(
        name: name,
        phone: phone,
        address: address,
        createdAt: DateFormatter.todayIso(),
      ),
    );
  }

  Future<int> updateCustomer(Customer customer) =>
      _customerDao.update(customer);

  /// Deletes a customer and, via SQL cascade, all of their entries. For a
  /// signed-in account this writes tombstones so the deletion propagates.
  Future<int> deleteCustomer(int id) => _customerDao.delete(id);

  // ---- Transactions ----

  Future<List<Transaction>> getTransactionsForCustomer(int customerId) =>
      _transactionDao.getAllForCustomer(customerId);

  Future<int> addTransaction({
    required int customerId,
    required TransactionType type,
    required int amount, // paise
    String? note,
    required String date, // ISO8601 yyyy-MM-dd
  }) {
    return _transactionDao.insert(
      Transaction(
        customerId: customerId,
        type: type,
        amount: amount,
        note: note,
        date: date,
        createdAt: DateTime.now().toUtc().toIso8601String(),
      ),
    );
  }

  Future<int> updateTransaction(Transaction transaction) =>
      _transactionDao.update(transaction);

  Future<int> deleteTransaction(int id) => _transactionDao.delete(id);

  /// Current running balance for a customer, in paise.
  Future<int> getCustomerBalance(int customerId) =>
      _transactionDao.getBalanceForCustomer(customerId);

  // ---- Device ledger adoption (v1 migration path) ----

  /// How many parties were recorded on this device before any sign-in.
  Future<int> countDeviceRows() => _customerDao.countLocalRows();

  /// Moves the device-only rows into the current account's scope and queues them
  /// for upload. Nothing is deleted and nothing is copied, so it is safe to call
  /// twice.
  Future<int> adoptDeviceLedger() {
    if (!AppScope.isSignedIn) return Future<int>.value(0);
    return _customerDao.adoptLocalRows(scope: AppScope.current);
  }
}
