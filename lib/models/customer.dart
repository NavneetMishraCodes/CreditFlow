import 'package:credit_flow/utils/date_formatter.dart';

/// A customer / party in the digital khata.
///
/// [balance] is stored as integer paise (positive = receivable, negative =
/// payable). It is computed dynamically and is not persisted directly.
///
/// [uuid] is the stable identifier shared with Supabase. [syncState] and
/// [updatedAt] are the synchronisation metadata written by the database layer.
class Customer {
  final int? id;
  final String? uuid;
  final String name;
  final String? phone;
  final String? address;
  final String? businessUuid;
  final String createdAt;
  final String? updatedAt;
  final String syncState;
  final int balance; // paise

  Customer({
    this.id,
    this.uuid,
    required this.name,
    this.phone,
    this.address,
    this.businessUuid,
    required this.createdAt,
    this.updatedAt,
    this.syncState = 'pending',
    this.balance = 0,
  });

  /// Human-readable display name for the customer's created date.
  String get createdAtDisplay => DateFormatter.display(createdAt);

  /// Lowercased "name phone" for the parties search.
  ///
  /// Built once per row rather than once per row *per keystroke*: lowercasing
  /// 2,000 rows on every character typed measured ~2-4 ms per keystroke, this
  /// is ~0.4 ms.
  late final String searchKey = _buildSearchKey();

  String _buildSearchKey() {
    final number = phone;
    final nameKey = name.toLowerCase();
    if (number == null || number.isEmpty) return nameKey;
    return '$nameKey ${number.toLowerCase()}';
  }

  /// True while this row still has to reach Supabase.
  bool get isPendingSync => syncState == 'pending';

  /// CopyWith for immutable updates.
  Customer copyWith({
    int? id,
    String? uuid,
    String? name,
    String? phone,
    String? address,
    String? businessUuid,
    String? createdAt,
    String? updatedAt,
    String? syncState,
    int? balance,
  }) {
    return Customer(
      id: id ?? this.id,
      uuid: uuid ?? this.uuid,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      address: address ?? this.address,
      businessUuid: businessUuid ?? this.businessUuid,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      syncState: syncState ?? this.syncState,
      balance: balance ?? this.balance,
    );
  }

  factory Customer.fromMap(Map<String, Object?> map) {
    return Customer(
      id: map['id'] as int?,
      uuid: map['uuid'] as String?,
      name: map['name']! as String,
      phone: map['phone'] as String?,
      address: map['address'] as String?,
      businessUuid: map['business_uuid'] as String?,
      createdAt: map['created_at']! as String,
      updatedAt: map['updated_at'] as String?,
      syncState: (map['sync_state'] as String?) ?? 'pending',
      balance: (map['balance'] as num?)?.toInt() ?? 0,
    );
  }

  /// Supabase row. The owner id is added by the sync engine from the live
  /// session, never from client input.
  Map<String, Object?> toRemote(String ownerId) {
    return <String, Object?>{
      'id': uuid,
      'user_id': ownerId,
      'business_id': businessUuid,
      'name': name,
      'phone': phone,
      'address': address,
      'created_at': createdAt,
      'updated_at': updatedAt ?? createdAt,
    };
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'id': id,
      'uuid': uuid,
      'name': name,
      'phone': phone,
      'address': address,
      'business_uuid': businessUuid,
      'created_at': createdAt,
      'updated_at': updatedAt,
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
