import 'package:flutter_test/flutter_test.dart';

import 'package:credit_flow/auth/auth_controller.dart';
import 'package:credit_flow/models/user_profile.dart';

/// These exercise every authentication path that does not require a live
/// Supabase session or a human at the Google consent screen. The network paths
/// are documented as manual verification in the README.
void main() {
  late AuthController auth;

  setUp(() {
    auth = AuthController();
  });

  tearDown(() => auth.dispose());

  test('an unconfigured build refuses to pretend sign-in works', () async {
    expect(auth.isCloudConfigured, isFalse);

    expect(await auth.signInWithGoogle(), isFalse);
    expect(auth.error, contains('not configured'));
    expect(auth.isBusy, isFalse);

    expect(
      await auth.signInWithEmail(email: 'a@b.com', password: 'secret123'),
      isFalse,
    );
    expect(auth.error, isNotNull);
  });

  test('email and password are validated before any request', () async {
    expect(
      await auth.signInWithEmail(email: 'not-an-email', password: 'x'),
      isFalse,
    );
    expect(auth.error, 'Enter a valid email address.');

    expect(
      await auth.signInWithEmail(email: 'a@b.com', password: ''),
      isFalse,
    );
    expect(auth.error, 'Enter your password.');

    expect(
      await auth.signUpWithEmail(email: 'a@b.com', password: 'short'),
      isFalse,
    );
    expect(auth.error, contains('at least 8'));
  });

  test('registration cannot complete without a session', () async {
    expect(
      await auth.completeRegistration(fullName: 'Asha', phone: null),
      isFalse,
    );
    expect(auth.error, contains('session expired'));
    expect(auth.status, AuthStatus.starting);
  });

  test('signup rejects a short password before touching the network', () async {
    expect(
      await auth.signUpWithEmail(email: 'new@example.com', password: 'short'),
      isFalse,
    );
    expect(auth.error, contains('at least 8'));
  });

  test('deleting an account without a session is a no-op', () async {
    expect(await auth.deleteAccount(), DeleteAccountResult.notSignedIn);
  });

  test('signing out clears the local session state', () async {
    await auth.signOut();
    expect(auth.status, AuthStatus.signedOut);
    expect(auth.profile, isNull);
    expect(auth.scope, 'local');
  });

  test('the gate starts in the restoring state, not signed-out', () {
    expect(auth.status, AuthStatus.starting);
    expect(auth.awaitingPasswordReset, isFalse);
    expect(auth.usesPasswordProvider, isFalse);
  });

  test('profile display helpers handle partial data', () {
    const profile = UserProfile(
      id: 'user-uuid',
      fullName: '  ',
      email: 'rajesh@example.com',
      createdAt: '2026-01-01',
      updatedAt: '2026-01-01',
    );
    expect(profile.initial, '?');
    expect(profile.displayName, 'rajesh');

    final named = profile.copyWith(fullName: 'Rajesh Kumar');
    expect(named.initial, 'R');
    expect(named.displayName, 'Rajesh Kumar');
  });
}
