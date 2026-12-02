import 'package:credit_flow/database/app_database.dart';
import 'package:credit_flow/models/customer.dart';
import 'package:credit_flow/models/transaction.dart';
import 'package:credit_flow/utils/date_formatter.dart';

/// Single source of truth for all ledger operations.
///
/// Wraps the DAOs; providers and screens talk to this layer only.
class LedgerRepository {
  LedgerRepository({
    CustomerDao? customerDao,
    TransactionDao? transactionDao,
  })  : _customerDao = customerDao ?? CustomerDao(),
        _transactionDao = transactionDao ?? TransactionDao();

  final CustomerDao _customerDao;
  final TransactionDao _transactionDao;

  // ---- Customers ----

  /// All customers with their current balance, resolved in a single query.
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

  /// Deletes a customer and, via SQL cascade, all of their entries.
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
}
