/// Which account's rows the local SQLite database should expose.
///
/// Every customer, transaction and business row carries an `owner_scope`
/// column. The value is the authenticated Supabase user UUID, or [local] for
/// records that were created on this device before anybody signed in. Switching
/// accounts therefore swaps the whole local data set without copying or deleting
/// anything: the previous account's cache stays on disk, invisible.
class AppScope {
  AppScope._();

  /// Scope for device-only records created before an account was linked.
  static const String local = 'local';

  static String _current = local;

  /// The scope queries and writes should use right now.
  static String get current => _current;

  /// True once a Supabase session is active.
  static bool get isSignedIn => _current != local;

  static void set(String scope) {
    _current = (scope.isEmpty) ? local : scope;
  }

  static void reset() => _current = local;
}
