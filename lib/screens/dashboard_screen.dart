import 'dart:math' as math;

import 'package:flutter_animate/flutter_animate.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:credit_flow/models/customer.dart';
import 'package:credit_flow/providers/ledger_provider.dart';
import 'package:credit_flow/screens/add_transaction_screen.dart';
import 'package:credit_flow/screens/customer_detail_screen.dart';
import 'package:credit_flow/sync/sync_controller.dart';
import 'package:credit_flow/sync/sync_entities.dart';
import 'package:credit_flow/utils/app_colors.dart';
import 'package:credit_flow/utils/currency_formatter.dart';
import 'package:credit_flow/utils/date_formatter.dart';
import 'package:credit_flow/utils/motion.dart';
import 'package:credit_flow/widgets/balance_ring.dart';
import 'package:credit_flow/widgets/brand_lockup.dart';
import 'package:credit_flow/widgets/customer_card.dart';
import 'package:credit_flow/widgets/empty_state.dart';
import 'package:credit_flow/widgets/glass_bar.dart';
import 'package:credit_flow/widgets/glass_card.dart';
import 'package:credit_flow/widgets/sync_chip.dart';

/// Home tab: today's position, quick actions and the most recent parties.
class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key, this.onOpenParties});

  final VoidCallback? onOpenParties;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: GlassAppBar(
        title: const BrandLockup(),
        actions: <Widget>[
          IconButton(
            tooltip: 'Account',
            onPressed: () => Navigator.of(context).pushNamed('/profile'),
            icon: const Icon(Icons.person_outline_rounded),
          ),
          IconButton(
            tooltip: 'Search parties',
            onPressed: onOpenParties,
            icon: const Icon(Icons.search_rounded),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: _DashboardBody(onOpenParties: onOpenParties),
    );
  }
}

class _DashboardBody extends StatelessWidget {
  const _DashboardBody({this.onOpenParties});

  final VoidCallback? onOpenParties;

  /// Entrance animation only matters for the first screenful; deep rows skip it
  /// so long ledgers stay smooth.
  static const int _animatedItems = 8;
  static const int _recentCount = 6;

  static String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  Future<void> _openNewEntry(
    BuildContext context,
    LedgerProvider provider,
  ) async {
    final customers = provider.customers
        .where((customer) => customer.id != null)
        .toList(growable: false);

    if (customers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Add a party first, then record an entry.')),
      );
      return;
    }

    final selected = await showModalBottomSheet<Customer>(
      context: context,
      isScrollControlled: true,
      barrierColor: Colors.black.withValues(alpha: 0.35),
      builder: (_) => _PartyPickerSheet(customers: customers),
    );
    if (selected == null || !context.mounted) return;

    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AddTransactionScreen(customerId: selected.id!),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final k = KhataColors.of(context);
    final provider = context.watch<LedgerProvider>();
    final animate = Motion.entrance(context);

    if (!provider.hasLoaded) return const _LoadingLedger();

    final loadError = provider.loadError;
    if (loadError != null) {
      return _LedgerError(message: loadError, onRetry: provider.load);
    }

    final customers = provider.customers;
    final recent = customers.take(_recentCount).toList(growable: false);
    final animated = math.min(recent.length, _animatedItems);
    final topGap = glassContentTop(context) + 6;

