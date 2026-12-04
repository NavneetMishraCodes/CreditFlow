import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:credit_flow/config/supabase_config.dart';

/// The server half of synchronisation.
///
/// Kept behind an interface so the engine can be exercised against an in-memory
/// fake in tests, and so nothing in the engine knows the Supabase SDK.
abstract class SyncBackend {
  Future<void> upsertProfile(Map<String, Object?> row);
  Future<void> upsertBusiness(Map<String, Object?> row);
  Future<void> upsertCustomer(Map<String, Object?> row);
  Future<void> upsertTransaction(Map<String, Object?> row);
  Future<void> deleteRow(String table, String id);
  Future<Map<String, Object?>?> fetchProfile(String userId);

  /// Rows visible to [userId] whose `updated_at` is newer than [since].
  ///
  /// Includes soft-deleted rows (non-null `deleted_at`) so deletions propagate.
  Future<List<Map<String, Object?>>> fetchRows(
    String table, {
    required String userId,
    String? since,
  });
}

/// Postgrest implementation. Every request runs as the signed-in user, so Row
/// Level Security decides what comes back — the client never supplies an owner
/// id to filter with, it only mirrors `auth.uid()` on writes.
class SupabaseSyncBackend implements SyncBackend {
  SupabaseSyncBackend({this.client});

  final SupabaseClient? client;

  SupabaseClient get _db => client ?? SupabaseConfig.client;

  static const int _pageSize = 500;

  @override
  Future<void> upsertProfile(Map<String, Object?> row) =>
      _upsert('profiles', row);

  @override
  Future<void> upsertBusiness(Map<String, Object?> row) =>
      _upsert('businesses', row);

  @override
  Future<void> upsertCustomer(Map<String, Object?> row) =>
      _upsert('customers', row);

  @override
  Future<void> upsertTransaction(Map<String, Object?> row) =>
      _upsert('transactions', row);

  /// `id` is the client-generated UUID, so an upsert that is retried after a
  /// dropped response simply rewrites the same row instead of duplicating it.
  Future<void> _upsert(String table, Map<String, Object?> row) async {
    await _db.from(table).upsert(row, onConflict: 'id');
  }

  @override
  Future<void> deleteRow(String table, String id) async {
    await _db.from(table).delete().eq('id', id);
  }

  @override
  Future<Map<String, Object?>?> fetchProfile(String userId) async {
    final rows = await _db.from('profiles').select().eq('id', userId).limit(1);
    if (rows.isEmpty) return null;
    return Map<String, Object?>.from(rows.first);
  }

  @override
  Future<List<Map<String, Object?>>> fetchRows(
    String table, {
    required String userId,
    String? since,
  }) async {
    final out = <Map<String, Object?>>[];
    var offset = 0;
    while (true) {
      var query = _db.from(table).select().eq('user_id', userId);
      if (since != null && since.isNotEmpty) {
        query = query.gt('updated_at', since);
      }
      final rows = await query
          .order('updated_at', ascending: true)
          .range(offset, offset + _pageSize - 1);
      out.addAll(rows.map(Map<String, Object?>.from));
      if (rows.length < _pageSize) break;
      offset += _pageSize;
    }
    return out;
  }
}
