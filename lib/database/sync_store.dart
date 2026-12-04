import 'package:sqflite/sqflite.dart';

import 'package:credit_flow/database/app_database.dart';

import 'package:credit_flow/sync/sync_entities.dart';

/// One queued local change waiting to reach Supabase.
class SyncTask {
  const SyncTask({
    required this.id,
    required this.entity,
    required this.entityUuid,
    required this.op,
    required this.attempt,
    required this.nextAttemptAt,
    this.lastError,
  });

  final int id;
  final String entity;
  final String entityUuid;
  final String op;
  final int attempt;
  final String nextAttemptAt;
  final String? lastError;

  bool get isDelete => op == SyncOp.delete;

  factory SyncTask.fromMap(Map<String, Object?> map) {
    return SyncTask(
      id: map['id']! as int,
      entity: map['entity']! as String,
      entityUuid: map['entity_uuid']! as String,
      op: map['op']! as String,
      attempt: (map['attempt'] as int?) ?? 0,
      nextAttemptAt: (map['next_attempt_at'] as String?) ?? '',
      lastError: map['last_error'] as String?,
    );
  }
}

/// Durable, resumable synchronisation bookkeeping.
///
/// The outbox is a table rather than an in-memory queue so a change survives a
/// crash, a process kill or the app being swiped away mid-upload.
class SyncQueue {
  SyncQueue._();

  static String nowIso() => DateTime.now().toUtc().toIso8601String();

  /// Registers (or re-registers) one row for upload.
  ///
  /// Re-registering is deliberately a no-op on duplicates: two rapid edits to
  /// the same row collapse into a single pending task, and the row's current
  /// contents are uploaded once. That is what makes the upload idempotent.
  static Future<void> enqueue(
    DatabaseExecutor db, {
    required String entity,
    required String entityUuid,
    required String op,
    required String scope,
  }) async {
    final now = nowIso();
    final existing = await db.query(
      'outbox',
      columns: <String>['id'],
      where: 'entity = ? AND entity_uuid = ?',
      whereArgs: <Object?>[entity, entityUuid],
      limit: 1,
    );

    if (existing.isEmpty) {
      await db.insert('outbox', <String, Object?>{
        'entity': entity,
        'entity_uuid': entityUuid,
        'owner_scope': scope,
        'op': op,
        'attempt': 0,
        'next_attempt_at': now,
        'created_at': now,
      });
      return;
    }

    await db.update(
      'outbox',
      <String, Object?>{
        'op': op,
        'owner_scope': scope,
        'attempt': 0,
        'next_attempt_at': now,
        'last_error': null,
      },
      where: 'id = ?',
      whereArgs: <Object?>[existing.first['id']],
    );
  }

  /// Every task that is due for a given account, parents first.
  static Future<List<SyncTask>> due(String scope) async {
    final db = await AppDatabaseHandle.database();
    final rows = await db.query(
      'outbox',
      where: 'owner_scope = ? AND next_attempt_at <= ?',
      whereArgs: <Object?>[scope, nowIso()],
      orderBy: 'id ASC',
    );
    final tasks = rows.map(SyncTask.fromMap).toList();
    tasks.sort((a, b) {
      final rankA = SyncEntity.pushRank[a.entity] ?? 9;
      final rankB = SyncEntity.pushRank[b.entity] ?? 9;
      if (rankA != rankB) return rankA.compareTo(rankB);
      // Within one entity, deletes go last so an upsert can land first.
      final delA = a.isDelete ? 1 : 0;
      final delB = b.isDelete ? 1 : 0;
      if (delA != delB) return delA.compareTo(delB);
      return a.id.compareTo(b.id);
    });
    return tasks;
  }

  static Future<int> pendingCount(String scope) async {
    final db = await AppDatabaseHandle.database();
    final rows = await db.rawQuery(
      'SELECT COUNT(*) AS c FROM outbox WHERE owner_scope = ?',
      <Object?>[scope],
    );
    return (rows.first['c'] as num?)?.toInt() ?? 0;
  }

  static Future<void> complete(int taskId) async {
    final db = await AppDatabaseHandle.database();
    await db.delete('outbox', where: 'id = ?', whereArgs: <Object?>[taskId]);
  }

  /// Drops a queued write because the server already holds a newer version.
  static Future<void> removeFor(String entity, String entityUuid) async {
    final db = await AppDatabaseHandle.database();
    await db.delete(
      'outbox',
      where: 'entity = ? AND entity_uuid = ?',
      whereArgs: <Object?>[entity, entityUuid],
    );
  }

  /// Records a failed attempt and schedules the next one with exponential
  /// backoff: 2s, 4s, 8s … capped at five minutes.
  static Future<void> fail(int taskId, int attempt, Object error) async {
    final db = await AppDatabaseHandle.database();
    final capped = attempt > 7 ? 7 : attempt;
    final seconds = 2 * (1 << capped);
    final delay = seconds > 300 ? 300 : seconds;
    await db.update(
      'outbox',
      <String, Object?>{
        'attempt': attempt,
        'next_attempt_at': DateTime.now()
            .toUtc()
            .add(Duration(seconds: delay))
            .toIso8601String(),
        'last_error': _short(error),
      },
      where: 'id = ?',
      whereArgs: <Object?>[taskId],
    );
  }

