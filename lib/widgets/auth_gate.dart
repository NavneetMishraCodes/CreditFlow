import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:credit_flow/auth/auth_controller.dart';
import 'package:credit_flow/database/app_scope.dart';
import 'package:credit_flow/providers/ledger_provider.dart';
import 'package:credit_flow/screens/home_shell.dart';
import 'package:credit_flow/screens/register_profile_screen.dart';
import 'package:credit_flow/screens/set_password_screen.dart';
import 'package:credit_flow/screens/welcome_screen.dart';
import 'package:credit_flow/sync/sync_controller.dart';
import 'package:credit_flow/utils/app_colors.dart';
import 'package:credit_flow/widgets/brand_lockup.dart';

/// Decides which part of the app is visible for the current session.
///
/// Nothing here is authoritative on its own: the session comes from Supabase and
/// the profile from SQLite, so an unauthenticated user never reaches the ledger
/// and one account never sees another account's rows.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();

    if (auth.awaitingPasswordReset) return const SetPasswordScreen();

    switch (auth.status) {
      case AuthStatus.starting:
        return const _SplashScreen();
      case AuthStatus.signedOut:
        return const WelcomeScreen();
      case AuthStatus.needsRegistration:
        return const RegisterProfileScreen();
      case AuthStatus.ready:
        return _LedgerBound(scope: auth.scope);
    }
  }
}

/// Re-binds the ledger and the sync engine whenever the account changes.
///
/// The scope is switched synchronously so no query can run against the previous
/// account, and the ledger is reset without notifying (this runs during build)
/// then reloaded on the next frame.
class _LedgerBound extends StatefulWidget {
  const _LedgerBound({required this.scope});

  final String scope;

  @override
  State<_LedgerBound> createState() => _LedgerBoundState();
}

class _LedgerBoundState extends State<_LedgerBound> {
  @override
  void initState() {
    super.initState();
    _bind();
  }

  @override
  void didUpdateWidget(_LedgerBound oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scope != widget.scope) _bind();
  }

  void _bind() {
    final ledger = context.read<LedgerProvider>();
    final sync = context.read<SyncController>();

    AppScope.set(widget.scope);
    ledger.prepareForScope(widget.scope);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ledger.load();
      sync.onScopeChanged(widget.scope);
    });
  }

  @override
  Widget build(BuildContext context) {
    return const HomeShell();
  }
}

class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) {
    final k = KhataColors.of(context);

    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const BrandLockup(markSize: 44, fontSize: 24),
            const SizedBox(height: 26),
            const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2.2),
            ),
            const SizedBox(height: 14),
            Text(
              'Restoring your session…',
              style: TextStyle(color: k.textSecondary, fontSize: 12.5),
            ),
          ],
        ),
      ),
    );
  }
}
