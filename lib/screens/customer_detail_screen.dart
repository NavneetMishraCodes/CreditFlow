import 'package:flutter_animate/flutter_animate.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:credit_flow/models/customer.dart';
import 'package:credit_flow/models/transaction.dart';
import 'package:credit_flow/providers/ledger_provider.dart';
import 'package:credit_flow/screens/add_transaction_screen.dart';
import 'package:credit_flow/utils/app_colors.dart';
import 'package:credit_flow/utils/currency_formatter.dart';
import 'package:credit_flow/widgets/empty_state.dart';
import 'package:credit_flow/widgets/glass_bar.dart';
import 'package:credit_flow/widgets/glass_card.dart';
import 'package:credit_flow/widgets/transaction_tile.dart';

/// Customer detail: live balance, contact details and the entry history.
class CustomerDetailScreen extends StatefulWidget {
  const CustomerDetailScreen({super.key, required this.customerId});

  final int customerId;

  @override
  State<CustomerDetailScreen> createState() => _CustomerDetailScreenState();
}

class _CustomerDetailScreenState extends State<CustomerDetailScreen> {
  List<Transaction> _transactions = const <Transaction>[];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadTransactions();
  }

  Future<void> _loadTransactions() async {
    try {
      final transactions =
          await context.read<LedgerProvider>().transactionsFor(widget.customerId);
      if (!mounted) return;
      setState(() {
        _transactions = transactions;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoading = false);
    }
  }

  Future<void> _addEntry() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AddTransactionScreen(customerId: widget.customerId),
      ),
    );
    if (mounted) {
      setState(() => _isLoading = true);
      await _loadTransactions();
    }
  }

  Future<void> _confirmDelete(Transaction transaction) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete entry?'),
        content: Text(
          '${transaction.type.label} of '
          '${CurrencyFormatter.format(transaction.amount)} on '
          '${transaction.dateDisplay} will be removed. This cannot be undone.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text(
              'Delete',
              style: TextStyle(
                color: KhataColors.debit,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      await context.read<LedgerProvider>().deleteTransaction(transaction.id!);
      await _loadTransactions();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not delete entry. $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final customer = context.watch<LedgerProvider>().customerById(
          widget.customerId,
        );

    if (customer == null) {
      return Scaffold(
        extendBodyBehindAppBar: true,
        appBar: const GlassAppBar(title: Text('Party')),
        body: Padding(
          padding: EdgeInsets.only(top: glassAppBarInset(context)),
          child: const EmptyState(
            icon: Icons.person_off_outlined,
            title: 'Party not found',
            subtitle: 'This party may have been deleted.',
          ),
        ),
      );
    }

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: GlassAppBar(
        title: Text(
          customer.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: Column(
        children: <Widget>[
          Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              glassAppBarInset(context) + 8,
              20,
              0,
            ),
            child: _BalanceCard(customer: customer)
                .animate()
                .fadeIn(duration: 300.ms)
                .slideY(
                  begin: 0.04,
                  end: 0,
                  duration: 300.ms,
                  curve: Curves.easeOutCubic,
                ),
          ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
            child: Row(
              children: <Widget>[
                const Expanded(
                  child: Text(
                    'Ledger entries',
                    style: TextStyle(
                      color: KhataColors.textPrimary,
                      fontSize: 16.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.4,
                    ),
                  ),
                ),
                if (_transactions.isNotEmpty)
                  Text(
                    '${_transactions.length}',
                    style: const TextStyle(
                      color: KhataColors.textHint,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(
                    child: SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(strokeWidth: 2.4),
                    ),
                  )
                : _transactions.isEmpty
                    ? EmptyState(
                        icon: Icons.receipt_long_rounded,
                        title: 'No entries yet',
                        subtitle:
                            'Add a credit or a payment to start building this '
                            'ledger.',
                        action: FilledButton(
                          onPressed: _addEntry,
                          child: const Text('Add entry'),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 110),
                        physics: const BouncingScrollPhysics(
                          parent: AlwaysScrollableScrollPhysics(),
                        ),
                        itemCount: _transactions.length,
                        itemBuilder: (context, index) {
                          final transaction = _transactions[index];
                          final tile = TransactionTile(
                            transaction: transaction,
                            onDelete: () => _confirmDelete(transaction),
                          );
                          final padded = Padding(
                            padding: const EdgeInsets.only(bottom: 9),
                            child: tile,
                          );
                          if (index >= 12) return padded;
                          return padded
                              .animate()
                              .fadeIn(
                                duration: 240.ms,
                                delay: (index * 30).ms,
                              )
                              .slideY(
                                begin: 0.04,
                                end: 0,
                                duration: 240.ms,
                                curve: Curves.easeOutCubic,
                              );
                        },
                      ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addEntry,
        icon: const Icon(Icons.add_rounded),
        label: const Text('New entry'),
      ),
    );
  }
}

class _BalanceCard extends StatelessWidget {
  const _BalanceCard({required this.customer});

  final Customer customer;

  @override
  Widget build(BuildContext context) {
    final balance = customer.balance;
    final color = KhataColors.forBalance(balance);
    final tint = KhataColors.tintForBalance(balance);
    final caption = balance > 0
        ? 'To collect'
        : balance < 0
            ? 'To pay'
            : 'Settled';
    final hasPhone = customer.phone != null && customer.phone!.isNotEmpty;
    final hasAddress =
        customer.address != null && customer.address!.isNotEmpty;

    return GlassCard(
      blur: 12,
      borderRadius: 28,
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[
          Colors.white.withValues(alpha: 0.96),
          Color.alphaBlend(tint, Colors.white),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: tint,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(
                  Icons.account_balance_wallet_rounded,
                  size: 14,
                  color: color,
                ),
              ),
              const SizedBox(width: 8),
              const Text(
                'Current balance',
                style: TextStyle(
                  color: KhataColors.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.2,
                ),
              ),
              const Spacer(),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: tint,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  caption,
                  style: TextStyle(
                    color: color,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.2,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              CurrencyFormatter.format(balance.abs()),
              style: TextStyle(
                color: color,
                fontSize: 34,
                fontWeight: FontWeight.w800,
                letterSpacing: -1.4,
                height: 1.05,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            balance > 0
                ? '${customer.name} owes you this amount'
                : balance < 0
                    ? 'You owe ${customer.name} this amount'
                    : 'Nothing outstanding for this party',
            style: const TextStyle(
              color: KhataColors.textSecondary,
              fontSize: 12,
              height: 1.4,
            ),
          ),
          if (hasPhone || hasAddress) ...<Widget>[
            const SizedBox(height: 14),
            const Divider(),
            const SizedBox(height: 12),
            if (hasPhone)
              _ContactRow(
                icon: Icons.phone_outlined,
                text: customer.phone!,
              ),
            if (hasPhone && hasAddress) const SizedBox(height: 8),
            if (hasAddress)
              _ContactRow(
                icon: Icons.location_on_outlined,
                text: customer.address!,
              ),
          ],
        ],
      ),
    );
  }
}

class _ContactRow extends StatelessWidget {
  const _ContactRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Icon(icon, size: 15, color: KhataColors.textHint),
        const SizedBox(width: 9),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: KhataColors.textSecondary,
              fontSize: 13,
            ),
          ),
        ),
      ],
    );
  }
}