  /// Seconds until the earliest queued retry, for scheduling a wake-up.
  static Future<int?> secondsUntilNextAttempt(String scope) async {
    final db = await AppDatabaseHandle.database();
    final rows = await db.query(
      'outbox',
      columns: <String>['next_attempt_at'],
      where: 'owner_scope = ?',
      whereArgs: <Object?>[scope],
      orderBy: 'next_attempt_at ASC',
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final at = DateTime.tryParse(
      (rows.first['next_attempt_at'] as String?) ?? '',
    );
    if (at == null) return 0;
    final delta = at.difference(DateTime.now().toUtc()).inSeconds;
    return delta < 1 ? 0 : delta;
  }

  static String _short(Object error) {
    final text = error.toString();
    return text.length <= 240 ? text : text.substring(0, 240);
  }
}

/// Account-level sync bookkeeping: pull cursors, the last error and a small
/// audit trail of resolved conflicts.
class SyncStore {
  SyncStore._();

  static Future<String?> cursor(String scope) async {
    final db = await AppDatabaseHandle.database();
    final rows = await db.query(
      'sync_state',
      columns: <String>['last_pulled_at'],
      where: 'scope = ?',
      whereArgs: <Object?>[scope],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['last_pulled_at'] as String?;
  }

  static Future<void> saveCursor(String scope, String? cursor) async {
    final db = await AppDatabaseHandle.database();
    await _ensureRow(db, scope);
    await db.update(
      'sync_state',
      <String, Object?>{'last_pulled_at': cursor},
      where: 'scope = ?',
      whereArgs: <Object?>[scope],
    );
  }

  static Future<void> recordRun(
    String scope, {
    required String status,
    String? error,
  }) async {
    final db = await AppDatabaseHandle.database();
    await _ensureRow(db, scope);
    await db.update(
      'sync_state',
      <String, Object?>{
        'last_status': status,
        'last_error': error == null
            ? null
            : (error.length <= 240 ? error : error.substring(0, 240)),
        'last_synced_at': SyncQueue.nowIso(),
      },
      where: 'scope = ?',
      whereArgs: <Object?>[scope],
    );
  }

  static Future<Map<String, Object?>?> snapshot(String scope) async {
    final db = await AppDatabaseHandle.database();
    final rows = await db.query(
      'sync_state',
      where: 'scope = ?',
      whereArgs: <Object?>[scope],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first;
  }

  /// Records that a remote row was newer than a local edit, so the trade-off is
  /// visible instead of silent.
  static Future<void> recordConflict({
    required String scope,
    required String entity,
    required String entityUuid,
    required String resolution,
    String? detail,
  }) async {
    final db = await AppDatabaseHandle.database();
    await db.insert('sync_conflicts', <String, Object?>{
      'owner_scope': scope,
      'entity': entity,
      'entity_uuid': entityUuid,
      'resolution': resolution,
      'detail': detail,
      'created_at': SyncQueue.nowIso(),
    });
    // Keep the audit trail small; only the recent decisions are surfaced.
    await db.rawDelete(
      'DELETE FROM sync_conflicts WHERE id NOT IN '
      '(SELECT id FROM sync_conflicts ORDER BY id DESC LIMIT 50)',
    );
  }

  /// Conflicts belong to the account that resolved them, so one account's
  /// audit trail is never visible from another.
  static Future<int> conflictCount(String scope) async {
    final db = await AppDatabaseHandle.database();
    final rows = await db.rawQuery(
      'SELECT COUNT(*) AS c FROM sync_conflicts WHERE owner_scope = ?',
      <Object?>[scope],
    );
    return (rows.first['c'] as num?)?.toInt() ?? 0;
  }

  static Future<List<Map<String, Object?>>> recentConflicts(
    String scope, {
    int limit = 10,
  }) {
    return AppDatabaseHandle.database().then(
      (db) => db.query(
        'sync_conflicts',
        where: 'owner_scope = ?',
        whereArgs: <Object?>[scope],
        orderBy: 'id DESC',
        limit: limit,
      ),
    );
  }

  static Future<void> clearConflicts(String scope) async {
    final db = await AppDatabaseHandle.database();
    await db.delete(
      'sync_conflicts',
      where: 'owner_scope = ?',
      whereArgs: <Object?>[scope],
    );
  }

  static Future<void> _ensureRow(DatabaseExecutor db, String scope) async {
    final existing = await db.query(
      'sync_state',
      columns: <String>['scope'],
      where: 'scope = ?',
      whereArgs: <Object?>[scope],
      limit: 1,
    );
    if (existing.isEmpty) {
      await db.insert('sync_state', <String, Object?>{'scope': scope});
    }
  }
}

/// Small key/value store for one-off flags (device-data import prompt, etc.).
class MetaStore {
  MetaStore._();

  static Future<String?> get(String key) async {
    final db = await AppDatabaseHandle.database();
    final rows = await db.query(
      'app_meta',
      columns: <String>['value'],
      where: 'key = ?',
      whereArgs: <Object?>[key],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first['value'] as String?;
  }

  static Future<void> set(String key, String value) async {
    final db = await AppDatabaseHandle.database();
    final existing = await db.query(
      'app_meta',
      columns: <String>['key'],
      where: 'key = ?',
      whereArgs: <Object?>[key],
      limit: 1,
    );
    if (existing.isEmpty) {
      await db.insert('app_meta', <String, Object?>{
        'key': key,
        'value': value,
      });
    } else {
      await db.update(
        'app_meta',
        <String, Object?>{'value': value},
        where: 'key = ?',
        whereArgs: <Object?>[key],
      );
    }
  }

  static Future<bool> flag(String key) async => (await get(key)) == '1';

  static Future<void> setFlag(String key, bool value) =>
      set(key, value ? '1' : '0');
}
