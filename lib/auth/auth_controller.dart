import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:credit_flow/auth/auth_repository.dart';
import 'package:credit_flow/config/supabase_config.dart';
import 'package:credit_flow/database/app_scope.dart';
import 'package:credit_flow/database/sync_store.dart';
import 'package:credit_flow/models/user_profile.dart';

/// Where the app is in the account journey.
enum AuthStatus {
  /// Restoring a saved session and profile.
  starting,

  /// Nobody is signed in: show the welcome screen.
  signedOut,

  /// Signed in, but this account has no completed profile yet.
  needsRegistration,

  /// Signed in with a profile: the ledger is available.
  ready,
}

/// Owns the Supabase session and the CreditFlow profile.
///
/// Sessions are restored by `supabase_flutter` from secure device storage at
/// startup, so a returning user goes straight to the dashboard. The profile is
/// read from SQLite first (instant, offline) and from Postgres only when the
/// local copy is missing.
class AuthController extends ChangeNotifier with WidgetsBindingObserver {
  AuthController({AuthRepository? repository})
    : _repository = repository ?? AuthRepository();

  final AuthRepository _repository;

  AuthStatus _status = AuthStatus.starting;
  UserProfile? _profile;
  String? _error;
  String? _notice;
  bool _busy = false;
  bool _observing = false;
  StreamSubscription<AuthState>? _authSub;
  bool _bootstrapped = false;
  bool _awaitingPasswordReset = false;

  AuthStatus get status => _status;
  UserProfile? get profile => _profile;
  String? get error => _error;

  /// Informational, non-error feedback (e.g. "check your email").
  String? get notice => _notice;
  bool get isBusy => _busy;
  bool get isCloudConfigured => SupabaseConfig.isConfigured;

  /// True after the user followed a password-recovery link and before a new
  /// password has been set.
  bool get awaitingPasswordReset => _awaitingPasswordReset;

  /// The account whose data is on screen.
  String get scope => AppScope.current;

  User? get user {
    if (!SupabaseConfig.isInitialized) return null;
    return SupabaseConfig.client.auth.currentUser;
  }

  String? get email {
    final mail = user?.email ?? _profile?.email;
    if (mail == null || mail.isEmpty) return null;
    return mail;
  }

  /// True when the current account signed in with an email and password rather
  /// than Google.
  bool get usesPasswordProvider {
    final identities = user?.identities;
    if (identities == null || identities.isEmpty) return false;
    return identities.any((identity) => identity.provider == 'email');
  }

  /// Restores the session, then resolves the profile.
  Future<void> bootstrap() async {
    if (_bootstrapped) return;
    _bootstrapped = true;

    if (!SupabaseConfig.isConfigured || !SupabaseConfig.isInitialized) {
      _status = AuthStatus.signedOut;
      notifyListeners();
      return;
    }

    final client = SupabaseConfig.client;
    _authSub = client.auth.onAuthStateChange.listen((state) {
      if (state.event == AuthChangeEvent.passwordRecovery) {
        // The recovery deep link landed: ask for a new password before letting
        // the user into the ledger.
        _awaitingPasswordReset = true;
        _status = AuthStatus.signedOut;
        _error = null;
        notifyListeners();
        return;
      }
      // Every other event that is not a sign-out is a (re)authentication: the
      // deep link callback, a token refresh, or the restored initial session.
      if (state.session == null) {
        _clearSession();
      } else {
        unawaited(_resolveSession());
      }
    });

    if (!_observing) {
      WidgetsBinding.instance.addObserver(this);
      _observing = true;
    }

    await _resolveSession();
  }

  Future<void> _resolveSession() async {
    if (!SupabaseConfig.isInitialized) {
      _status = AuthStatus.signedOut;
      notifyListeners();
      return;
    }

    final session = SupabaseConfig.client.auth.currentSession;
    if (session == null) {
      _clearSession();
      return;
    }

    if (_awaitingPasswordReset) return;

    AppScope.set(session.user.id);
    _error = null;

    // Keep the current profile if it already belongs to this account; otherwise
    // start from the local cache.
    if (_profile?.id != session.user.id) {
      _profile = null;
      _status = AuthStatus.starting;
      notifyListeners();
    }

    try {
      var profile = await _repository.loadLocalProfile(session.user.id);

      if (profile == null || !profile.isComplete) {
        // Another device may already have completed registration for this
        // account.
        try {
          final remote = await _repository.fetchRemoteProfile(session.user.id);
          if (remote != null) {
            await _repository.saveLocalProfile(remote);
            profile = remote;
          }
        } catch (_) {
          // Offline: fall back to whatever is cached locally.
        }
      }

      _profile = profile;
      _status = profile != null && profile.isComplete
          ? AuthStatus.ready
          : AuthStatus.needsRegistration;
    } on AuthException catch (error) {
      _handleAuthFailure(error);
      return;
    } catch (_) {
      // A local read failure must not sign the user out.
      _status = AuthStatus.signedOut;
    }
    notifyListeners();
  }

