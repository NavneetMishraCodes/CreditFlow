import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:credit_flow/config/supabase_config.dart';
import 'package:credit_flow/database/app_database.dart';
import 'package:credit_flow/database/app_scope.dart';
import 'package:credit_flow/database/sync_store.dart';
import 'package:credit_flow/models/user_profile.dart';
import 'package:credit_flow/sync/sync_api.dart';
import 'package:credit_flow/sync/sync_entities.dart';

/// Reads and writes the CreditFlow profile in both stores.
///
/// SQLite is written first so the app can open straight into the dashboard with
/// no network; the cloud row is queued through the same outbox as everything
/// else.
class AuthRepository {
  AuthRepository({this.client, this.backend});

  final SupabaseClient? client;
  final SyncBackend? backend;

  SyncBackend get _sync => backend ?? SupabaseSyncBackend(client: client);

  Future<UserProfile?> loadLocalProfile(String userId) async {
    final db = await AppDatabaseHandle.database();
    final rows = await db.query(
      'profiles',
      where: 'id = ?',
      whereArgs: <Object?>[userId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return UserProfile.fromLocalMap(rows.first);
  }

  /// Upserts the profile locally. A completed profile is also queued for upload;
  /// an unfinished draft is not, so a half-typed registration never reaches the
  /// server.
  Future<void> saveLocalProfile(UserProfile profile) async {
    final db = await AppDatabaseHandle.database();
    final scope = AppScope.current;

    await db.transaction((txn) async {
      final existing = await txn.query(
        'profiles',
        columns: <String>['id'],
        where: 'id = ?',
        whereArgs: <Object?>[profile.id],
        limit: 1,
      );

      final values = <String, Object?>{
        'id': profile.id,
        'email': profile.email,
        'full_name': profile.fullName,
        'business_name': profile.businessName,
        'phone': profile.phone,
        'created_at': profile.createdAt,
        'updated_at': profile.updatedAt,
        'is_complete': profile.isComplete ? 1 : 0,
        'sync_state': profile.isComplete
            ? SyncState.pending
            : SyncState.localOnly,
      };

      if (existing.isEmpty) {
        await txn.insert('profiles', values);
      } else {
        await txn.update(
          'profiles',
          values,
          where: 'id = ?',
          whereArgs: <Object?>[profile.id],
        );
      }

      if (profile.isComplete && AppScope.isSignedIn) {
        await SyncQueue.enqueue(
          txn,
          entity: SyncEntity.profile,
          entityUuid: profile.id,
          op: SyncOp.upsert,
          scope: scope,
        );
      }
    });
  }

  /// The profile registered on another device, if any. Throws on network
  /// failure — callers treat that as "use the local copy".
  Future<UserProfile?> fetchRemoteProfile(String userId) async {
    final row = await _sync.fetchProfile(userId);
    if (row == null) return null;
    return UserProfile.fromRemoteMap(row);
  }

  /// Best-effort direct upload, used right after registration so the profile
  /// exists even if the next sync pass is far away.
  Future<void> pushProfile(UserProfile profile) async {
    if (!profile.isComplete) return;
    await _sync.upsertProfile(profile.toRemote());
    final db = await AppDatabaseHandle.database();
    await db.update(
      'profiles',
      <String, Object?>{'sync_state': SyncState.synced},
      where: 'id = ?',
      whereArgs: <Object?>[profile.id],
    );
  }

  /// Erases every cloud row this user owns.
  ///
  /// Runs as the signed-in user, so RLS is what makes this safe: each statement
  /// can only ever match rows whose `user_id` is `auth.uid()`.
  Future<void> deleteRemoteAccountData(String userId) async {
    if (!AppScope.isSignedIn) return;
    if (!SupabaseConfig.isInitialized) return;
    final db = client ?? SupabaseConfig.client;

    // Children before parents so foreign keys never block the delete.
    await db.from('transactions').delete().eq('user_id', userId);
    await db.from('customers').delete().eq('user_id', userId);
    await db.from('businesses').delete().eq('owner_id', userId);
    // business_members rows are removed by the auth-user cascade or by the
    // owner deleting the business; try the user's own memberships too.
    try {
      await db.from('business_members').delete().eq('user_id', userId);
    } catch (_) {
      // Not fatal: the row is unreachable once the account is gone.
    }
    await db.from('profiles').delete().eq('id', userId);
  }

  /// Deletes this account's local cache: parties, entries, profile, queue and
  /// sync bookkeeping for the scope. Other accounts on this device are untouched.
  Future<void> deleteLocalAccountData(String userId) async {
    final db = await AppDatabaseHandle.database();
    await db.transaction((txn) async {
      await txn.delete(
        'transactions',
        where: 'owner_scope = ?',
        whereArgs: <Object?>[userId],
      );
      await txn.delete(
        'customers',
        where: 'owner_scope = ?',
        whereArgs: <Object?>[userId],
      );
      await txn.delete(
        'businesses',
        where: 'owner_scope = ?',
        whereArgs: <Object?>[userId],
      );
      await txn.delete(
        'profiles',
        where: 'id = ?',
        whereArgs: <Object?>[userId],
      );
      await txn.delete(
        'outbox',
        where: 'owner_scope = ?',
        whereArgs: <Object?>[userId],
      );
      await txn.delete(
        'sync_state',
        where: 'scope = ?',
        whereArgs: <Object?>[userId],
      );
      await txn.delete(
        'sync_conflicts',
        where: 'owner_scope = ?',
        whereArgs: <Object?>[userId],
      );
    });
  }
}
