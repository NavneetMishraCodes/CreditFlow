import 'package:flutter_animate/flutter_animate.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:credit_flow/auth/auth_controller.dart';
import 'package:credit_flow/config/supabase_config.dart';
import 'package:credit_flow/utils/app_colors.dart';
import 'package:credit_flow/widgets/brand_lockup.dart';
import 'package:credit_flow/widgets/glass_card.dart';
import 'package:credit_flow/widgets/google_glyph.dart';
import 'package:credit_flow/widgets/gradient_button.dart';
import 'package:credit_flow/widgets/pressable.dart';

enum _AuthMode { signIn, signUp }

/// First screen for anybody without a session.
///
/// This is the only way into the ledger: there is no offline bypass and no
/// simulated sign-in, so what you see here is what actually happened.
class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _nameController = TextEditingController();

  _AuthMode _mode = _AuthMode.signIn;
  bool _obscure = true;

  bool get _isSignUp => _mode == _AuthMode.signUp;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  void _switchMode(_AuthMode mode) {
    if (_mode == mode) return;
    context.read<AuthController>().clearError();
    setState(() {
      _mode = mode;
      _passwordController.clear();
    });
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final auth = context.read<AuthController>();

    if (_isSignUp) {
      await auth.signUpWithEmail(
        email: _emailController.text,
        password: _passwordController.text,
        fullName: _nameController.text,
      );
    } else {
      await auth.signInWithEmail(
        email: _emailController.text,
        password: _passwordController.text,
      );
    }
  }

  Future<void> _forgotPassword() async {
    final email = _emailController.text.trim();
    final auth = context.read<AuthController>();
    if (email.isEmpty || !email.contains('@')) {
      // No address typed yet: ask for one before sending.
      final controller = TextEditingController();
      final result = await showDialog<String>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Reset password'),
          content: TextField(
            controller: controller,
            autofocus: true,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(
              labelText: 'Email address',
              hintText: 'you@example.com',
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(controller.text),
              child: const Text('Send link'),
            ),
          ],
        ),
      );
      controller.dispose();
      final typed = result?.trim() ?? '';
      if (typed.isEmpty || !mounted) return;
      await auth.sendPasswordReset(typed);
      return;
    }
    await auth.sendPasswordReset(email);
  }

  @override
  Widget build(BuildContext context) {
    final k = KhataColors.of(context);
    final auth = context.watch<AuthController>();
    final configured = SupabaseConfig.isConfigured;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),
              child:
                  Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Center(
                            child: BrandMark(size: 78, radius: 24)
                                .animate()
                                .fadeIn(duration: 420.ms)
                                .scale(
                                  begin: const Offset(0.92, 0.92),
                                  end: const Offset(1, 1),
                                  duration: 420.ms,
                                  curve: Curves.easeOutCubic,
                                ),
                          ),
                          const SizedBox(height: 20),
                          Center(
                            child: Text(
                              'CreditFlow',
                              style: TextStyle(
                                color: k.textPrimary,
                                fontSize: 30,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -1.2,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Center(
                            child: Text(
                              'Your khata, safe on every device',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: k.textSecondary,
                                fontSize: 14,
                                height: 1.5,
                              ),
                            ),
                          ),
                          const SizedBox(height: 26),
                          GlassCard(
                            borderRadius: 26,
                            padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
                            child: Form(
                              key: _formKey,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: <Widget>[
                                  _ModeSelector(
                                    mode: _mode,
                                    onChanged: _switchMode,
                                  ),
                                  const SizedBox(height: 16),
                                  if (_isSignUp) ...<Widget>[
                                    TextFormField(
                                      controller: _nameController,
                                      textCapitalization:
                                          TextCapitalization.words,
                                      textInputAction: TextInputAction.next,
                                      style: TextStyle(
                                        color: k.textPrimary,
                                        fontSize: 15,
                                      ),
                                      decoration: const InputDecoration(
                                        labelText: 'Full name',
                                        hintText: 'e.g. Rajesh Kumar',
                                        prefixIcon: Icon(
                                          Icons.person_outline_rounded,
                                          size: 20,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                  ],
                                  TextFormField(
                                    controller: _emailController,
                                    keyboardType: TextInputType.emailAddress,
                                    textInputAction: TextInputAction.next,
                                    autocorrect: false,
                                    style: TextStyle(
                                      color: k.textPrimary,
                                      fontSize: 15,
                                    ),
                                    decoration: const InputDecoration(
                                      labelText: 'Email',
                                      hintText: 'you@example.com',
                                      prefixIcon: Icon(
                                        Icons.alternate_email_rounded,
                                        size: 20,
                                      ),
                                    ),
                                    validator: (value) {
                                      final text = value?.trim() ?? '';
                                      if (text.isEmpty) {
                                        return 'Email is required';
                                      }
                                      if (!text.contains('@') ||
                                          !text.contains('.')) {
                                        return 'Enter a valid email address';
                                      }
                                      return null;
                                    },
                                  ),
                                  const SizedBox(height: 12),
                                  TextFormField(
                                    controller: _passwordController,
                                    obscureText: _obscure,
                                    textInputAction: TextInputAction.done,
                                    onFieldSubmitted: (_) => _submit(),
                                    style: TextStyle(
                                      color: k.textPrimary,
                                      fontSize: 15,
                                    ),
                                    decoration: InputDecoration(
                                      labelText: 'Password',
                                      hintText: _isSignUp
                                          ? 'At least 8 characters'
                                          : 'Your password',
                                      prefixIcon: const Icon(
                                        Icons.lock_outline_rounded,
                                        size: 20,
                                      ),
                                      suffixIcon: IconButton(
                                        tooltip: _obscure
                                            ? 'Show password'
                                            : 'Hide password',
                                        onPressed: () =>
                                            setState(() => _obscure = !_obscure),
                                        icon: Icon(
                                          _obscure
                                              ? Icons.visibility_outlined
                                              : Icons.visibility_off_outlined,
                                          size: 19,
                                        ),
                                      ),
                                    ),
                                    validator: (value) {
                                      final text = value ?? '';
                                      if (text.isEmpty) {
                                        return 'Password is required';
                                      }
                                      if (_isSignUp && text.length < 8) {
                                        return 'Use at least 8 characters';
                                      }
                                      return null;
                                    },
                                  ),
                                  if (!_isSignUp) ...<Widget>[
                                    const SizedBox(height: 4),
                                    Align(
                                      alignment: Alignment.centerRight,
                                      child: TextButton(
                                        onPressed: auth.isBusy
                                            ? null
                                            : _forgotPassword,
                                        child: const Text('Forgot password?'),
                                      ),
                                    ),
                                  ] else
                                    const SizedBox(height: 12),
                                  GradientButton(
                                    label: _isSignUp
                                        ? 'Create account'
                                        : 'Sign in',
                                    icon: Icons.arrow_forward_rounded,
                                    isLoading: auth.isBusy,
                                    onPressed: auth.isBusy ? null : _submit,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Row(
                            children: <Widget>[
                              Expanded(child: Divider(color: k.hairline)),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                ),
                                child: Text(
                                  'OR',
                                  style: TextStyle(
                                    color: k.textHint,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 1,
                                  ),
                                ),
                              ),
                              Expanded(child: Divider(color: k.hairline)),
                            ],
                          ),
                          const SizedBox(height: 16),
                          _GoogleButton(
                            enabled: configured && !auth.isBusy,
                            busy: auth.isBusy,
                            onTap: auth.signInWithGoogle,
                          ),
                          if (auth.notice != null) ...<Widget>[
                            const SizedBox(height: 14),
                            _Banner(
                              icon: Icons.mark_email_read_outlined,
                              color: k.brandDeep,
                              background: k.creditSoft,
                              message: auth.notice!,
                            ),
                          ],
                          if (auth.error != null) ...<Widget>[
                            const SizedBox(height: 14),
                            _Banner(
                              icon: Icons.error_outline_rounded,
                              color: k.debit,
                              background: k.debitSoft,
                              message: auth.error!,
                            ),
                          ],
                          if (!configured) ...<Widget>[
                            const SizedBox(height: 16),
                            const _NotConfiguredCard(),
                          ],
                          const SizedBox(height: 22),
                          Text(
                            'Only you can read your ledger. Signing out of this '
                            'device leaves your cloud backup untouched.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: k.textHint,
                              fontSize: 11,
                              height: 1.5,
                            ),
                          ),
                        ],
                      )
                      .animate()
                      .fadeIn(duration: 380.ms, delay: 60.ms)
                      .slideY(
                        begin: 0.03,
                        end: 0,
                        duration: 380.ms,
                        curve: Curves.easeOutCubic,
                      ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ModeSelector extends StatelessWidget {
  const _ModeSelector({required this.mode, required this.onChanged});

  final _AuthMode mode;
  final ValueChanged<_AuthMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final k = KhataColors.of(context);
    final isSignUp = mode == _AuthMode.signUp;

    return Container(
      height: 46,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: k.field,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: k.hairline),
      ),
      child: Stack(
        children: <Widget>[
          AnimatedAlign(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment: isSignUp
                ? Alignment.centerRight
                : Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: 0.5,
              heightFactor: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: k.creditSoft,
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(
                    color: k.brandDeep.withValues(alpha: 0.25),
                  ),
                ),
              ),
            ),
          ),
          Row(
            children: <Widget>[
              Expanded(
                child: _ModeTab(
                  label: 'Sign in',
                  selected: !isSignUp,
                  onTap: () => onChanged(_AuthMode.signIn),
                ),
              ),
              Expanded(
                child: _ModeTab(
                  label: 'Create account',
                  selected: isSignUp,
                  onTap: () => onChanged(_AuthMode.signUp),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ModeTab extends StatelessWidget {
  const _ModeTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final k = KhataColors.of(context);

    return Pressable(
      onTap: onTap,
      scale: 0.97,
      child: Center(
        child: Text(
          label,
          style: TextStyle(
            color: selected ? k.textPrimary : k.textHint,
            fontSize: 12.5,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class _GoogleButton extends StatelessWidget {
  const _GoogleButton({
    required this.enabled,
    required this.busy,
    required this.onTap,
  });

  final bool enabled;
  final bool busy;
  final Future<bool> Function() onTap;

  @override
  Widget build(BuildContext context) {
    final k = KhataColors.of(context);

    return Pressable(
      onTap: enabled ? () => onTap() : null,
      child: Opacity(
        opacity: enabled ? 1 : 0.55,
        child: Container(
          height: 52,
          decoration: BoxDecoration(
            // Scale the token's alpha instead of replacing it, so the dark
            // theme gets faint glass rather than a 50% white slab.
            color: k.isDark
                ? k.glassTop.withValues(alpha: k.glassTop.a * 0.5)
                : Colors.white.withValues(alpha: 0.8),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: k.glassBorder),
          ),
          child: Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (busy)
                  SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: k.textSecondary,
                    ),
                  )
                else
                  const GoogleGlyph(size: 18),
                const SizedBox(width: 10),
                Text(
                  'Continue with Google',
                  style: TextStyle(
                    color: k.textPrimary,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.1,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({
    required this.icon,
    required this.color,
    required this.background,
    required this.message,
  });

  final IconData icon;
  final Color color;
  final Color background;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.18)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, size: 17, color: color),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              message,
              style: TextStyle(color: color, fontSize: 12.5, height: 1.45),
            ),
          ),
        ],
      ),
    );
  }
}

/// Shown when the build had no Supabase credentials. It states the two
/// `--dart-define` values instead of pretending sign-in works.
class _NotConfiguredCard extends StatelessWidget {
  const _NotConfiguredCard();

  @override
  Widget build(BuildContext context) {
    final k = KhataColors.of(context);

    return GlassCard(
      borderRadius: 20,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(
                Icons.settings_suggest_outlined,
                size: 17,
                color: k.textSecondary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'This build has no cloud project attached',
                  style: TextStyle(
                    color: k.textPrimary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Rebuild with the public Supabase values to enable sign-in:',
            style: TextStyle(
              color: k.textSecondary,
              fontSize: 11.5,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: k.neutralSoft,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              'flutter run \\\n'
              '  --dart-define=SUPABASE_URL=https://<ref>.supabase.co \\\n'
              '  --dart-define=SUPABASE_PUBLISHABLE_KEY=<publishable-key>',
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 10.5,
                height: 1.5,
                color: k.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
