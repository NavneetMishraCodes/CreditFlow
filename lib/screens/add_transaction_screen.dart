import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:credit_flow/models/transaction.dart';
import 'package:credit_flow/providers/ledger_provider.dart';
import 'package:credit_flow/utils/app_colors.dart';
import 'package:credit_flow/utils/currency_formatter.dart';
import 'package:credit_flow/utils/date_formatter.dart';
import 'package:credit_flow/widgets/glass_bar.dart';
import 'package:credit_flow/widgets/glass_card.dart';
import 'package:credit_flow/widgets/gradient_button.dart';
import 'package:credit_flow/widgets/pressable.dart';
import 'package:credit_flow/widgets/screen_header.dart';

/// Form to record a credit (they owe you) or a payment (you received money).
///
/// Passing [transaction] switches the same form into edit mode; saving updates
/// that entry in place so every dependent balance recomputes from one source.
class AddTransactionScreen extends StatefulWidget {
  const AddTransactionScreen({
    super.key,
    required this.customerId,
    this.transaction,
  });

  final int customerId;
  final Transaction? transaction;

  bool get isEditing => transaction != null;

  @override
  State<AddTransactionScreen> createState() => _AddTransactionScreenState();
}

class _AddTransactionScreenState extends State<AddTransactionScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _amountController;
  late final TextEditingController _noteController;

  late final TextEditingController _dateController;
  late TransactionType _type;
  late String _date;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final existing = widget.transaction;
    _type = existing?.type ?? TransactionType.credit;
    _date = existing?.date ?? DateFormatter.todayIso();
    _amountController = TextEditingController(
      text: existing == null
          ? ''
          : CurrencyFormatter.formatPlain(existing.amount).replaceAll(',', ''),
    );
    _noteController = TextEditingController(text: existing?.note ?? '');
    _dateController = TextEditingController(text: DateFormatter.display(_date));
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    _dateController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.tryParse(_date) ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      helpText: 'Entry date',
    );
    if (picked == null || !mounted) return;
    setState(() {
      _date = DateFormatter.iso(picked);
      _dateController.text = DateFormatter.display(_date);
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final amountPaise = CurrencyFormatter.parse(_amountController.text);
    if (amountPaise == null || amountPaise <= 0) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Enter a valid amount')));
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() => _isSaving = true);
    final note = _noteController.text.trim();

    try {
      final ledger = context.read<LedgerProvider>();
      final existing = widget.transaction;
      if (existing != null) {
        // Built explicitly so clearing the note actually clears it.
        await ledger.updateTransaction(
          Transaction(
            id: existing.id,
            uuid: existing.uuid,
            customerId: existing.customerId,
            customerUuid: existing.customerUuid,
            type: _type,
            amount: amountPaise,
            note: note.isEmpty ? null : note,
            date: _date,
            createdAt: existing.createdAt,
            updatedAt: existing.updatedAt,
            syncState: existing.syncState,
          ),
        );
      } else {
        await ledger.addTransaction(
          customerId: widget.customerId,
          type: _type,
          amount: amountPaise,
          note: note.isEmpty ? null : note,
          date: _date,
        );
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not save entry. $error')));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final k = KhataColors.of(context);
    final isCredit = _type == TransactionType.credit;
    final isEditing = widget.isEditing;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: GlassAppBar(
        title: Text(
          isEditing
              ? 'Edit entry'
              : isCredit
              ? 'Add credit'
              : 'Record payment',
        ),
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
                eyebrow: isCredit ? 'Money they owe you' : 'Money they paid you',
                title: isEditing ? 'Edit ledger entry' : 'New ledger entry',
                subtitle: isCredit
                    ? 'Gave goods or cash on udhaar? Record it as a credit.'
                    : 'Received a payment? Record it to settle the balance.',
              ),
              const SizedBox(height: 22),
              GlassCard(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      children: <Widget>[
                        _TypeSelector(
                          value: _type,
                          onChanged: (value) => setState(() => _type = value),
                        ),
                        const SizedBox(height: 18),
                        TextFormField(
                          controller: _amountController,
                          autofocus: !isEditing,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          inputFormatters: <TextInputFormatter>[
                            FilteringTextInputFormatter.allow(
                              RegExp(r'[0-9.]'),
                            ),
                          ],
                          textInputAction: TextInputAction.next,
                          style: TextStyle(
                            color: k.textPrimary,
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.8,
                          ),
                          decoration: InputDecoration(
                            labelText: 'Amount',
                            hintText: '0.00',
                            prefixText: '₹ ',
                            prefixStyle: TextStyle(
                              color: k.textSecondary,
                              fontSize: 19,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Amount is required';
                            }
                            final paise = CurrencyFormatter.parse(value);
                            if (paise == null || paise <= 0) {
                              return 'Enter a valid amount';
                            }
                            // A ledger entry above ₹1 crore is almost certainly
                            // a typo, and is rejected rather than stored.
                            if (paise > 100000000000) {
                              return 'Amount is too large';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _dateController,
                          readOnly: true,
                          onTap: _pickDate,
                          style: TextStyle(color: k.textPrimary, fontSize: 15),
                          decoration: const InputDecoration(
                            labelText: 'Date',
                            prefixIcon: Icon(
                              Icons.calendar_today_rounded,
                              size: 19,
                            ),
                            suffixIcon: Icon(
                              Icons.expand_more_rounded,
                              size: 20,
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _noteController,
                          textCapitalization: TextCapitalization.sentences,
                          maxLines: 2,
                          maxLength: 200,
                          textInputAction: TextInputAction.done,
                          onFieldSubmitted: (_) => _save(),
                          style: TextStyle(color: k.textPrimary, fontSize: 15),
                          decoration: const InputDecoration(
                            labelText: 'Note (optional)',
                            hintText: 'e.g. Rice wholesale, January',
                            prefixIcon: Icon(Icons.notes_rounded, size: 19),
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
                label: isEditing
                    ? 'Save changes'
                    : isCredit
                    ? 'Save credit'
                    : 'Save payment',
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

/// Two-segment control with a sliding tinted thumb.
class _TypeSelector extends StatelessWidget {
  const _TypeSelector({required this.value, required this.onChanged});

  final TransactionType value;
  final ValueChanged<TransactionType> onChanged;

  @override
  Widget build(BuildContext context) {
    final k = KhataColors.of(context);
    final isCredit = value == TransactionType.credit;
    final color = isCredit ? k.credit : k.debit;
    final tint = isCredit ? k.creditSoft : k.debitSoft;

    return Container(
      height: 52,
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: k.field,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: k.hairline),
      ),
      child: Stack(
        children: <Widget>[
          AnimatedAlign(
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            alignment: isCredit ? Alignment.centerLeft : Alignment.centerRight,
            child: FractionallySizedBox(
              widthFactor: 0.5,
              heightFactor: 1,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 240),
                decoration: BoxDecoration(
                  color: tint,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: color.withValues(alpha: 0.32)),
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: color.withValues(alpha: 0.12),
                      blurRadius: 10,
                      spreadRadius: -2,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Row(
            children: <Widget>[
              Expanded(
                child: _Segment(
                  label: 'Credit',
                  icon: Icons.south_west_rounded,
                  color: k.credit,
                  selected: isCredit,
                  onTap: () => onChanged(TransactionType.credit),
                ),
              ),
              Expanded(
                child: _Segment(
                  label: 'Payment',
                  icon: Icons.north_east_rounded,
                  color: k.debit,
                  selected: !isCredit,
                  onTap: () => onChanged(TransactionType.debit),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Segment extends StatelessWidget {
  const _Segment({
    required this.label,
    required this.icon,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final k = KhataColors.of(context);
    // The unselected label sits on the selector's own track, not on the page
    // background; the hint tone measured 3.6:1 there in dark mode.
    final effective = selected ? color : k.textSecondary;

    return Pressable(
      onTap: onTap,
      scale: 0.96,
      child: Center(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 15, color: effective),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: effective,
                fontSize: 13,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
