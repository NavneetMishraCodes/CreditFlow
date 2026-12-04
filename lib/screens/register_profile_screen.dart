import 'dart:async';

import 'package:flutter_animate/flutter_animate.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:credit_flow/auth/auth_controller.dart';
import 'package:credit_flow/utils/app_colors.dart';
import 'package:credit_flow/widgets/brand_lockup.dart';
import 'package:credit_flow/widgets/glass_card.dart';
import 'package:credit_flow/widgets/gradient_button.dart';
import 'package:credit_flow/widgets/screen_header.dart';

/// Collects the profile for a freshly authenticated account.
///
/// A draft is written to SQLite as the user types (debounced), so closing the app
/// midway reopens this form with the same values. Submitting is an upsert keyed by
/// the user UUID, so retrying can never create a duplicate profile.
class RegisterProfileScreen extends StatefulWidget {
  const RegisterProfileScreen({super.key});

  @override
  State<RegisterProfileScreen> createState() => _RegisterProfileScreenState();
}

class _RegisterProfileScreenState extends State<RegisterProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _businessController = TextEditingController();
  final _phoneController = TextEditingController();

  Timer? _draftTimer;
  bool _saving = false;
  bool _signingOut = false;

  @override
  void initState() {
    super.initState();
    final existing = context.read<AuthController>().profile;
    if (existing != null) {
      _nameController.text = existing.fullName;
      _businessController.text = existing.businessName ?? '';
      _phoneController.text = existing.phone ?? '';
    }
  }

  @override
  void dispose() {
    _draftTimer?.cancel();
    // Keep whatever was typed, even when the screen is popped without saving.
    _persistDraft();
    _nameController.dispose();
    _businessController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  void _scheduleDraft() {
    _draftTimer?.cancel();
    _draftTimer = Timer(const Duration(milliseconds: 700), _persistDraft);
  }

  void _persistDraft() {
    final name = _nameController.text.trim();
    if (name.isEmpty) return;
    unawaited(
      context.read<AuthController>().saveRegistrationDraft(
        fullName: name,
        businessName: _optional(_businessController.text),
        phone: _optional(_phoneController.text),
      ),
    );
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    _draftTimer?.cancel();
    setState(() => _saving = true);

    final saved = await context.read<AuthController>().completeRegistration(
      fullName: _nameController.text,
      businessName: _optional(_businessController.text),
      phone: _optional(_phoneController.text),
    );

    if (!mounted) return;
    setState(() => _saving = false);
    if (saved) {
      // AuthGate swaps to the dashboard once the status becomes ready.
      return;
    }
    final message = context.read<AuthController>().error;
    if (message != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _useDifferentAccount() async {
    final confirmed = await _confirmSignOut();
    if (confirmed != true || !mounted) return;
    setState(() => _signingOut = true);
    await context.read<AuthController>().signOut();
    if (mounted) setState(() => _signingOut = false);
  }

  Future<bool?> _confirmSignOut() {
    final k = KhataColors.of(context);

    return showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Use a different account?'),
        content: const Text(
          'You will be signed out of this device. Nothing in the cloud is '
          'deleted.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(
              'Sign out',
              style: TextStyle(color: k.debit, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  String? _optional(String value) {
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  @override
  Widget build(BuildContext context) {
    final k = KhataColors.of(context);
    final auth = context.watch<AuthController>();
    final email = auth.email;

    return Scaffold(
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const Expanded(child: BrandLockup(markSize: 32)),
                  TextButton(
                    onPressed: _saving || _signingOut
                        ? null
                        : _useDifferentAccount,
                    child: const Text('Switch'),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              const ScreenHeader(
                eyebrow: 'Almost there',
                title: 'Set up your khata',
                subtitle:
                    'This is saved with your account so it follows you to '
                    'every device.',
              ),
              if (email != null) ...<Widget>[
                const SizedBox(height: 12),
                Row(
                  children: <Widget>[
                    Icon(
                      Icons.verified_user_outlined,
                      size: 15,
                      color: k.brandDeep,
                    ),
                    const SizedBox(width: 7),
                    Flexible(
                      child: Text(
                        'Signed in as $email',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: k.textSecondary,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 22),
              GlassCard(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      children: <Widget>[
                        TextFormField(
                          controller: _nameController,
                          autofocus: true,
                          textCapitalization: TextCapitalization.words,
                          textInputAction: TextInputAction.next,
                          onChanged: (_) => _scheduleDraft(),
                          style: TextStyle(color: k.textPrimary, fontSize: 15),
                          decoration: const InputDecoration(
                            labelText: 'Full name *',
                            hintText: 'e.g. Rajesh Kumar',
                            prefixIcon: Icon(
                              Icons.person_outline_rounded,
                              size: 20,
                            ),
                          ),
                          validator: (value) =>
                              (value == null || value.trim().isEmpty)
                              ? 'Name is required'
                              : null,
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _businessController,
                          textCapitalization: TextCapitalization.words,
                          textInputAction: TextInputAction.next,
                          onChanged: (_) => _scheduleDraft(),
                          style: TextStyle(color: k.textPrimary, fontSize: 15),
                          decoration: const InputDecoration(
                            labelText: 'Business name (optional)',
                            hintText: 'e.g. Sharma Kirana Store',
                            prefixIcon: Icon(
                              Icons.storefront_outlined,
                              size: 20,
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _phoneController,
                          keyboardType: TextInputType.phone,
                          textInputAction: TextInputAction.done,
                          onChanged: (_) => _scheduleDraft(),
                          onFieldSubmitted: (_) => _submit(),
                          style: TextStyle(color: k.textPrimary, fontSize: 15),
                          decoration: const InputDecoration(
                            labelText: 'Phone (optional)',
                            hintText: 'e.g. +91 98765 43210',
                            prefixIcon: Icon(Icons.phone_outlined, size: 20),
                          ),
                        ),
                      ],
                    ),
                  )
                  .animate()
                  .fadeIn(duration: 380.ms)
                  .slideY(
                    begin: 0.03,
                    end: 0,
                    duration: 380.ms,
                    curve: Curves.easeOutCubic,
                  ),
              if (auth.error != null) ...<Widget>[
                const SizedBox(height: 14),
                Text(
                  auth.error!,
                  style: TextStyle(
                    color: k.debit,
                    fontSize: 12.5,
                    height: 1.4,
                  ),
                ),
              ],
              const SizedBox(height: 22),
              GradientButton(
                label: 'Create my khata',
                icon: Icons.check_rounded,
                isLoading: _saving,
                onPressed: _saving || _signingOut ? null : _submit,
              ),
              const SizedBox(height: 14),
              Text(
                'Your ledger stays private to this account. You can add parties '
                'and entries right away — nothing here waits for a connection.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: k.textHint,
                  fontSize: 11,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
