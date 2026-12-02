import 'package:flutter_animate/flutter_animate.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:credit_flow/models/customer.dart';
import 'package:credit_flow/providers/ledger_provider.dart';
import 'package:credit_flow/screens/customer_detail_screen.dart';
import 'package:credit_flow/utils/app_colors.dart';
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

  List<Customer> _filter(List<Customer> customers) {
    final query = _query.trim().toLowerCase();
    if (query.isEmpty) return customers;
    return customers
        .where(
          (customer) =>
              customer.name.toLowerCase().contains(query) ||
              (customer.phone ?? '').toLowerCase().contains(query),
        )
        .toList(growable: false);
  }

  void _clear() {
    _searchController.clear();
    setState(() => _query = '');
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<LedgerProvider>();
    final customers = _filter(provider.customers);
    final isSearching = _query.trim().isNotEmpty;
    final topInset = glassAppBarInset(context);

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
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(20),
                    border:
                        Border.all(color: Colors.white.withValues(alpha: 0.9)),
                  ),
                  child: Text(
                    '${provider.customers.length}',
                    style: const TextStyle(
                      color: KhataColors.textSecondary,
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
                style: const TextStyle(
                  color: KhataColors.textPrimary,
                  fontSize: 15,
                ),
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
                          color: KhataColors.textHint,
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
                                Navigator.of(context).pushNamed('/add-customer'),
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
                            builder: (_) => CustomerDetailScreen(
                              customerId: customer.id!,
                            ),
                          ),
                        ),
                      );
                      final padded = Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: card,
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
    );
  }
}
