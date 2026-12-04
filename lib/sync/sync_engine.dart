import 'dart:async';
import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:credit_flow/database/app_database.dart';
import 'package:credit_flow/database/app_scope.dart';
import 'package:credit_flow/database/sync_store.dart';
import 'package:credit_flow/models/user_profile.dart';
import 'package:credit_flow/sync/sync_api.dart';
import 'package:credit_flow/sync/sync_entities.dart';

/// What one synchronisation pass did.
class SyncReport {
  const SyncReport({
    this.pushed = 0,
    this.pulled = 0,
    this.conflicts = 0,
    this.error,
    this.skipped = false,
  });

  final int pushed;
  final int pulled;
  final int conflicts;
  final String? error;
  final bool skipped;

  bool get ok => error == null;
}

enum _MergeResult {
  /// Nothing changed locally (local is already newer, or the row is device-only).
  none,

  /// Remote is newer and was written into SQLite.
  applied,

  /// Remote was newer than an unuploaded local edit, so the local edit lost.
  conflict,

  /// The parent row is not here yet; retry on the next pass.
  missingParent,
}

/// Pushes queued local writes, then pulls rows changed on other devices.
///
/// Push order is profile → business → customer → transaction so a child never
/// arrives before its parent. Each op is idempotent (UUID primary keys), so a
/// crash mid-pass just re-runs the same work.
class SyncEngine {
  SyncEngine({required this.ownerId, this.backend});

  final String ownerId;

  /// Injected in tests; otherwise a Supabase client is used.
  final SyncBackend? backend;

  SyncBackend get _api => backend ?? SupabaseSyncBackend();
  String? _authUserId;

  static String tableFor(String entity) {
    switch (entity) {
      case SyncEntity.profile:
        return 'profiles';
      case SyncEntity.business:
        return 'businesses';
      case SyncEntity.customer:
        return 'customers';
      case SyncEntity.transaction:
        return 'transactions';
    }
    throw ArgumentError('Unknown sync entity: $entity');
  }

  Future<SyncReport> run() async {
    if (ownerId == AppScope.local) {
      return const SyncReport(skipped: true);
    }

    // Writes are stamped with the live session id. The scope and the session must
    // agree, otherwise a stale account could write rows it does not own.
    _authUserId = backend == null ? _liveSessionUserId() : ownerId;
    if (backend == null && _authUserId == null) {
      return const SyncReport(error: 'Your session has expired.');
    }
    if (backend == null && _authUserId != ownerId) {
      return const SyncReport(error: 'Your session has expired.');
    }

    var pushed = 0;
    var pulled = 0;
    var conflicts = 0;
    String? error;

    try {
      // Pull before pushing. A local edit that was never uploaded must not win
      // over a newer cloud row, and pushing first would overwrite exactly that
      // row with the stale copy. Pulling first lets the newer side win and drops
      // the losing outbox entry, so the push that follows only sends records the
      // server has not seen at all.
      final pulledResult = await _pull();
      pulled = pulledResult.pulled;
      conflicts = pulledResult.conflicts;

      final push = await _push();
      pushed = push.pushed;
      error = push.error;
    } catch (raw) {
      error = describeError(raw);
    }

    await SyncStore.recordRun(
      ownerId,
      status: error == null ? 'ok' : 'error',
      error: error,
    );
    return SyncReport(
      pushed: pushed,
      pulled: pulled,
      conflicts: conflicts,
      error: error,
    );
  }

  String? _liveSessionUserId() {
    try {
      return SupabaseSyncBackendClient.instance.auth.currentSession?.user.id;
    } catch (_) {
      return null;
    }
  }

  String get _owner => _authUserId ?? ownerId;

  // ---- Push ----

  Future<_PushResult> _push() async {
    var pushed = 0;
    String? error;

    final tasks = await SyncQueue.due(ownerId);
    for (final task in tasks) {
      try {
        await _pushOne(task);
        await SyncQueue.complete(task.id);
        pushed++;
      } catch (raw) {
        await SyncQueue.fail(task.id, task.attempt + 1, raw);
        error = describeError(raw);
        // Stop here: a failed parent would make its children fail too, and the
        // backoff schedule already knows when to try again.
        break;
      }
    }
    return _PushResult(pushed, error);
  }

  Future<void> _pushOne(SyncTask task) async {
    switch (task.entity) {
      case SyncEntity.profile:
        return _pushProfile();
      case SyncEntity.business:
        return _pushBusiness(task.entityUuid);
      case SyncEntity.customer:
        return _pushCustomer(task);
      case SyncEntity.transaction:
        return _pushTransaction(task);
      default:
        throw ArgumentError('Unknown sync entity: ${task.entity}');
    }
  }

