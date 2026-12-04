import 'package:flutter_animate/flutter_animate.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:credit_flow/models/customer.dart';
import 'package:credit_flow/providers/ledger_provider.dart';
import 'package:credit_flow/screens/customer_detail_screen.dart';
import 'package:credit_flow/utils/app_colors.dart';
import 'package:credit_flow/utils/motion.dart';
import 'package:credit_flow/widgets/customer_card.dart';
import 'package:credit_flow/widgets/empty_state.dart';
import 'package:credit_flow/widgets/glass_bar.dart';
import 'package:credit_flow/widgets/glass_card.dart';

/// Parties tab: searchable list of every customer.
class CustomerListScreen extends StatefulWidget {
  const CustomerListScreen({super.key});

  @override
  State<CustomerListScreen> createState() => _CustomerListScreenState();
}

class _CustomerListScreenState extends State<CustomerListScreen> {
  final _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  /// Matches against [Customer.searchKey], which is lowercased once when the
  /// party is loaded, so a keystroke does one `contains` per row.
  List<Customer> _filter(List<Customer> customers) {
    final query = _query.trim().toLowerCase();
    if (query.isEmpty) return customers;
    return customers
        .where((customer) => customer.searchKey.contains(query))
        .toList(growable: false);
  }

  void _clear() {
    _searchController.clear();
    setState(() => _query = '');
  }

  @override
  Widget build(BuildContext context) {
    final k = KhataColors.of(context);
    final provider = context.watch<LedgerProvider>();
    final customers = _filter(provider.customers);
    final isSearching = _query.trim().isNotEmpty;
    final topInset = glassAppBarInset(context);
    final animateItems = Motion.entrance(context);

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: GlassAppBar(
        title: const Text('Parties'),
        actions: <Widget>[
          if (provider.customers.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(right: 20),
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: k.isDark
                        ? k.glassTop.withValues(alpha: k.glassTop.a * 0.5)
                        : Colors.white.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: k.glassBorder),
                  ),
                  child: Text(
                    '${provider.customers.length}',
                    style: TextStyle(
                      color: k.textSecondary,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      body: Column(
        children: <Widget>[
          Padding(
            padding: EdgeInsets.fromLTRB(20, topInset + 8, 20, 12),
            child: GlassCard(
              borderRadius: 18,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: TextField(
                controller: _searchController,
                textInputAction: TextInputAction.search,
                style: TextStyle(color: k.textPrimary, fontSize: 15),
                decoration: InputDecoration(
                  hintText: 'Search by name or phone',
                  filled: false,
                  isDense: true,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 15),
                  prefixIcon: const Icon(Icons.search_rounded, size: 20),
                  prefixIconConstraints: const BoxConstraints(
                    minWidth: 32,
                    minHeight: 32,
                  ),
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear search',
                          icon: const Icon(Icons.close_rounded, size: 17),
                          color: k.textHint,
                          onPressed: _clear,
                        ),
                ),
                onChanged: (value) => setState(() => _query = value),
              ),
            ),
          ),
          Expanded(
            child: customers.isEmpty
                ? EmptyState(
                    icon: isSearching
                        ? Icons.search_off_rounded
                        : Icons.people_outline_rounded,
                    title: isSearching ? 'No matches' : 'No parties yet',
                    subtitle: isSearching
                        ? 'Try a different name or phone number.'
                        : 'Add your first party to get started.',
                    action: isSearching
                        ? null
                        : FilledButton(
                            onPressed: () =>
                                Navigator.of(context)
                                    .pushNamed('/add-customer'),
                            child: const Text('Add party'),
                          ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(20, 2, 20, 120),
                    physics: const BouncingScrollPhysics(
                      parent: AlwaysScrollableScrollPhysics(),
                    ),
                    itemCount: customers.length,
                    itemBuilder: (context, index) {
                      final customer = customers[index];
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
                      if (!animateItems || index >= 12) return padded;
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
    );
  }
}
