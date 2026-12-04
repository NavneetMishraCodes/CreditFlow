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
/// [uuid] and [customerUuid] are the identifiers shared with Supabase; the
/// integer [customerId] stays the local foreign key.
class Transaction {
  final int? id;
  final String? uuid;
  final int customerId;
  final String? customerUuid;
  final TransactionType type;
  final int amount; // paise
  final String? note;
  final String date; // ISO8601 yyyy-MM-dd
  final String createdAt; // ISO8601
  final String? updatedAt;
  final String syncState;

  Transaction({
    this.id,
    this.uuid,
    required this.customerId,
    this.customerUuid,
    required this.type,
    required this.amount,
    this.note,
    required this.date,
    required this.createdAt,
    this.updatedAt,
    this.syncState = 'pending',
  });

  /// Human-readable date for display.
  String get dateDisplay => DateFormatter.display(date);

  /// Formatted amount with currency symbol.
  String get amountDisplay => CurrencyFormatter.format(amount);

  /// Whether this transaction increases the customer's receivable balance.
  bool get isCredit => type == TransactionType.credit;

  Transaction copyWith({
    int? id,
    String? uuid,
    int? customerId,
    String? customerUuid,
    TransactionType? type,
    int? amount,
    String? note,
    String? date,
    String? createdAt,
    String? updatedAt,
    String? syncState,
  }) {
    return Transaction(
      id: id ?? this.id,
      uuid: uuid ?? this.uuid,
      customerId: customerId ?? this.customerId,
      customerUuid: customerUuid ?? this.customerUuid,
      type: type ?? this.type,
      amount: amount ?? this.amount,
      note: note ?? this.note,
      date: date ?? this.date,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      syncState: syncState ?? this.syncState,
    );
  }

  factory Transaction.fromMap(Map<String, Object?> map) {
    return Transaction(
      id: map['id'] as int?,
      uuid: map['uuid'] as String?,
      customerId: map['customer_id']! as int,
      customerUuid: map['customer_uuid'] as String?,
      type: TransactionType.values.firstWhere(
        (t) => t.name == map['type'],
        orElse: () => TransactionType.credit,
      ),
      amount: map['amount']! as int,
      note: map['note'] as String?,
      date: map['date']! as String,
      createdAt: map['created_at']! as String,
      updatedAt: map['updated_at'] as String?,
      syncState: (map['sync_state'] as String?) ?? 'pending',
    );
  }

  /// Supabase row. `user_id` comes from the live session, never from the UI.
  Map<String, Object?> toRemote(String ownerId) {
    return <String, Object?>{
      'id': uuid,
      'user_id': ownerId,
      'customer_id': customerUuid,
      'type': type.name,
      'amount': amount,
      'note': note,
      'date': date,
      'created_at': createdAt,
      'updated_at': updatedAt ?? createdAt,
    };
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'id': id,
      'uuid': uuid,
      'customer_id': customerId,
      'customer_uuid': customerUuid,
      'type': type.name,
      'amount': amount,
      'note': note,
      'date': date,
      'created_at': createdAt,
      'updated_at': updatedAt,
    };
  }

  @override
  String toString() {
    return 'Transaction(id: $id, customerId: $customerId, type: $type, amount: $amount, date: $date)';
  }
}