    return RefreshIndicator(
      onRefresh: provider.load,
      color: k.brandDeep,
      backgroundColor: k.surface,
      edgeOffset: glassContentTop(context),
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        slivers: <Widget>[
          SliverPadding(
            padding: EdgeInsets.fromLTRB(20, topGap, 20, 0),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              _greeting(),
                              style: TextStyle(
                                color: k.textPrimary,
                                fontSize: 25,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.9,
                                height: 1.1,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              DateFormatter.longDate(DateTime.now()),
                              style: TextStyle(
                                color: k.textHint,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      SyncChip(onTap: () => SyncDetailSheet.show(context)),
                    ],
                  ),
                  const SizedBox(height: 18),
                  _BalanceHero(provider: provider)
                      .animate()
                      .fadeIn(duration: 340.ms)
                      .slideY(
                        begin: 0.04,
                        end: 0,
                        duration: 340.ms,
                        curve: Curves.easeOutCubic,
                      ),
                  const SizedBox(height: 14),
                  Row(
                        children: <Widget>[
                          Expanded(
                            child: _ActionTile(
                              icon: Icons.person_add_alt_1_rounded,
                              label: 'Add party',
                              caption: 'New khata',
                              onTap: () =>
                                  Navigator.of(context).pushNamed('/add-customer'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _ActionTile(
                              icon: Icons.add_card_rounded,
                              label: 'New entry',
                              caption: 'Credit or payment',
                              onTap: () => _openNewEntry(context, provider),
                            ),
                          ),
                        ],
                      )
                      .animate()
                      .fadeIn(duration: 320.ms, delay: 90.ms)
                      .slideY(
                        begin: 0.05,
                        end: 0,
                        duration: 320.ms,
                        curve: Curves.easeOutCubic,
                      ),
                  const SizedBox(height: 24),
                  _SectionHeader(
                    title: customers.isEmpty ? 'Parties' : 'Recent parties',
                    trailing: customers.isEmpty
                        ? null
                        : TextButton(
                            onPressed: onOpenParties,
                            child: const Text('See all'),
                          ),
                  ),
                ],
              ),
            ),
          ),
          if (customers.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                child: EmptyState(
                  icon: Icons.people_outline_rounded,
                  title: 'No parties yet',
                  subtitle:
                      'Add your first party to start tracking udhaar and '
                      'payments on this device.',
                  action: FilledButton(
                    onPressed: () =>
                        Navigator.of(context).pushNamed('/add-customer'),
                    child: const Text('Add party'),
                  ),
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              sliver: SliverList.builder(
                itemCount: recent.length,
                itemBuilder: (context, index) {
                  final customer = recent[index];
                  final card = CustomerCard(
                    customer: customer,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            CustomerDetailScreen(customerId: customer.id!),
                      ),
                    ),
                  );
                  final padded = Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: card,
                  );
                  if (!animate || index >= animated) return padded;
                  return padded
                      .animate()
                      .fadeIn(duration: 260.ms, delay: (index * 40).ms)
                      .slideY(
                        begin: 0.04,
                        end: 0,
                        duration: 260.ms,
                        curve: Curves.easeOutCubic,
                      );
                },
              ),
            ),
          if (customers.isNotEmpty)
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(20, 18, 20, 120),
                child: _LocalFooter(),
              ),
            )
          else
            const SliverToBoxAdapter(child: SizedBox(height: 120)),
        ],
      ),
    );
  }
}

/// The headline card: net position, settled ratio and the collect/pay split.
class _BalanceHero extends StatelessWidget {
  const _BalanceHero({required this.provider});

  final LedgerProvider provider;