  void _clearSession() {
    AppScope.reset();
    _profile = null;
    _status = AuthStatus.signedOut;
    _error = null;
    _busy = false;
    notifyListeners();
  }

  /// An expired or revoked session is cleared locally instead of leaving the UI
  /// in a half-authenticated state.
  void _handleAuthFailure(AuthException error) {
    final message = error.message.toLowerCase();
    final expired =
        message.contains('jwt expired') ||
        message.contains('session') ||
        message.contains('refresh token') ||
        message.contains('not authenticated');
    if (expired) {
      unawaited(SupabaseConfig.client.auth.signOut().catchError((_) {}));
      _clearSession();
      _error = 'Your session expired. Please sign in again.';
      notifyListeners();
      return;
    }
    _error = _friendly(error.message);
    notifyListeners();
  }

  // ------------------------------------------------------------- Google ----

  /// Opens Google in the system browser and waits for the deep link callback.
  ///
  /// Returns as soon as the browser opens — the session arrives through
  /// `onAuthStateChange`, which is why this must never be treated as "signed in"
  /// on return.
  Future<bool> signInWithGoogle() async {
    if (!_configured) {
      _error =
          'Google sign-in is not configured in this build. Add SUPABASE_URL and '
          'SUPABASE_PUBLISHABLE_KEY at build time.';
      notifyListeners();
      return false;
    }

    _begin();
    try {
      final launched = await SupabaseConfig.client.auth.signInWithOAuth(
        OAuthProvider.google,
        redirectTo: SupabaseConfig.redirectUrl,
        scopes: 'email profile',
        // A desktop or Android build has no in-app web view for Google, so the
        // system browser is required; the custom-scheme redirect brings the user
        // back into this process.
        authScreenLaunchMode: LaunchMode.externalApplication,
      );
      if (!launched) {
        _error = 'Could not open the browser to reach Google.';
      }
      return launched;
    } on AuthException catch (error) {
      _error = _friendly(error.message);
      return false;
    } catch (error) {
      final text = error.toString();
      _error = text.contains('CANCELED') || text.contains('cancel')
          ? 'Sign-in was cancelled.'
          : 'Could not start Google sign-in. $text';
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  // -------------------------------------------------------------- email ----

  /// Email + password sign-in. The session arrives synchronously here, so the
  /// gate moves on as soon as this returns true.
  Future<bool> signInWithEmail({
    required String email,
    required String password,
  }) async {
    // Input is validated first so a misconfigured build still explains what is
    // wrong with the form rather than swallowing it behind a config message.
    final address = email.trim();
    if (address.isEmpty || !address.contains('@')) {
      _error = 'Enter a valid email address.';
      notifyListeners();
      return false;
    }
    if (password.isEmpty) {
      _error = 'Enter your password.';
      notifyListeners();
      return false;
    }
    if (!_configured) {
      _error = 'Sign-in is not configured in this build.';
      notifyListeners();
      return false;
    }

    _begin();
    try {
      final response = await SupabaseConfig.client.auth.signInWithPassword(
        email: address,
        password: password,
      );
      if (response.session == null) {
        _error = 'Could not start a session. Try again.';
        return false;
      }
      await _resolveSession();
      return true;
    } on AuthException catch (error) {
      _error = _friendly(error.message);
      return false;
    } catch (error) {
      _error = 'Could not sign in. $error';
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  /// Creates an account. When the project requires email confirmation, Supabase
  /// returns no session and [notice] tells the user to check their inbox.
  Future<bool> signUpWithEmail({
    required String email,
    required String password,
    String? fullName,
  }) async {
    final address = email.trim();
    if (address.isEmpty || !address.contains('@')) {
      _error = 'Enter a valid email address.';
      notifyListeners();
      return false;
    }
    if (password.length < 8) {
      _error = 'Use at least 8 characters for your password.';
      notifyListeners();
      return false;
    }
    if (!_configured) {
      _error = 'Sign-up is not configured in this build.';
      notifyListeners();
      return false;
    }

    _begin();
    try {
      final name = fullName?.trim();
      final response = await SupabaseConfig.client.auth.signUp(
        email: address,
        password: password,
        data: <String, dynamic>{
          if (name != null && name.isNotEmpty) 'full_name': name,
        },
      );

      if (response.session == null) {
        _notice =
            'Account created. Check $address for a confirmation link, then '
            'sign in.';
        return false;
      }
      await _resolveSession();
      return true;
    } on AuthException catch (error) {
      _error = _friendly(error.message);
      return false;
    } catch (error) {
      _error = 'Could not create the account. $error';
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  /// Sends a password-recovery email. The link returns to the app through the
  /// same custom scheme as Google sign-in.
  Future<bool> sendPasswordReset(String email) async {
    if (!_configured) {
      _error = 'Password recovery is not configured in this build.';
      notifyListeners();
      return false;
    }
    final address = email.trim();
    if (address.isEmpty || !address.contains('@')) {
      _error = 'Enter a valid email address.';
      notifyListeners();
      return false;
    }

    _begin();
    try {
      await SupabaseConfig.client.auth.resetPasswordForEmail(
        address,
        redirectTo: SupabaseConfig.redirectUrl,
      );
      _notice = 'If $address has an account, a reset link is on its way.';
      return true;
    } on AuthException catch (error) {
      _error = _friendly(error.message);
      return false;
    } catch (error) {
      _error = 'Could not send the reset email. $error';
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  /// Re-sends the sign-up confirmation email.
  Future<bool> resendConfirmation(String email) async {
    final address = email.trim();
    if (address.isEmpty || !_configured) return false;
    _begin();
    try {
      await SupabaseConfig.client.auth.resend(
        type: OtpType.signup,
        email: address,
        emailRedirectTo: SupabaseConfig.redirectUrl,
      );
      _notice = 'Confirmation email sent to $address.';
      return true;
    } on AuthException catch (error) {
      _error = _friendly(error.message);
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  /// Sets a new password after the recovery link landed.
  Future<bool> completePasswordReset(String password) async {
    if (password.length < 8) {
      _error = 'Use at least 8 characters for your password.';
      notifyListeners();
      return false;
    }
    _begin();
    try {
      await SupabaseConfig.client.auth.updateUser(
        UserAttributes(password: password),
      );
      _awaitingPasswordReset = false;
      _notice = 'Password updated. You are signed in.';
      await _resolveSession();
      return true;
    } on AuthException catch (error) {
      _error = _friendly(error.message);
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  // ---------------------------------------------------------- profile ------

  /// Saves a partially typed registration so it survives the app closing.
  Future<void> saveRegistrationDraft({
    required String fullName,
    String? businessName,
    String? phone,
  }) async {
    final current = _profile;
    final user = this.user;
    if (user == null) return;

    final now = SyncQueue.nowIso();
    final draft = UserProfile(
      id: user.id,
      email: user.email ?? current?.email,
      fullName: fullName,
      businessName: businessName,
      phone: phone,
      createdAt: current?.createdAt ?? now,
      updatedAt: now,
      isComplete: false,
      syncState: 'local_only',
    );
    await _repository.saveLocalProfile(draft);
    _profile = draft;
  }

  /// Completes registration. Safe to retry: the profile is keyed by the user
  /// UUID, so a second submit updates the same row instead of adding another.
  Future<bool> completeRegistration({
    required String fullName,
    String? businessName,
    String? phone,
  }) async {
    final user = this.user;
    if (user == null) {
      _error = 'Your session expired. Please sign in again.';
      notifyListeners();
      return false;
    }

    final trimmed = fullName.trim();
    if (trimmed.isEmpty) {
      _error = 'Please enter your full name.';
      notifyListeners();
      return false;
    }

    _begin();

    final now = SyncQueue.nowIso();
    final profile = UserProfile(
      id: user.id,
      email: user.email ?? _profile?.email,
      fullName: trimmed,
      businessName: businessName,
      phone: phone,
      createdAt: _profile?.createdAt ?? now,
      updatedAt: now,
      isComplete: true,
    );

    try {
      await _repository.saveLocalProfile(profile);
      _profile = profile;
      _status = AuthStatus.ready;

      // Best effort: the outbox retries if this fails.
      try {
        await _repository.pushProfile(profile);
      } catch (_) {
        // Offline is fine — the profile is already saved locally.
      }
      return true;
    } catch (error) {
      _error = 'Could not save your profile. $error';
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  /// Updates the signed-in user's profile (name, business, phone).
  Future<bool> updateProfile({
    required String fullName,
    String? businessName,
    String? phone,
  }) async {
    final current = _profile;
    final user = this.user;
    if (current == null || user == null) {
      _error = 'Your session expired. Please sign in again.';
      notifyListeners();
      return false;
    }
    final trimmed = fullName.trim();
    if (trimmed.isEmpty) {
      _error = 'Please enter your full name.';
      notifyListeners();
      return false;
    }

    _begin();
    final now = SyncQueue.nowIso();
    final updated = UserProfile(
      id: current.id,
      email: current.email ?? user.email,
      fullName: trimmed,
      businessName: businessName,
      phone: phone,
      createdAt: current.createdAt,
      updatedAt: now,
      isComplete: true,
    );

    try {
      await _repository.saveLocalProfile(updated);
      _profile = updated;
      try {
        await _repository.pushProfile(updated);
      } catch (_) {
        // Queued for the next sync pass.
      }
      _notice = 'Profile updated.';
      return true;
    } catch (error) {
      _error = 'Could not update your profile. $error';
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  // ------------------------------------------------------------- delete ----

  /// Deletes this account's data and signs out.
  ///
  /// `delete_my_account()` (see supabase/migrations) removes the auth user and
  /// cascades to every row. If that function has not been deployed, the client
  /// still erases all of the user's rows through RLS and then signs out — the
  /// personal data is gone either way, and the caller is told which happened.
  Future<DeleteAccountResult> deleteAccount() async {
    final user = this.user;
    if (user == null) return DeleteAccountResult.notSignedIn;

    _begin();
    try {
      var removedIdentity = false;
      try {
        await SupabaseConfig.client.rpc('delete_my_account');
        removedIdentity = true;
      } catch (_) {
        // Fall back to erasing the rows the user can reach.
        await _repository.deleteRemoteAccountData(user.id);
      }
      await _repository.deleteLocalAccountData(user.id);
      await signOut();
      return removedIdentity
          ? DeleteAccountResult.fullyDeleted
          : DeleteAccountResult.dataDeleted;
    } catch (error) {
      _error = 'Could not delete the account. $error';
      return DeleteAccountResult.failed;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  /// Signs out of this device only. Cached rows stay on disk under this account's
  /// scope and are never shown to the next account.
  Future<void> signOut() async {
    _busy = true;
    notifyListeners();
    try {
      if (SupabaseConfig.isInitialized) {
        await SupabaseConfig.client.auth.signOut();
      }
    } catch (_) {
      // A failed network sign-out must still clear the local session.
    } finally {
      _clearSession();
      _awaitingPasswordReset = false;
    }
  }

  void clearError() {
    if (_error == null && _notice == null) return;
    _error = null;
    _notice = null;
    notifyListeners();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // A deep link can be delivered while the app is backgrounded; on resume,
    // re-read the session in case the callback already completed.
    if (state == AppLifecycleState.resumed &&
        _profile == null &&
        !_awaitingPasswordReset) {
      unawaited(_resolveSession());
    }
  }

  bool get _configured =>
      SupabaseConfig.isConfigured && SupabaseConfig.isInitialized;

  void _begin() {
    _busy = true;
    _error = null;
    _notice = null;
    notifyListeners();
  }

  String _friendly(String message) {
    final lower = message.toLowerCase();
    if (lower.contains('cancel')) return 'Sign-in was cancelled.';
    if (lower.contains('network') || lower.contains('socket')) {
      return 'No internet connection. Check your network and try again.';
    }
    if (lower.contains('invalid login credentials')) {
      return 'That email and password do not match an account.';
    }
    if (lower.contains('email not confirmed')) {
      return 'Confirm your email address, then sign in.';
    }
    if (lower.contains('user already registered')) {
      return 'An account with this email already exists. Sign in instead.';
    }
    if (lower.contains('password should be at least')) {
      return 'Use at least 8 characters for your password.';
    }
    if (lower.contains('rate limit') || lower.contains('too many')) {
      return 'Too many attempts. Wait a minute and try again.';
    }
    return message;
  }

  @override
  void dispose() {
    _authSub?.cancel();
    if (_observing) WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}

/// What [AuthController.deleteAccount] managed to remove.
enum DeleteAccountResult {
  /// The auth user and all data were deleted.
  fullyDeleted,

  /// All ledger data was erased, but the auth identity could not be removed
  /// client-side (the `delete_my_account` function is not deployed).
  dataDeleted,

  /// Nothing was deleted.
  failed,

  notSignedIn,
}
