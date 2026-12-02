import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:credit_flow/providers/ledger_provider.dart';
import 'package:credit_flow/screens/add_customer_screen.dart';
import 'package:credit_flow/screens/home_shell.dart';
import 'package:credit_flow/utils/app_theme.dart';
import 'package:credit_flow/widgets/glass_backdrop.dart';

/// CreditFlow app root: theme, localisations, routes and the ledger provider.
class CreditFlowApp extends StatelessWidget {
  const CreditFlowApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      // Loads the saved ledger immediately so the first frame shows real data.
      create: (_) => LedgerProvider()..load(),
      child: MaterialApp(
        title: 'CreditFlow',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        themeMode: ThemeMode.light,
        locale: const Locale('en', 'IN'),
        // Material, widgets and Cupertino delegates, so the INR date picker
        // renders in English (India).
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        supportedLocales: const <Locale>[
          Locale('en', 'IN'),
          Locale('en'),
        ],
        // One backdrop for the whole app; screens use transparent scaffolds.
        builder: (context, child) => GlassBackdrop(
          child: child ?? const SizedBox.shrink(),
        ),
        home: const HomeShell(),
        routes: <String, WidgetBuilder>{
          '/add-customer': (_) => const AddCustomerScreen(),
        },
      ),
    );
  }
}
