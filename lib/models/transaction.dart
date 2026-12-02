import 'package:credit_flow/utils/currency_formatter.dart';
import 'package:credit_flow/utils/date_formatter.dart';

/// Type of ledger entry.
enum TransactionType {
  /// You gave credit to the customer — they owe you (receivable).
  credit,
  /// The customer paid you back — you received money (payment).
  debit,
}

extension TransactionTypeX on TransactionType {
  String get label {
    switch (this) {
      case TransactionType.credit:
        return 'Credit';
      case TransactionType.debit:
        return 'Payment';
    }
  }

  /// The sign applied to the balance when this transaction is added.
  /// credit adds to receivable (+), debit subtracts (-).
  int get balanceSign {
    switch (this) {
      case TransactionType.credit:
        return 1;
      case TransactionType.debit:
        return -1;
    }
  }
}

/// A single ledger entry against a customer.
///
/// [amount] is stored in integer paise to avoid floating-point errors.
class Transaction {
  final int? id;
  final int customerId;
  final TransactionType type;
  final int amount; // paise
  final String? note;
  final String date; // ISO8601 yyyy-MM-dd
  final String createdAt; // ISO8601

  Transaction({
    this.id,
    required this.customerId,
    required this.type,
    required this.amount,
    this.note,
    required this.date,
    required this.createdAt,
  });

  /// Human-readable date for display.
  String get dateDisplay => DateFormatter.display(date);

  /// Formatted amount with currency symbol.
  String get amountDisplay => CurrencyFormatter.format(amount);

  /// Whether this transaction increases the customer's receivable balance.
  bool get isCredit => type == TransactionType.credit;

  Transaction copyWith({
    int? id,
    int? customerId,
    TransactionType? type,
    int? amount,
    String? note,
    String? date,
    String? createdAt,
  }) {
    return Transaction(
      id: id ?? this.id,
      customerId: customerId ?? this.customerId,
      type: type ?? this.type,
      amount: amount ?? this.amount,
      note: note ?? this.note,
      date: date ?? this.date,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  factory Transaction.fromMap(Map<String, dynamic> map) {
    return Transaction(
      id: map['id'] as int?,
      customerId: map['customer_id'] as int,
      type: TransactionType.values.firstWhere(
        (t) => t.toString() == 'TransactionType.${map['type']}',
        orElse: () => TransactionType.credit,
      ),
      amount: map['amount'] as int,
      note: map['note'] as String?,
      date: map['date'] as String,
      createdAt: map['created_at'] as String,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'customer_id': customerId,
      'type': type.toString().split('.').last,
      'amount': amount,
      'note': note,
      'date': date,
      'created_at': createdAt,
    };
  }

  @override
  String toString() {
    return 'Transaction(id: $id, customerId: $customerId, type: $type, amount: $amount, date: $date)';
  }
}
