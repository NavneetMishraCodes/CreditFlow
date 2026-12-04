import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:credit_flow/app.dart';
import 'package:credit_flow/database/app_database.dart';

/// Boots the real widget tree (providers, theme controller, AuthGate) with no
/// Supabase credentials, which is the state of a fresh clone. The app must land
/// on the sign-in screen and must not pretend anyone is signed in.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    AppDatabase.overridePath = inMemoryDatabasePath;
  });

  tearDown(() async {
    await AppDatabase.instance.close();
  });

  testWidgets('starts on the onboarding screen with every sign-in path', (
    tester,
  ) async {
    await tester.pumpWidget(const CreditFlowApp());
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);

    // Brand + both auth paths.
    expect(find.text('CreditFlow'), findsOneWidget);
    // "Sign in" appears twice: the mode tab and the submit button.
    expect(find.text('Sign in'), findsWidgets);
    expect(find.text('Create account'), findsOneWidget);
    expect(find.text('Continue with Google'), findsOneWidget);
    expect(find.text('Forgot password?'), findsOneWidget);

    // No ledger is reachable without a session.
    expect(find.text('No parties yet'), findsNothing);
  });

  testWidgets('switching to create-account reveals the name field', (
    tester,
  ) async {
    await tester.pumpWidget(const CreditFlowApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Full name'), findsOneWidget);
    expect(find.text('At least 8 characters'), findsOneWidget);
    // Recovery belongs to sign-in only.
    expect(find.text('Forgot password?'), findsNothing);
  });

  testWidgets('an empty form is rejected before any request', (tester) async {
    await tester.pumpWidget(const CreditFlowApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Sign in').last);
    await tester.pumpAndSettle();

    expect(find.text('Email is required'), findsOneWidget);
    expect(find.text('Password is required'), findsOneWidget);
  });
}