  Future<void> _pushProfile() async {
    final db = await AppDatabaseHandle.database();
    final rows = await db.query(
      'profiles',
      where: 'id = ?',
      whereArgs: <Object?>[_owner],
      limit: 1,
    );
    if (rows.isEmpty) return;
    final profile = UserProfile.fromLocalMap(rows.first);
    if (!profile.isComplete) return;
    await _api.upsertProfile(profile.toRemote());
    await db.update(
      'profiles',
      <String, Object?>{'sync_state': SyncState.synced},
      where: 'id = ?',
      whereArgs: <Object?>[_owner],
    );
  }

  Future<void> _pushBusiness(String uuid) async {
    final db = await AppDatabaseHandle.database();
    final rows = await db.query(
      'businesses',
      where: 'uuid = ? AND owner_scope = ?',
      whereArgs: <Object?>[uuid, ownerId],
      limit: 1,
    );
    if (rows.isEmpty) {
      await _api.deleteRow('businesses', uuid);
      return;
    }
    final row = rows.first;
    final deletedAt = row['deleted_at'] as String?;
    await _api.upsertBusiness(<String, Object?>{
      'id': uuid,
      'owner_id': _owner,
      'name': row['name'],
      'created_at': row['created_at'],
      'updated_at': row['updated_at'],
      'deleted_at': ?deletedAt,
    });
    await db.update(
      'businesses',
      <String, Object?>{'sync_state': SyncState.synced},
      where: 'uuid = ? AND updated_at = ?',
      whereArgs: <Object?>[uuid, row['updated_at']],
    );
  }

  Future<void> _pushCustomer(SyncTask task) async {
    final db = await AppDatabaseHandle.database();
    final rows = await db.query(
      'customers',
      where: 'uuid = ? AND owner_scope = ?',
      whereArgs: <Object?>[task.entityUuid, ownerId],
      limit: 1,
    );
    if (rows.isEmpty) {
      // Nothing left locally: make sure the server copy is gone too.
      await _api.deleteRow('customers', task.entityUuid);
      return;
    }

    final row = rows.first;
    final deletedAt = row['deleted_at'] as String?;
    if (deletedAt != null) {
      // A soft delete is uploaded as a full row with `deleted_at` set, so other
      // devices can observe the tombstone instead of a silent disappearance.
      await _api.upsertCustomer(<String, Object?>{
        'id': task.entityUuid,
        'user_id': _owner,
        'business_id': row['business_uuid'],
        'name': row['name'],
        'phone': row['phone'],
        'address': row['address'],
        'created_at': row['created_at'],
        'updated_at': row['updated_at'] ?? row['created_at'],
        'deleted_at': deletedAt,
      });
    } else {
      await _api.upsertCustomer(<String, Object?>{
        'id': task.entityUuid,
        'user_id': _owner,
        'business_id': row['business_uuid'],
        'name': row['name'],
        'phone': row['phone'],
        'address': row['address'],
        'created_at': row['created_at'],
        'updated_at': row['updated_at'] ?? row['created_at'],
      });
    }

    // Only clear the pending flag if the row did not change while the request
    // was in flight; otherwise the outbox entry must stay.
    await db.update(
      'customers',
      <String, Object?>{'sync_state': SyncState.synced},
      where: 'uuid = ? AND updated_at = ?',
      whereArgs: <Object?>[task.entityUuid, row['updated_at']],
    );
  }

  Future<void> _pushTransaction(SyncTask task) async {
    final db = await AppDatabaseHandle.database();
    final rows = await db.query(
      'transactions',
      where: 'uuid = ? AND owner_scope = ?',
      whereArgs: <Object?>[task.entityUuid, ownerId],
      limit: 1,
    );
    if (rows.isEmpty) {
      await _api.deleteRow('transactions', task.entityUuid);
      return;
    }

    final row = rows.first;
    final deletedAt = row['deleted_at'] as String?;
    await _api.upsertTransaction(<String, Object?>{
      'id': task.entityUuid,
      'user_id': _owner,
      'customer_id': row['customer_uuid'],
      'type': row['type'],
      'amount': row['amount'],
      'note': row['note'],
      'date': row['date'],
      'created_at': row['created_at'],
      'updated_at': row['updated_at'] ?? row['created_at'],
      'deleted_at': ?deletedAt,
    });

    await db.update(
      'transactions',
      <String, Object?>{'sync_state': SyncState.synced},
      where: 'uuid = ? AND updated_at = ?',
      whereArgs: <Object?>[task.entityUuid, row['updated_at']],
    );
  }

  // ---- Pull ----

