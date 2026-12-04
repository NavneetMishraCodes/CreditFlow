import 'package:flutter_animate/flutter_animate.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:credit_flow/models/customer.dart';
import 'package:credit_flow/models/transaction.dart';
import 'package:credit_flow/providers/ledger_provider.dart';
import 'package:credit_flow/screens/add_customer_screen.dart';
import 'package:credit_flow/screens/add_transaction_screen.dart';
import 'package:credit_flow/utils/app_colors.dart';
import 'package:credit_flow/utils/currency_formatter.dart';
import 'package:credit_flow/utils/motion.dart';
import 'package:credit_flow/widgets/empty_state.dart';
import 'package:credit_flow/widgets/glass_bar.dart';
import 'package:credit_flow/widgets/glass_card.dart';
import 'package:credit_flow/widgets/transaction_tile.dart';

/// Customer detail: live balance, statement totals, contact details and the
/// entry history with edit and delete.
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
      final transactions = await context.read<LedgerProvider>().transactionsFor(
        widget.customerId,
      );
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
    final customer = context.read<LedgerProvider>().customerById(
      widget.customerId,
    );
    if (customer == null) return;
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

  Future<void> _editEntry(Transaction transaction) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AddTransactionScreen(
          customerId: widget.customerId,
          transaction: transaction,
        ),
      ),
    );
    if (mounted) {
      setState(() => _isLoading = true);
      await _loadTransactions();
    }
  }

  Future<void> _editParty(Customer customer) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => AddCustomerScreen(customer: customer)),
    );
    if (mounted) setState(() {});
  }

  Future<void> _deleteParty(Customer customer) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Delete ${customer.name}?'),
        content: Text(
          'This removes the party and all ${_transactions.length} '
          '${_transactions.length == 1 ? 'entry' : 'entries'} in their khata, on '
          'this device and in your account. This cannot be undone.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(
              'Delete',
              style: TextStyle(
                color: KhataColors.of(context).debit,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      await context.read<LedgerProvider>().deleteCustomer(widget.customerId);
      if (!mounted) return;
      Navigator.of(context).pop();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not delete party. $error')),
      );
    }
  }

  Future<void> _confirmDelete(Transaction transaction) async {
    final k = KhataColors.of(context);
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
            child: Text(
              'Delete',
              style: TextStyle(color: k.debit, fontWeight: FontWeight.w700),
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
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not delete entry. $error')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final k = KhataColors.of(context);
    final customer = context.watch<LedgerProvider>().customerById(
      widget.customerId,
    );
    final animate = Motion.entrance(context);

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

    final credited = _transactions
        .where((t) => t.isCredit)
        .fold<int>(0, (sum, t) => sum + t.amount);
    final paid = _transactions
        .where((t) => !t.isCredit)
        .fold<int>(0, (sum, t) => sum + t.amount);

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: GlassAppBar(
        title: Text(
          customer.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: <Widget>[
          IconButton(
            tooltip: 'Edit party',
            onPressed: () => _editParty(customer),
            icon: const Icon(Icons.edit_outlined),
          ),
          IconButton(
            tooltip: 'Delete party',
            onPressed: () => _deleteParty(customer),
            icon: const Icon(Icons.delete_outline_rounded),
          ),
          const SizedBox(width: 4),
        ],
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
            child: _BalanceCard(
              customer: customer,
              credited: credited,
              paid: paid,
              loading: _isLoading,
            )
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
                Expanded(
                  child: Text(
                    'Ledger entries',
                    style: TextStyle(
                      color: k.textPrimary,
                      fontSize: 16.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.4,
                    ),
                  ),
                ),
                if (_transactions.isNotEmpty)
                  Text(
                    '${_transactions.length}',
                    style: TextStyle(
                      color: k.textHint,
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
                        onEdit: () => _editEntry(transaction),
                        onDelete: () => _confirmDelete(transaction),
                      );
                      final padded = Padding(
                        padding: const EdgeInsets.only(bottom: 9),
                        child: tile,
                      );
                      if (!animate || index >= 12) return padded;
                      return padded
                          .animate()
                          .fadeIn(duration: 240.ms, delay: (index * 30).ms)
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
  const _BalanceCard({
    required this.customer,
    required this.credited,
    required this.paid,
    required this.loading,
  });

  final Customer customer;
  final int credited;
  final int paid;

  /// Until the entries have been read the statement totals are unknown, so they
  /// are shown as a placeholder instead of a false zero next to a real balance.
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final k = KhataColors.of(context);
    final balance = customer.balance;
    final color = k.forBalance(balance);
    final tint = k.tintForBalance(balance);
    final caption = balance > 0
        ? 'To collect'
        : balance < 0
        ? 'To pay'
        : 'Settled';
    final hasPhone = customer.phone != null && customer.phone!.isNotEmpty;
    final hasAddress = customer.address != null && customer.address!.isNotEmpty;

    return GlassCard(
      blur: 12,
      borderRadius: 28,
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[
          k.isDark ? k.glassTop : Colors.white.withValues(alpha: 0.96),
          k.isDark ? k.glassBottom : Color.alphaBlend(tint, Colors.white),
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
              Text(
                'Current balance',
                style: TextStyle(
                  color: k.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.2,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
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
            style: TextStyle(
              color: k.textSecondary,
              fontSize: 12,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 14),
          // Statement: every entry is either a credit or a payment, so these two
          // totals always reconcile with the balance above.
          Row(
            children: <Widget>[
              Expanded(
                child: _StatementStat(
                  label: 'Credit given',
                  paise: credited,
                  color: k.credit,
                  loading: loading,
                ),
              ),
              Container(width: 1, height: 30, color: k.hairline),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(left: 14),
                  child: _StatementStat(
                    label: 'Payments received',
                    paise: paid,
                    color: k.debit,
                    loading: loading,
                  ),
                ),
              ),
            ],
          ),
          if (hasPhone || hasAddress) ...<Widget>[
            const SizedBox(height: 14),
            Divider(color: k.hairline, height: 1),
            const SizedBox(height: 12),
            if (hasPhone)
              _ContactRow(icon: Icons.phone_outlined, text: customer.phone!),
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

class _StatementStat extends StatelessWidget {
  const _StatementStat({
    required this.label,
    required this.paise,
    required this.color,
    required this.loading,
  });

  final String label;
  final int paise;
  final Color color;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final k = KhataColors.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: k.textHint,
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 3),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            loading ? '—' : CurrencyFormatter.format(paise),
            style: TextStyle(
              color: loading ? k.textHint : color,
              fontSize: 14,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.2,
            ),
          ),
        ),
      ],
    );
  }
}

class _ContactRow extends StatelessWidget {
  const _ContactRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final k = KhataColors.of(context);

    return Row(
      children: <Widget>[
        Icon(icon, size: 15, color: k.textHint),
        const SizedBox(width: 9),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: k.textSecondary, fontSize: 13),
          ),
        ),
      ],
    );
  }
}