  @override
  Widget build(BuildContext context) {
    final k = KhataColors.of(context);
    final net = provider.netPosition;
    final receivable = provider.totalReceivable;
    final payable = provider.totalPayable;
    final parties = provider.customers.length;
    final settled = provider.settledCount;
    final ratio = parties == 0 ? 0.0 : settled / parties;
    final netColor = net < 0 ? k.debit : k.credit;

    return GlassCard(
      blur: 14,
      borderRadius: 28,
      padding: const EdgeInsets.fromLTRB(20, 18, 18, 18),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: k.isDark
            ? <Color>[k.glassTop, k.glassBottom]
            : const <Color>[Color(0xF5FFFFFF), Color(0xBFE9F6EF)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Container(
                          width: 22,
                          height: 22,
                          decoration: BoxDecoration(
                            color: k.creditSoft,
                            borderRadius: BorderRadius.circular(7),
                          ),
                          child: Icon(
                            Icons.account_balance_wallet_rounded,
                            size: 13,
                            color: k.brandDeep,
                          ),
                        ),
                        const SizedBox(width: 7),
                        Text(
                          'NET POSITION',
                          style: TextStyle(
                            color: k.textHint,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.1,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: _AnimatedAmount(
                        paise: net.abs(),
                        style: TextStyle(
                          color: netColor,
                          fontSize: 33,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -1.5,
                          height: 1.05,
                        ),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      net == 0
                          ? 'Every khata is settled'
                          : net > 0
                          ? 'Still to collect from your parties'
                          : 'You still have to pay',
                      style: TextStyle(
                        color: k.textSecondary,
                        fontSize: 12,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              BalanceRing(
                progress: ratio,
                center: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      '$settled/$parties',
                      style: TextStyle(
                        color: k.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                      ),
                    ),
                    Text(
                      'settled',
                      style: TextStyle(
                        color: k.textHint,
                        fontSize: 9,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.2,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _SplitBar(receivable: receivable, payable: payable),
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              Expanded(
                child: _HeroStat(
                  label: 'To collect',
                  paise: receivable,
                  color: k.credit,
                  tint: k.creditSoft,
                  icon: Icons.south_west_rounded,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _HeroStat(
                  label: 'To pay',
                  paise: payable,
                  color: k.debit,
                  tint: k.debitSoft,
                  icon: Icons.north_east_rounded,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SplitBar extends StatelessWidget {
  const _SplitBar({required this.receivable, required this.payable});

  final int receivable;
  final int payable;

  @override
  Widget build(BuildContext context) {
    final k = KhataColors.of(context);
    final total = receivable + payable;
    final ratio = total == 0 ? 0.0 : receivable / total;

    if (total == 0) {
      return Container(
        height: 8,
        decoration: BoxDecoration(
          color: k.hairline,
          borderRadius: BorderRadius.circular(8),
        ),
      );
    }

    final left = (ratio * 1000).round().clamp(1, 999);
    final right = 1000 - left;

    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: SizedBox(
        height: 8,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Expanded(
              flex: left,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: <Color>[k.brandLight, k.brandDeep],
                  ),
                ),
              ),
            ),
            Expanded(
              flex: right,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: <Color>[
                      k.debit.withValues(alpha: 0.55),
                      k.debit,
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroStat extends StatelessWidget {
  const _HeroStat({
    required this.label,
    required this.paise,
    required this.color,
    required this.tint,
    required this.icon,
  });

  final String label;
  final int paise;
  final Color color;
  final Color tint;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final k = KhataColors.of(context);

    return Row(
      children: <Widget>[
        Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            color: tint,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Icon(icon, size: 14, color: color),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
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
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  CurrencyFormatter.format(paise),
                  style: TextStyle(
                    color: color,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _AnimatedAmount extends StatelessWidget {
  const _AnimatedAmount({required this.paise, required this.style});

  final int paise;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final duration = Motion.duration(
      context,
      const Duration(milliseconds: 750),
    );
    if (duration == Duration.zero) {
      return Text(CurrencyFormatter.format(paise), style: style, maxLines: 1);
    }
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: paise.toDouble()),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (context, value, _) => Text(
        CurrencyFormatter.format(value.round()),
        style: style,
        maxLines: 1,
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.icon,
    required this.label,
    required this.caption,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String caption;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final k = KhataColors.of(context);

    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
      borderRadius: 20,
      onTap: onTap,
      child: Row(
        children: <Widget>[
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: k.accentSoft,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 18, color: k.accent),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: k.textPrimary,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  caption,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: k.textHint, fontSize: 10.5),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final k = KhataColors.of(context);

    return Row(
      children: <Widget>[
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              color: k.textPrimary,
              fontSize: 16.5,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.4,
            ),
          ),
        ),
        ?trailing,
      ],
    );
  }
}

class _LocalFooter extends StatelessWidget {
  const _LocalFooter();

  @override
  Widget build(BuildContext context) {
    final k = KhataColors.of(context);
    final sync = context.watch<SyncController>();
    final deviceOnly = sync.status == SyncStatus.signedOut;

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        Icon(
          deviceOnly ? Icons.smartphone_rounded : Icons.cloud_done_rounded,
          size: 13,
          color: k.textHint,
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            deviceOnly
                ? 'Your khata is stored on this device only'
                : 'Saved on this device and backed up to your account',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: k.textHint,
              fontSize: 11,
              letterSpacing: 0.1,
            ),
          ),
        ),
      ],
    );
  }
}

/// Bottom sheet that picks the party for a new entry.
class _PartyPickerSheet extends StatelessWidget {
  const _PartyPickerSheet({required this.customers});

  final List<Customer> customers;

  @override
  Widget build(BuildContext context) {
    final k = KhataColors.of(context);

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
        child: GlassCard(
          blur: 22,
          borderRadius: 28,
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.62,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: k.hairline,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(6, 12, 0, 4),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          'Choose a party',
                          style: TextStyle(
                            color: k.textPrimary,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.3,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Close',
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close_rounded, size: 20),
                        color: k.textHint,
                      ),
                    ],
                  ),
                ),
                Flexible(
                  child: ListView.builder(
                    shrinkWrap: true,
                    padding: const EdgeInsets.only(bottom: 6),
                    itemCount: customers.length,
                    itemBuilder: (context, index) {
                      final customer = customers[index];
                      final color = k.forBalance(customer.balance);
                      return ListTile(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 10,
                        ),
                        title: Text(
                          customer.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: k.textPrimary,
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle:
                            customer.phone != null && customer.phone!.isNotEmpty
                            ? Text(
                                customer.phone!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: k.textHint,
                                  fontSize: 11.5,
                                ),
                              )
                            : null,
                        trailing: Text(
                          CurrencyFormatter.format(customer.balance.abs()),
                          style: TextStyle(
                            color: color,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        onTap: () => Navigator.of(context).pop(customer),
                      );
                    },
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

class _LoadingLedger extends StatelessWidget {
  const _LoadingLedger();

  @override
  Widget build(BuildContext context) {
    final k = KhataColors.of(context);

    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const SizedBox(
            width: 26,
            height: 26,
            child: CircularProgressIndicator(strokeWidth: 2.4),
          ),
          const SizedBox(height: 16),
          Text(
            'Opening your khata…',
            style: TextStyle(color: k.textSecondary, fontSize: 13),
          ),
        ],
      ),
    );
  }
}

class _LedgerError extends StatelessWidget {
  const _LedgerError({required this.message, required this.onRetry});

  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    final k = KhataColors.of(context);

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(Icons.error_outline_rounded, size: 40, color: k.debit),
            const SizedBox(height: 16),
            Text(
              'Could not open the ledger',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: k.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: k.textSecondary,
                fontSize: 13,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () => onRetry(),
              child: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }
}
