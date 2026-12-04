import 'package:flutter/foundation.dart';

import 'package:credit_flow/database/app_scope.dart';
import 'package:credit_flow/models/customer.dart';
import 'package:credit_flow/models/transaction.dart';
import 'package:credit_flow/repositories/ledger_repository.dart';

/// ChangeNotifier that exposes ledger data to the UI.
///
/// Loads customers with balances on startup and re-queries after every
/// mutation, so every screen reads from one consistent snapshot. All reads are
/// scoped to the active account, so switching accounts swaps the whole data set.
class LedgerProvider extends ChangeNotifier {
  LedgerProvider({LedgerRepository? repository})
    : _repository = repository ?? LedgerRepository();

  final LedgerRepository _repository;

  /// Set by [SyncController] so every successful local write schedules a sync
  /// pass. Without this a new entry only reached the cloud on the next launch.
  VoidCallback? onLocalChange;

  List<Customer> _customers = const <Customer>[];
  bool _isLoading = false;
  bool _hasLoaded = false;
  String? _loadError;
  String? _boundScope;

  // Derived once per load instead of once per rebuild. The dashboard reads all
  // four on every build, and each was a separate pass over the whole ledger.
  int _totalReceivable = 0;
  int _totalPayable = 0;
  int _netPosition = 0;
  int _settledCount = 0;
  Map<int, Customer> _byId = const <int, Customer>{};

  /// Increments per load so a slow query for a previous account can never
  /// overwrite the current account's rows.
  int _loadToken = 0;

  List<Customer> get customers => _customers;
  bool get isLoading => _isLoading;

  /// True once the first read finished, so an empty list can be shown as
  /// "no customers" instead of a loading spinner.
  bool get hasLoaded => _hasLoaded;

  /// Non-null when the ledger itself could not be read.
  String? get loadError => _loadError;

  /// The account whose rows are currently loaded.
  String get scope => _boundScope ?? AppScope.current;

  /// Total receivable (customers who owe you) in paise.
  int get totalReceivable => _totalReceivable;

  /// Total payable (you owe customers) in paise, as a positive magnitude.
  int get totalPayable => _totalPayable;

  /// Net position in paise (positive = net receivable).
  int get netPosition => _netPosition;

  /// Parties whose balance is exactly zero.
  int get settledCount => _settledCount;

  /// Replaces the snapshot and its derived totals in one pass.
  void _apply(List<Customer> rows) {
    var receivable = 0;
    var payable = 0;
    var net = 0;
    var settled = 0;
    final byId = <int, Customer>{};
    for (final customer in rows) {
      final balance = customer.balance;
      net += balance;
      if (balance > 0) {
        receivable += balance;
      } else if (balance < 0) {
        payable -= balance;
      } else {
        settled++;
      }
      final id = customer.id;
      if (id != null) byId[id] = customer;
    }
    _customers = rows;
    _totalReceivable = receivable;
    _totalPayable = payable;
    _netPosition = net;
    _settledCount = settled;
    _byId = byId;
  }

  Future<void> load() async {
    final token = ++_loadToken;
    // Only the very first read shows a loading state, so only it needs the
    // extra frame. A reload after a write used to notify twice, rebuilding every
    // listening screen before and after the query.
    if (!_hasLoaded) {
      _isLoading = true;
      notifyListeners();
    }
    try {
      final rows = await _repository.getCustomersWithBalances();
      if (token != _loadToken) return;
      _apply(rows);
      _loadError = null;
    } catch (error) {
      if (token != _loadToken) return;
      _loadError = error.toString();
    } finally {
      if (token == _loadToken) {
        _isLoading = false;
        _hasLoaded = true;
        notifyListeners();
      }
    }
  }

  /// Detaches from the previous account synchronously, without notifying.
  ///
  /// Called from `initState`, i.e. during a build, so it must not call
  /// [notifyListeners]. Clearing the snapshot here means the first frame after an
  /// account switch shows a loading state instead of the previous account's
  /// balances. Follow it with [load].
  void prepareForScope(String scope) {
    AppScope.set(scope);
    if (_boundScope == scope) return;
    _boundScope = scope;
    _customers = const <Customer>[];
    _byId = const <int, Customer>{};
    _totalReceivable = 0;
    _totalPayable = 0;
    _netPosition = 0;
    _settledCount = 0;
    _hasLoaded = false;
    _isLoading = true;
    _loadError = null;
    _loadToken++;
  }

  Customer? customerById(int id) => _byId[id];

  Future<List<Transaction>> transactionsFor(int customerId) =>
      _repository.getTransactionsForCustomer(customerId);

  /// Count of parties recorded on this device before any sign-in.
  Future<int> countDeviceRows() => _repository.countDeviceRows();

  /// Moves pre-auth device rows into the active account and reloads.
  Future<int> adoptDeviceLedger() async {
    final moved = await _repository.adoptDeviceLedger();
    if (moved > 0) await load();
    return moved;
  }

  // Mutations rethrow on failure so the calling screen can tell the user;
  // the in-memory snapshot is only replaced after a successful write.

  Future<void> addCustomer({
    required String name,
    String? phone,
    String? address,
  }) async {
    await _repository.addCustomer(name: name, phone: phone, address: address);
    onLocalChange?.call();
    await load();
  }

  Future<void> updateCustomer(Customer customer) async {
    await _repository.updateCustomer(customer);
    onLocalChange?.call();
    await load();
  }

  Future<void> deleteCustomer(int id) async {
    await _repository.deleteCustomer(id);
    onLocalChange?.call();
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
    onLocalChange?.call();
    await load();
  }

  /// Edits an existing entry in place; the balance is derived, so it recomputes
  /// from the same SQL on the reload.
  Future<void> updateTransaction(Transaction transaction) async {
    await _repository.updateTransaction(transaction);
    onLocalChange?.call();
    await load();
  }

  Future<void> deleteTransaction(int id) async {
    await _repository.deleteTransaction(id);
    onLocalChange?.call();
    await load();
  }
}
