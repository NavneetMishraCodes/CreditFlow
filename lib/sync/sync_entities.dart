/// Names shared by the outbox, the sync engine and the Supabase tables.
class SyncEntity {
  SyncEntity._();

  static const String profile = 'profile';
  static const String business = 'business';
  static const String customer = 'customer';
  static const String transaction = 'transaction';

  /// Parents must reach the server before their children, otherwise a
  /// transaction would reference a customer that does not exist yet.
  static const Map<String, int> pushRank = <String, int>{
    profile: 0,
    business: 1,
    customer: 2,
    transaction: 3,
  };

  /// Reverse order for deletes: children first, then their parents.
  static int deleteRank(String entity) => -(pushRank[entity] ?? 0);
}

/// Queued operations.
class SyncOp {
  SyncOp._();

  static const String upsert = 'upsert';
  static const String delete = 'delete';
}

/// Row-level synchronisation state, stored in SQLite next to the row.
class SyncState {
  SyncState._();

  /// Created before an account existed. Never uploaded until the user
  /// explicitly imports device data, so signing in can never hijack it.
  static const String localOnly = 'local_only';

  /// Written locally, waiting for the server to confirm.
  static const String pending = 'pending';

  /// The server has this exact version.
  static const String synced = 'synced';
}

/// Coarse account-level sync status shown in the UI.
enum SyncStatus {
  /// No account, so there is nothing to sync.
  signedOut,

  /// A sync pass is running.
  syncing,

  /// Everything local has reached the server.
  synced,

  /// Local changes are waiting to be pushed.
  pending,

  /// The device reports no connectivity.
  offline,

  /// The last attempt failed and will be retried.
  failed,
}
