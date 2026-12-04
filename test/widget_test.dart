import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:credit_flow/models/customer.dart';
import 'package:credit_flow/providers/ledger_provider.dart';
import 'package:credit_flow/repositories/ledger_repository.dart';
import 'package:credit_flow/screens/dashboard_screen.dart';
import 'package:credit_flow/sync/sync_controller.dart';
import 'package:credit_flow/utils/app_theme.dart';

/// Returns a fixed customer list without touching SQLite.
class _StubRepository extends LedgerRepository {
  _StubRepository(this.customers);

  final List<Customer> customers;

  @override
  Future<List<Customer>> getCustomersWithBalances() async => customers;
}

Widget _app(LedgerProvider ledger) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: ledger),
      // The dashboard chrome shows sync state; it stays signed-out here, which is
      // exactly the state of a build with no account.
      ChangeNotifierProvider<SyncController>(create: (_) => SyncController()),
    ],
    child: MaterialApp(theme: AppTheme.light(), home: const DashboardScreen()),
  );
}

void main() {
  testWidgets('shows the empty state when there are no parties', (
    tester,
  ) async {
    final provider = LedgerProvider(repository: _StubRepository(const []))
      ..load();
    addTearDown(provider.dispose);

    await tester.pumpWidget(_app(provider));
    await tester.pumpAndSettle();

    expect(find.text('No parties yet'), findsOneWidget);
    expect(find.text('Every khata is settled'), findsOneWidget);
  });

  testWidgets('lists parties with their receivable balance', (tester) async {
    final provider = LedgerProvider(
      repository: _StubRepository([
        Customer(
          id: 1,
          name: 'Asha Devi',
          createdAt: '2026-01-01',
          balance: 125050,
        ),
      ]),
    )..load();
    addTearDown(provider.dispose);

    await tester.pumpWidget(_app(provider));
    await tester.pumpAndSettle();

    expect(find.text('Asha Devi'), findsOneWidget);
    expect(find.text('owes you'), findsOneWidget);
    expect(find.text('₹1,250.50'), findsWidgets);
  });
}
