import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:credit_flow/auth/auth_controller.dart';
import 'package:credit_flow/providers/ledger_provider.dart';
import 'package:credit_flow/screens/add_customer_screen.dart';
import 'package:credit_flow/screens/profile_screen.dart';
import 'package:credit_flow/sync/sync_controller.dart';
import 'package:credit_flow/theme/theme_controller.dart';
import 'package:credit_flow/utils/app_theme.dart';
import 'package:credit_flow/widgets/auth_gate.dart';
import 'package:credit_flow/widgets/glass_backdrop.dart';

/// CreditFlow app root: themes, localisations, routes and the provider tree.
class CreditFlowApp extends StatelessWidget {
  const CreditFlowApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        // Restores the saved theme before the first frame paints the canvas.
        ChangeNotifierProvider<ThemeController>(
          create: (_) => ThemeController()..load(),
        ),
        // Restores the saved Supabase session, then the profile.
        ChangeNotifierProvider<AuthController>(
          create: (_) => AuthController()..bootstrap(),
        ),
        // Loads whatever the device already has, before the network is involved.
        ChangeNotifierProvider<LedgerProvider>(
          create: (_) => LedgerProvider()..load(),
        ),
        // Needs a handle on the ledger so a pull can refresh the visible data.
        ChangeNotifierProxyProvider<LedgerProvider, SyncController>(
          create: (_) => SyncController(),
          update: (_, ledger, sync) => sync!..attachLedger(ledger),
        ),
      ],
      child: const _ThemedApp(),
    );
  }
}

class _ThemedApp extends StatelessWidget {
  const _ThemedApp();

  @override
  Widget build(BuildContext context) {
    final themeMode = context.watch<ThemeController>().mode;

    return MaterialApp(
      title: 'CreditFlow',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: themeMode,
      locale: const Locale('en', 'IN'),
      // Material, widgets and Cupertino delegates, so the INR date picker
      // renders in English (India).
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      supportedLocales: const <Locale>[Locale('en', 'IN'), Locale('en')],
      // One backdrop for the whole app; screens use transparent scaffolds.
      builder: (context, child) =>
          GlassBackdrop(child: child ?? const SizedBox.shrink()),
      home: const AuthGate(),
      routes: <String, WidgetBuilder>{
        '/add-customer': (_) => const AddCustomerScreen(),
        '/profile': (_) => const ProfileScreen(),
      },
    );
  }
}
