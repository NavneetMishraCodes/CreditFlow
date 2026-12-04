import 'package:flutter_animate/flutter_animate.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:credit_flow/models/customer.dart';
import 'package:credit_flow/providers/ledger_provider.dart';
import 'package:credit_flow/utils/app_colors.dart';
import 'package:credit_flow/widgets/glass_bar.dart';
import 'package:credit_flow/widgets/glass_card.dart';
import 'package:credit_flow/widgets/gradient_button.dart';
import 'package:credit_flow/widgets/screen_header.dart';

/// Form to add a new party, or edit an existing one.
class AddCustomerScreen extends StatefulWidget {
  const AddCustomerScreen({super.key, this.customer});

  /// When set, the form edits this party instead of creating a new one.
  final Customer? customer;

  bool get isEditing => customer != null;

  @override
  State<AddCustomerScreen> createState() => _AddCustomerScreenState();
}

class _AddCustomerScreenState extends State<AddCustomerScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  late final TextEditingController _addressController;
  bool _isSaving = false;

  bool get _isEditing => widget.isEditing;

  @override
  void initState() {
    super.initState();
    final existing = widget.customer;
    _nameController = TextEditingController(text: existing?.name ?? '');
    _phoneController = TextEditingController(text: existing?.phone ?? '');
    _addressController = TextEditingController(text: existing?.address ?? '');
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _isSaving = true);
    try {
      final ledger = context.read<LedgerProvider>();
      final existing = widget.customer;
      if (existing != null) {
        // Built explicitly rather than copyWith, so clearing the optional
        // fields actually clears them instead of keeping the old value.
        await ledger.updateCustomer(
          Customer(
            id: existing.id,
            uuid: existing.uuid,
            name: _nameController.text.trim(),
            phone: _optional(_phoneController.text),
            address: _optional(_addressController.text),
            businessUuid: existing.businessUuid,
            createdAt: existing.createdAt,
            updatedAt: existing.updatedAt,
            syncState: existing.syncState,
            balance: existing.balance,
          ),
        );
      } else {
        await ledger.addCustomer(
          name: _nameController.text.trim(),
          phone: _optional(_phoneController.text),
          address: _optional(_addressController.text),
        );
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not save party. $error')));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  String? _optional(String value) {
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  @override
  Widget build(BuildContext context) {
    final k = KhataColors.of(context);

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: GlassAppBar(
        title: Text(_isEditing ? 'Edit party' : 'New party'),
      ),
      body: SafeArea(
        top: false,
        child: Form(
          key: _formKey,
          child: ListView(
            padding: EdgeInsets.fromLTRB(
              20,
              glassAppBarInset(context) + 12,
              20,
              32,
            ),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            children: <Widget>[
              ScreenHeader(
                eyebrow: _isEditing ? 'Edit party' : 'New party',
                title: _isEditing ? 'Update details' : 'Add a customer',
                subtitle: _isEditing
                    ? 'Balances and entries stay exactly as they are — only '
                          'these details change.'
                    : 'Keep it simple — a name is all you need. Phone and '
                          'address help you find them later.',
              ),
              const SizedBox(height: 22),
              GlassCard(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      children: <Widget>[
                        TextFormField(
                          controller: _nameController,
                          autofocus: !_isEditing,
                          textCapitalization: TextCapitalization.words,
                          textInputAction: TextInputAction.next,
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
                          controller: _phoneController,
                          keyboardType: TextInputType.phone,
                          textInputAction: TextInputAction.next,
                          style: TextStyle(color: k.textPrimary, fontSize: 15),
                          decoration: const InputDecoration(
                            labelText: 'Phone (optional)',
                            hintText: 'e.g. +91 98765 43210',
                            prefixIcon: Icon(Icons.phone_outlined, size: 20),
                          ),
                          validator: (value) {
                            final text = value?.trim() ?? '';
                            if (text.isEmpty) return null;
                            // Digits, spaces, +, -, ( ) and dots only.
                            if (!RegExp(r'^[0-9+\-()\s.]{6,20}$').hasMatch(text)) {
                              return 'Enter a valid phone number';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _addressController,
                          textCapitalization: TextCapitalization.sentences,
                          maxLines: 2,
                          textInputAction: TextInputAction.done,
                          onFieldSubmitted: (_) => _save(),
                          style: TextStyle(color: k.textPrimary, fontSize: 15),
                          decoration: const InputDecoration(
                            labelText: 'Address (optional)',
                            hintText: 'e.g. Shop No. 4, Market Road',
                            prefixIcon: Icon(
                              Icons.location_on_outlined,
                              size: 20,
                            ),
                            alignLabelWithHint: true,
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
              const SizedBox(height: 24),
              GradientButton(
                label: _isEditing ? 'Save changes' : 'Create party',
                icon: Icons.check_rounded,
                isLoading: _isSaving,
                onPressed: _isSaving ? null : _save,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