  Future<_PullResult> _pull() async {
    final since = await SyncStore.cursor(ownerId);
    var cursor = since;
    var pulled = 0;
    var conflicts = 0;
    var skipped = 0;

    for (final entity in const <String>[
      SyncEntity.business,
      SyncEntity.customer,
      SyncEntity.transaction,
    ]) {
      final rows = await _api.fetchRows(
        tableFor(entity),
        userId: ownerId,
        since: since,
      );
      for (final row in rows) {
        final result = await _merge(entity, row);
        switch (result) {
          case _MergeResult.applied:
            pulled++;
          case _MergeResult.conflict:
            pulled++;
            conflicts++;
          case _MergeResult.missingParent:
            skipped++;
          case _MergeResult.none:
            break;
        }
        final updated = row['updated_at'] as String?;
        if (updated != null && (cursor == null || _isAfter(updated, cursor))) {
          cursor = updated;
        }
      }
    }

    // A skipped child must be seen again once its parent arrives.
    await SyncStore.saveCursor(ownerId, skipped > 0 ? since : cursor);
    return _PullResult(pulled, conflicts);
  }

  Future<_MergeResult> _merge(
    String entity,
    Map<String, Object?> remote,
  ) async {
    final id = remote['id'] as String?;
    if (id == null) return _MergeResult.none;
    switch (entity) {
      case SyncEntity.business:
        return _mergeBusiness(id, remote);
      case SyncEntity.customer:
        return _mergeCustomer(id, remote);
      case SyncEntity.transaction:
        return _mergeTransaction(id, remote);
      default:
        return _MergeResult.none;
    }
  }

  /// Compares two timestamps after parsing them.
  ///
  /// The client writes `...Z` and PostgREST returns `...+00:00`, so a plain string
  /// comparison would order them wrongly. Everything that decides "which copy
  /// wins" goes through here.
  static bool _isAfter(String candidate, String reference) {
    final a = DateTime.tryParse(candidate);
    final b = DateTime.tryParse(reference);
    if (a == null) return false;
    if (b == null) return true;
    return a.isAfter(b);
  }

  /// `created_at` is a calendar date in the UI; Postgres returns a timestamp, so
  /// keep the date part only.
  static String? _dateOnly(Object? value) {
    final text = value?.toString();
    if (text == null || text.isEmpty) return null;
    return text.length >= 10 ? text.substring(0, 10) : text;
  }

  Future<_MergeResult> _mergeBusiness(
    String uuid,
    Map<String, Object?> remote,
  ) async {
    final db = await AppDatabaseHandle.database();
    final remoteUpdated = (remote['updated_at'] as String?) ?? '';
    final existing = await db.query(
      'businesses',
      where: 'uuid = ? AND owner_scope = ?',
      whereArgs: <Object?>[uuid, ownerId],
      limit: 1,
    );

    final values = <String, Object?>{
      'uuid': uuid,
      'owner_scope': ownerId,
      'name': (remote['name'] as String?) ?? '',
      'created_at': remote['created_at'] ?? remoteUpdated,
      'updated_at': remoteUpdated,
      'deleted_at': remote['deleted_at'],
      'sync_state': SyncState.synced,
    };

    if (existing.isEmpty) {
      await db.insert('businesses', values);
      return _MergeResult.applied;
    }
    final localUpdated = (existing.first['updated_at'] as String?) ?? '';
    if (!_isAfter(remoteUpdated, localUpdated)) return _MergeResult.none;
    await db.update(
      'businesses',
      values,
      where: 'uuid = ? AND owner_scope = ?',
      whereArgs: <Object?>[uuid, ownerId],
    );
    return _MergeResult.applied;
  }

  Future<_MergeResult> _mergeCustomer(
    String uuid,
    Map<String, Object?> remote,
  ) async {
    final db = await AppDatabaseHandle.database();
    final remoteUpdated = (remote['updated_at'] as String?) ?? '';
    final existing = await db.query(
      'customers',
      where: 'uuid = ? AND owner_scope = ?',
      whereArgs: <Object?>[uuid, ownerId],
      limit: 1,
    );

    final values = <String, Object?>{
      'name': (remote['name'] as String?) ?? '',
      'phone': remote['phone'],
      'address': remote['address'],
      'business_uuid': remote['business_id'],
      'created_at': _dateOnly(remote['created_at']) ?? _dateOnly(remoteUpdated),
      'updated_at': remoteUpdated,
      'deleted_at': remote['deleted_at'],
      'sync_state': SyncState.synced,
    };

    if (existing.isEmpty) {
      await db.insert('customers', <String, Object?>{
        'uuid': uuid,
        'owner_scope': ownerId,
        ...values,
      });
      return _MergeResult.applied;
    }

    final local = existing.first;
    if (local['sync_state'] == SyncState.localOnly) {
      // Device-only data is never overwritten by a cloud row.
      return _MergeResult.none;
    }

    final localUpdated = (local['updated_at'] as String?) ?? '';
    if (remoteUpdated.isEmpty || !_isAfter(remoteUpdated, localUpdated)) {
      return _MergeResult.none;
    }

    final wasPending = local['sync_state'] == SyncState.pending;
    await db.update(
      'customers',
      values,
      where: 'id = ?',
      whereArgs: <Object?>[local['id']],
    );
    await SyncQueue.removeFor(SyncEntity.customer, uuid);

    if (wasPending) {
      await SyncStore.recordConflict(
        scope: ownerId,
        entity: SyncEntity.customer,
        entityUuid: uuid,
        resolution: 'remote_newer',
        detail: 'Remote updated_at $remoteUpdated beat local $localUpdated',
      );
      return _MergeResult.conflict;
    }
    return _MergeResult.applied;
  }

