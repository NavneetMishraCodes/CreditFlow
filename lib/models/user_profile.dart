/// The CreditFlow profile belonging to one authenticated Supabase user.
///
/// The primary key is the `auth.users.id` UUID, so a profile can never be
/// attached to a different account — locally or in Postgres.
class UserProfile {
  const UserProfile({
    required this.id,
    required this.fullName,
    this.email,
    this.businessName,
    this.phone,
    required this.createdAt,
    required this.updatedAt,
    this.isComplete = true,
    this.syncState = 'pending',
  });

  final String id;
  final String fullName;
  final String? email;
  final String? businessName;
  final String? phone;
  final String createdAt;
  final String updatedAt;

  /// False while a registration form has been started but not submitted, so the
  /// app can reopen it with the saved values instead of starting over.
  final bool isComplete;

  final String syncState;

  /// First letter for the avatar chip.
  String get initial {
    final trimmed = fullName.trim();
    if (trimmed.isEmpty) return '?';
    return String.fromCharCode(trimmed.runes.first).toUpperCase();
  }

  /// Display name falling back to the email local part.
  String get displayName {
    final trimmed = fullName.trim();
    if (trimmed.isNotEmpty) return trimmed;
    final mail = email;
    if (mail != null && mail.contains('@')) return mail.split('@').first;
    return 'CreditFlow user';
  }

  UserProfile copyWith({
    String? fullName,
    String? email,
    String? businessName,
    String? phone,
    String? updatedAt,
    bool? isComplete,
    String? syncState,
  }) {
    return UserProfile(
      id: id,
      fullName: fullName ?? this.fullName,
      email: email ?? this.email,
      businessName: businessName ?? this.businessName,
      phone: phone ?? this.phone,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      isComplete: isComplete ?? this.isComplete,
      syncState: syncState ?? this.syncState,
    );
  }

  factory UserProfile.fromLocalMap(Map<String, Object?> map) {
    return UserProfile(
      id: map['id']! as String,
      fullName: (map['full_name'] as String?) ?? '',
      email: map['email'] as String?,
      businessName: map['business_name'] as String?,
      phone: map['phone'] as String?,
      createdAt:
          (map['created_at'] as String?) ??
          DateTime.now().toUtc().toIso8601String(),
      updatedAt:
          (map['updated_at'] as String?) ??
          DateTime.now().toUtc().toIso8601String(),
      isComplete: (map['is_complete'] as int? ?? 1) == 1,
      syncState: (map['sync_state'] as String?) ?? 'pending',
    );
  }

  /// Supabase row. `id` is the user UUID and is also the RLS owner.
  Map<String, Object?> toRemote() {
    return <String, Object?>{
      'id': id,
      'full_name': fullName,
      'business_name': businessName,
      'phone': phone,
      'created_at': createdAt,
      'updated_at': updatedAt,
    };
  }

  factory UserProfile.fromRemoteMap(Map<String, Object?> map) {
    return UserProfile(
      id: map['id']! as String,
      fullName: (map['full_name'] as String?) ?? '',
      email: map['email'] as String?,
      businessName: map['business_name'] as String?,
      phone: map['phone'] as String?,
      createdAt:
          (map['created_at'] as String?) ??
          DateTime.now().toUtc().toIso8601String(),
      updatedAt:
          (map['updated_at'] as String?) ??
          DateTime.now().toUtc().toIso8601String(),
      isComplete: true,
      syncState: 'synced',
    );
  }
}
