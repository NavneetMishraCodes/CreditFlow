import 'package:flutter_animate/flutter_animate.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:credit_flow/providers/ledger_provider.dart';
import 'package:credit_flow/utils/app_colors.dart';
import 'package:credit_flow/widgets/glass_bar.dart';
import 'package:credit_flow/widgets/glass_card.dart';
import 'package:credit_flow/widgets/gradient_button.dart';
import 'package:credit_flow/widgets/screen_header.dart';

/// Form to add a new customer.
class AddCustomerScreen extends StatefulWidget {
  const AddCustomerScreen({super.key});

  @override
  State<AddCustomerScreen> createState() => _AddCustomerScreenState();
}

class _AddCustomerScreenState extends State<AddCustomerScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();
  bool _isSaving = false;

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
      await context.read<LedgerProvider>().addCustomer(
            name: _nameController.text.trim(),
            phone: _optional(_phoneController.text),
            address: _optional(_addressController.text),
          );
      if (!mounted) return;
      Navigator.of(context).pop();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save party. $error')),
      );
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
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: const GlassAppBar(title: Text('New party')),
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
              const ScreenHeader(
                eyebrow: 'New party',
                title: 'Add a customer',
                subtitle:
                    'Keep it simple — a name is all you need. Phone and '
                    'address help you find them later.',
              ),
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
                      style: const TextStyle(
                        color: KhataColors.textPrimary,
                        fontSize: 15,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Full name *',
                        hintText: 'e.g. Rajesh Kumar',
                        prefixIcon: Icon(Icons.person_outline_rounded, size: 20),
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
                      style: const TextStyle(
                        color: KhataColors.textPrimary,
                        fontSize: 15,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Phone (optional)',
                        hintText: 'e.g. +91 98765 43210',
                        prefixIcon: Icon(Icons.phone_outlined, size: 20),
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _addressController,
                      textCapitalization: TextCapitalization.sentences,
                      maxLines: 2,
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: (_) => _save(),
                      style: const TextStyle(
                        color: KhataColors.textPrimary,
                        fontSize: 15,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Address (optional)',
                        hintText: 'e.g. Shop No. 4, Market Road',
                        prefixIcon: Icon(Icons.location_on_outlined, size: 20),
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
                label: 'Create party',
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
