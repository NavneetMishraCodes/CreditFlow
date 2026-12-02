import 'package:flutter/foundation.dart';

import 'package:credit_flow/models/customer.dart';
import 'package:credit_flow/models/transaction.dart';
import 'package:credit_flow/repositories/ledger_repository.dart';

/// ChangeNotifier that exposes ledger data to the UI.
///
/// Loads customers with balances on startup and re-queries after every
/// mutation, so every screen reads from one consistent snapshot.
class LedgerProvider extends ChangeNotifier {
  LedgerProvider({LedgerRepository? repository})
      : _repository = repository ?? LedgerRepository();

  final LedgerRepository _repository;

  List<Customer> _customers = const <Customer>[];
  bool _isLoading = false;
  bool _hasLoaded = false;
  String? _loadError;

  List<Customer> get customers => _customers;
  bool get isLoading => _isLoading;

  /// True once the first read finished, so an empty list can be shown as
  /// "no customers" instead of a loading spinner.
  bool get hasLoaded => _hasLoaded;

  /// Non-null when the ledger itself could not be read.
  String? get loadError => _loadError;

  /// Total receivable (customers who owe you) in paise.
  int get totalReceivable => _customers.fold<int>(
        0,
        (sum, customer) => customer.balance > 0 ? sum + customer.balance : sum,
      );

  /// Total payable (you owe customers) in paise, as a positive magnitude.
  int get totalPayable => _customers.fold<int>(
        0,
        (sum, customer) => customer.balance < 0 ? sum - customer.balance : sum,
      );

  /// Net position in paise (positive = net receivable).
  int get netPosition =>
      _customers.fold<int>(0, (sum, customer) => sum + customer.balance);

  Future<void> load() async {
    _isLoading = true;
    notifyListeners();
    try {
      _customers = await _repository.getCustomersWithBalances();
      _loadError = null;
    } catch (error) {
      _loadError = error.toString();
    } finally {
      _isLoading = false;
      _hasLoaded = true;
      notifyListeners();
    }
  }

  Customer? customerById(int id) {
    for (final customer in _customers) {
      if (customer.id == id) return customer;
    }
    return null;
  }

  Future<List<Transaction>> transactionsFor(int customerId) =>
      _repository.getTransactionsForCustomer(customerId);

  // Mutations rethrow on failure so the calling screen can tell the user;
  // the in-memory snapshot is only replaced after a successful write.

  Future<void> addCustomer({
    required String name,
    String? phone,
    String? address,
  }) async {
    await _repository.addCustomer(name: name, phone: phone, address: address);
    await load();
  }

  Future<void> updateCustomer(Customer customer) async {
    await _repository.updateCustomer(customer);
    await load();
  }

  Future<void> deleteCustomer(int id) async {
    await _repository.deleteCustomer(id);
    await load();
  }

  Future<void> addTransaction({
    required int customerId,
    required TransactionType type,
    required int amount, // paise
    String? note,
    required String date, // ISO8601
  }) async {
    await _repository.addTransaction(
      customerId: customerId,
      type: type,
      amount: amount,
      note: note,
      date: date,
    );
    await load();
  }

  Future<void> deleteTransaction(int id) async {
    await _repository.deleteTransaction(id);
    await load();
  }
}