  Future<_MergeResult> _mergeTransaction(
    String uuid,
    Map<String, Object?> remote,
  ) async {
    final db = await AppDatabaseHandle.database();
    final customerUuid = remote['customer_id'] as String?;
    if (customerUuid == null) return _MergeResult.none;

    final parents = await db.query(
      'customers',
      columns: <String>['id'],
      where: 'uuid = ? AND owner_scope = ?',
      whereArgs: <Object?>[customerUuid, ownerId],
      limit: 1,
    );
    if (parents.isEmpty) return _MergeResult.missingParent;
    final customerId = parents.first['id'] as int;

    final remoteUpdated = (remote['updated_at'] as String?) ?? '';
    final existing = await db.query(
      'transactions',
      where: 'uuid = ? AND owner_scope = ?',
      whereArgs: <Object?>[uuid, ownerId],
      limit: 1,
    );

    final values = <String, Object?>{
      'customer_id': customerId,
      'customer_uuid': customerUuid,
      'type': (remote['type'] as String?) ?? 'credit',
      'amount': (remote['amount'] as num?)?.toInt() ?? 0,
      'note': remote['note'],
      'date': remote['date'],
      'created_at': remote['created_at'] ?? remoteUpdated,
      'updated_at': remoteUpdated,
      'deleted_at': remote['deleted_at'],
      'sync_state': SyncState.synced,
    };

    if (existing.isEmpty) {
      await db.insert('transactions', <String, Object?>{
        'uuid': uuid,
        'owner_scope': ownerId,
        ...values,
      });
      return _MergeResult.applied;
    }

    final local = existing.first;
    if (local['sync_state'] == SyncState.localOnly) return _MergeResult.none;

    final localUpdated = (local['updated_at'] as String?) ?? '';
    if (remoteUpdated.isEmpty || !_isAfter(remoteUpdated, localUpdated)) {
      return _MergeResult.none;
    }

    final wasPending = local['sync_state'] == SyncState.pending;
    await db.update(
      'transactions',
      values,
      where: 'id = ?',
      whereArgs: <Object?>[local['id']],
    );
    await SyncQueue.removeFor(SyncEntity.transaction, uuid);

    if (wasPending) {
      await SyncStore.recordConflict(
        scope: ownerId,
        entity: SyncEntity.transaction,
        entityUuid: uuid,
        resolution: 'remote_newer',
        detail: 'Remote updated_at $remoteUpdated beat local $localUpdated',
      );
      return _MergeResult.conflict;
    }
    return _MergeResult.applied;
  }
}

/// Reads the live client without importing the config getter's throw path.
class SupabaseSyncBackendClient {
  SupabaseSyncBackendClient._();

  static SupabaseClient get instance => Supabase.instance.client;
}

class _PushResult {
  const _PushResult(this.pushed, this.error);
  final int pushed;
  final String? error;
}

class _PullResult {
  const _PullResult(this.pulled, this.conflicts);
  final int pulled;
  final int conflicts;
}

/// True when the failure was a network problem rather than a server rejection.
bool isNetworkFailure(Object error) {
  if (error is SocketException || error is TimeoutException) return true;
  final text = error.toString().toLowerCase();
  return text.contains('socketexception') ||
      text.contains('clientexception') ||
      text.contains('failed host lookup') ||
      text.contains('network is unreachable') ||
      text.contains('connection closed') ||
      text.contains('connection refused');
}

/// A short, user-facing description of a sync failure.
String describeError(Object error) {
  if (error is SocketException) return 'No internet connection.';
  if (error is TimeoutException) return 'The connection timed out.';
  if (error is PostgrestException) {
    return 'Cloud database error: ${error.message}';
  }
  if (error is AuthException) {
    return 'Your session expired. Please sign in again.';
  }
  if (isNetworkFailure(error)) return 'No internet connection.';
  final text = error.toString().replaceFirst('Exception: ', '');
  return text.length <= 200 ? text : text.substring(0, 200);
}
