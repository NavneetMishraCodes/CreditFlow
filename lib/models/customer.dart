import 'package:credit_flow/utils/date_formatter.dart';

/// A customer / party in the digital khata.
///
/// [balance] is stored as integer paise (positive = receivable, negative =
/// payable). It is computed dynamically and is not persisted directly.
class Customer {
  final int? id;
  final String name;
  final String? phone;
  final String? address;
  final String createdAt;
  final int balance; // paise

  Customer({
    this.id,
    required this.name,
    this.phone,
    this.address,
    required this.createdAt,
    this.balance = 0,
  });

  /// Human-readable display name for the customer's created date.
  String get createdAtDisplay => DateFormatter.display(createdAt);

  /// CopyWith for immutable updates.
  Customer copyWith({
    int? id,
    String? name,
    String? phone,
    String? address,
    String? createdAt,
    int? balance,
  }) {
    return Customer(
      id: id ?? this.id,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      address: address ?? this.address,
      createdAt: createdAt ?? this.createdAt,
      balance: balance ?? this.balance,
    );
  }

  factory Customer.fromMap(Map<String, dynamic> map) {
    return Customer(
      id: map['id'] as int?,
      name: map['name'] as String,
      phone: map['phone'] as String?,
      address: map['address'] as String?,
      createdAt: map['created_at'] as String,
      balance: (map['balance'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'phone': phone,
      'address': address,
      'created_at': createdAt,
    };
  }

  @override
  String toString() {
    return 'Customer(id: $id, name: $name, phone: $phone, balance: $balance)';
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Customer &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          name == other.name;

  @override
  int get hashCode => id.hashCode ^ name.hashCode;
}
