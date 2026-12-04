import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/widgets.dart';

import 'package:credit_flow/config/supabase_config.dart';
import 'package:credit_flow/database/app_scope.dart';
import 'package:credit_flow/database/sync_store.dart';
import 'package:credit_flow/providers/ledger_provider.dart';
import 'package:credit_flow/sync/sync_api.dart';
import 'package:credit_flow/sync/sync_engine.dart';
import 'package:credit_flow/sync/sync_entities.dart';

/// Drives synchronisation and exposes its state to the UI.
///
/// Triggers: sign-in, app launch, connectivity returning, resume from
/// background, a manual request, and a backoff timer while work is queued.
class SyncController extends ChangeNotifier with WidgetsBindingObserver {
  SyncController({this.backend, Connectivity? connectivity})
    : _connectivity = connectivity ?? Connectivity();

  final SyncBackend? backend;
  final Connectivity _connectivity;

  SyncStatus _status = SyncStatus.signedOut;
  int _pending = 0;
  int _conflicts = 0;
  String? _lastError;
  DateTime? _lastSyncedAt;
  String? _scope;
  bool _running = false;
  Timer? _retryTimer;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;
  LedgerProvider? _ledger;
  bool _observing = false;

  SyncStatus get status => _status;
  int get pendingCount => _pending;
  int get conflictCount => _conflicts;
  String? get lastError => _lastError;
  DateTime? get lastSyncedAt => _lastSyncedAt;
  bool get isSignedIn => _scope != null && _scope != AppScope.local;
  bool get isBusy => _running;

  /// Wired through a proxy provider so a pull can refresh the visible ledger,
  /// and so a local write can schedule an upload.
  void attachLedger(LedgerProvider ledger) {
    _ledger = ledger;
    ledger.onLocalChange = noteLocalChange;
  }

  /// Called whenever the active account changes.
  Future<void> onScopeChanged(String scope) async {
    _scope = scope;
    _retryTimer?.cancel();
    await _connectivitySub?.cancel();
    _connectivitySub = null;
    _lastError = null;
    _conflicts = 0;

    if (scope == AppScope.local || !SupabaseConfig.isConfigured) {
      _status = SyncStatus.signedOut;
      _pending = 0;
      notifyListeners();
      return;
    }

    if (!_observing) {
      WidgetsBinding.instance.addObserver(this);
      _observing = true;
    }

    _connectivitySub = _connectivity.onConnectivityChanged.listen((results) {
      final offline =
          results.isEmpty || results.every((r) => r == ConnectivityResult.none);
      if (offline) {
        _status = SyncStatus.offline;
        notifyListeners();
        return;
      }
      // Connectivity is back: drain the queue immediately.
      unawaited(syncNow());
    });

    await refreshCounts();
    await syncNow();
  }

  Future<void> refreshCounts() async {
    final scope = _scope;
    if (scope == null || scope == AppScope.local) return;
    _pending = await SyncQueue.pendingCount(scope);
    _conflicts = await SyncStore.conflictCount(scope);
    notifyListeners();
  }

  /// Runs one synchronisation pass now.
  Future<void> syncNow() async {
    final scope = _scope;
    if (scope == null || scope == AppScope.local) return;
    if (!SupabaseConfig.isConfigured) return;
    if (_running) return;

    _running = true;
    _status = SyncStatus.syncing;
    _lastError = null;
    notifyListeners();

    try {
      final results = await _connectivity.checkConnectivity();
      if (results.isEmpty ||
          results.every((r) => r == ConnectivityResult.none)) {
        _status = SyncStatus.offline;
        return;
      }

      final report = await SyncEngine(ownerId: scope, backend: backend).run();
      if (report.error != null) {
        _status = SyncStatus.failed;
        _lastError = report.error;
      } else {
        _lastSyncedAt = DateTime.now();
        _pending = await SyncQueue.pendingCount(scope);
        _status = _pending > 0 ? SyncStatus.pending : SyncStatus.synced;
        if (report.pulled > 0 || report.conflicts > 0) {
          await _ledger?.load();
        }
      }
      _conflicts = await SyncStore.conflictCount(scope);
    } catch (error) {
      _status = isNetworkFailure(error)
          ? SyncStatus.offline
          : SyncStatus.failed;
      _lastError = describeError(error);
    } finally {
      _running = false;
      notifyListeners();
      await _scheduleRetry();
    }
  }

  /// Called after the user changes something locally: queue a pass soon, without
  /// waiting for a timer.
  void noteLocalChange() {
    if (!isSignedIn) return;
    _pending += 1;
    if (_status == SyncStatus.synced) _status = SyncStatus.pending;
    notifyListeners();
    _retryTimer?.cancel();
    _retryTimer = Timer(const Duration(seconds: 2), () {
      unawaited(syncNow());
    });
  }

  Future<void> _scheduleRetry() async {
    _retryTimer?.cancel();
    final scope = _scope;
    if (scope == null || scope == AppScope.local) return;
    if (_status != SyncStatus.failed && _pending == 0) return;

    final wait = await SyncQueue.secondsUntilNextAttempt(scope) ?? 30;
    final seconds = wait.clamp(5, 300);
    _retryTimer = Timer(Duration(seconds: seconds), () {
      unawaited(syncNow());
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(syncNow());
    }
  }

  @override
  void dispose() {
    _retryTimer?.cancel();
    _connectivitySub?.cancel();
    if (_observing) WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
