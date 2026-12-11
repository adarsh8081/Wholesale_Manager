import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../l10n/app_localizations.dart';
import '../data/customer_repository.dart';
import 'customer_form_sheet.dart';

class CustomersScreen extends ConsumerStatefulWidget {
  const CustomersScreen({super.key});

  @override
  ConsumerState<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends ConsumerState<CustomersScreen> {
  String _search = '';
  String _area = 'ALL';
  bool _overdueOnly = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final customersAsync = ref.watch(customerSummariesProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.navCustomers)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          builder: (_) => const CustomerFormSheet(),
        ),
        icon: const Icon(Icons.person_add_outlined),
        label: Text(l10n.addCustomer),
      ),
      body: customersAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text(e.toString())),
        data: (all) {
          final areas = <String>{
            'ALL',
            ...all
                .map((c) => c.customer.area ?? '')
                .where((a) => a.trim().isNotEmpty),
          };
          if (!areas.contains(_area)) _area = 'ALL';

          final filtered = all.where((item) {
            final c = item.customer;
            final q = _search.toLowerCase();
            final matchesSearch =
                q.isEmpty ||
                c.name.toLowerCase().contains(q) ||
                (c.shopName ?? '').toLowerCase().contains(q) ||
                (c.phone ?? '').toLowerCase().contains(q) ||
                (c.area ?? '').toLowerCase().contains(q);
            final matchesArea = _area == 'ALL' || (c.area ?? '') == _area;
            final matchesOverdue = !_overdueOnly || item.overduePaise > 0;
            return matchesSearch && matchesArea && matchesOverdue;
          }).toList();

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(AppTheme.space12),
                child: Column(
                  children: [
                    TextField(
                      decoration: InputDecoration(
                        prefixIcon: const Icon(Icons.search),
                        hintText: l10n.searchCustomersHint,
                      ),
                      onChanged: (v) => setState(() => _search = v),
                    ),
                    const SizedBox(height: AppTheme.space8),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            initialValue: _area,
                            decoration: const InputDecoration(
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                            ),
                            items: areas
                                .map(
                                  (a) => DropdownMenuItem(
                                    value: a,
                                    child: Text(a == 'ALL' ? l10n.allAreas : a),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) =>
                                setState(() => _area = v ?? 'ALL'),
                          ),
                        ),
                        const SizedBox(width: AppTheme.space8),
                        FilterChip(
                          label: Text(l10n.overdueFilter),
                          selected: _overdueOnly,
                          onSelected: (v) => setState(() => _overdueOnly = v),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Expanded(
                child: filtered.isEmpty
                    ? EmptyStateWidget(
                        icon: Icons.people_outline,
                        title: l10n.emptyCustomersTitle,
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(
                          AppTheme.space12,
                          0,
                          AppTheme.space12,
                          88,
                        ),
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: AppTheme.space8),
                        itemBuilder: (context, index) {
                          final item = filtered[index];
                          final c = item.customer;
                          final balColor = item.balancePaise > 0
                              ? AppTheme.danger
                              : AppTheme.success;
                          return Card(
                            child: ListTile(
                              onTap: () => context.push('/customers/${c.id}'),
                              title: Text(
                                c.shopName?.isNotEmpty == true
                                    ? c.shopName!
                                    : c.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              subtitle: Text(
                                '${c.name}'
                                '${c.area?.isNotEmpty == true ? ' · ${c.area}' : ''}'
                                '${c.phone?.isNotEmpty == true ? ' · ${c.phone}' : ''}',
                              ),
                              trailing: Text(
                                Money(item.balancePaise).format(),
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 16,
                                  color: balColor,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}
