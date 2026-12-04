import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:credit_flow/models/customer.dart';
import 'package:credit_flow/providers/ledger_provider.dart';
import 'package:credit_flow/repositories/ledger_repository.dart';
import 'package:credit_flow/screens/customer_list_screen.dart';
import 'package:credit_flow/screens/dashboard_screen.dart';
import 'package:credit_flow/sync/sync_controller.dart';
import 'package:credit_flow/utils/app_colors.dart';
import 'package:credit_flow/utils/app_theme.dart';

class _StubRepository extends LedgerRepository {
  _StubRepository(this.customers);

  final List<Customer> customers;

  @override
  Future<List<Customer>> getCustomersWithBalances() async => customers;
}

Widget _app(Widget home, {required bool dark}) {
  final theme = dark ? AppTheme.dark() : AppTheme.light();
  final ledger = LedgerProvider(
    repository: _StubRepository(const <Customer>[]),
  )..load();
  addTearDown(ledger.dispose);

  return MultiProvider(
    providers: [
      ChangeNotifierProvider<LedgerProvider>.value(value: ledger),
      ChangeNotifierProvider<SyncController>(create: (_) => SyncController()),
    ],
    child: MaterialApp(
      theme: theme,
      darkTheme: theme,
      themeMode: dark ? ThemeMode.dark : ThemeMode.light,
      home: home,
    ),
  );
}

void main() {
  testWidgets('dashboard paints the dark palette', (tester) async {
    await tester.pumpWidget(_app(const DashboardScreen(), dark: true));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    final title = tester.widget<Text>(find.text('No parties yet'));
    expect(title.style?.color, KhataColors.dark.textPrimary);
  });

  testWidgets('dashboard paints the light palette', (tester) async {
    await tester.pumpWidget(_app(const DashboardScreen(), dark: false));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    final title = tester.widget<Text>(find.text('No parties yet'));
    expect(title.style?.color, KhataColors.light.textPrimary);
  });

  testWidgets('parties list renders in both themes', (tester) async {
    for (final dark in <bool>[true, false]) {
      await tester.pumpWidget(_app(const CustomerListScreen(), dark: dark));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Parties'), findsWidgets);
      expect(find.text('Search by name or phone'), findsOneWidget);
      expect(find.text('No parties yet'), findsOneWidget);

      final headline = tester.widget<Text>(find.text('No parties yet'));
      expect(
        headline.style?.color,
        dark ? KhataColors.dark.textPrimary : KhataColors.light.textPrimary,
      );
    }
  });
}
