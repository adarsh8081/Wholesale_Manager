import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../l10n/app_localizations.dart';
import '../../payments/presentation/add_payment_sheet.dart';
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

          final totalDue = all
              .where((c) => c.balancePaise > 0)
              .fold<int>(0, (s, c) => s + c.balancePaise);

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppTheme.space12,
                  AppTheme.space8,
                  AppTheme.space12,
                  AppTheme.space8,
                ),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        gradient: AppTheme.heroGradient,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '${all.length} Customers',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            'Receivable: ${Money(totalDue).format()}',
                            style: const TextStyle(
                              color: Color(0xFFA7F3D0),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppTheme.space8),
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
                          final title = c.shopName?.isNotEmpty == true
                              ? c.shopName!
                              : c.name;
                          return Card(
                            child: ListTile(
                              onTap: () => context.push('/customers/${c.id}'),
                              leading: CircleAvatar(
                                backgroundColor: item.overduePaise > 0
                                    ? const Color(0xFFFFEBEE)
                                    : const Color(0xFFE7F3EC),
                                child: Text(
                                  title.substring(0, 1).toUpperCase(),
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: item.overduePaise > 0
                                        ? AppTheme.danger
                                        : AppTheme.primary,
                                  ),
                                ),
                              ),
                              title: Text(
                                title,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${c.name}'
                                    '${c.area?.isNotEmpty == true ? ' · ${c.area}' : ''}'
                                    '${c.phone?.isNotEmpty == true ? ' · ${c.phone}' : ''}',
                                  ),
                                  if (item.overduePaise > 0)
                                    Text(
                                      'Overdue: ${Money(item.overduePaise).format()}',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: AppTheme.danger,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                ],
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    Money(item.balancePaise).format(),
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 15,
                                      color: balColor,
                                    ),
                                  ),
                                  IconButton(
                                    icon: const Icon(
                                      Icons.payments_outlined,
                                      size: 20,
                                      color: AppTheme.primary,
                                    ),
                                    onPressed: () => showModalBottomSheet<void>(
                                      context: context,
                                      isScrollControlled: true,
                                      builder: (_) => AddPaymentSheet(
                                        initialCustomerId: c.id,
                                      ),
                                    ),
                                  ),
                                ],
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
