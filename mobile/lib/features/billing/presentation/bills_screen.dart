import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../l10n/app_localizations.dart';
import '../../customers/data/customer_repository.dart';
import '../data/billing_service.dart';

class BillsScreen extends ConsumerStatefulWidget {
  const BillsScreen({super.key});

  @override
  ConsumerState<BillsScreen> createState() => _BillsScreenState();
}

class _BillsScreenState extends ConsumerState<BillsScreen> {
  String _search = '';
  String _status = 'ALL';

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final billsAsync = ref.watch(billsListProvider);
    final customers =
        ref.watch(customerSummariesProvider).asData?.value ?? const [];
    final customerById = {for (final c in customers) c.customer.id: c.customer};

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.bills),
        actions: [
          IconButton(
            icon: const Icon(Icons.document_scanner_outlined),
            tooltip: 'Scan Bill OCR',
            onPressed: () => context.push('/scan?tab=1'),
          ),
        ],
      ),
      body: billsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text(e.toString())),
        data: (bills) {
          final filtered = bills.where((b) {
            final cust = customerById[b.customerId];
            final q = _search.toLowerCase();
            final custLabel = '${cust?.shopName ?? ''} ${cust?.name ?? ''}'
                .toLowerCase();
            final matchesSearch =
                q.isEmpty ||
                b.billNo.toLowerCase().contains(q) ||
                custLabel.contains(q);
            final matchesStatus = _status == 'ALL' || b.status == _status;
            return matchesSearch && matchesStatus;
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
                        hintText: l10n.searchBillsHint,
                      ),
                      onChanged: (v) => setState(() => _search = v),
                    ),
                    const SizedBox(height: AppTheme.space8),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children:
                            ['ALL', 'UNPAID', 'PARTIAL', 'PAID', 'CANCELLED']
                                .map(
                                  (s) => Padding(
                                    padding: const EdgeInsets.only(right: 8),
                                    child: ChoiceChip(
                                      label: Text(s),
                                      selected: _status == s,
                                      onSelected: (_) =>
                                          setState(() => _status = s),
                                    ),
                                  ),
                                )
                                .toList(),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: filtered.isEmpty
                    ? EmptyStateWidget(
                        icon: Icons.receipt_long_outlined,
                        title: l10n.emptyBillsTitle,
                        actionLabel: l10n.navNewBill,
                        onAction: () => context.go('/new-bill'),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.all(AppTheme.space12),
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: AppTheme.space8),
                        itemBuilder: (context, index) {
                          final b = filtered[index];
                          final cust = customerById[b.customerId];
                          final name = cust?.shopName?.isNotEmpty == true
                              ? cust!.shopName!
                              : (cust?.name ?? 'Customer #${b.customerId}');
                          return Card(
                            child: ListTile(
                              onTap: () => context.push('/more/bills/${b.id}'),
                              leading: CircleAvatar(
                                backgroundColor: b.attachmentPath != null
                                    ? const Color(0xFFE0F2FE)
                                    : const Color(0xFFE7F3EC),
                                child: Icon(
                                  b.attachmentPath != null
                                      ? Icons.photo_library_outlined
                                      : Icons.receipt_long,
                                  color: b.attachmentPath != null
                                      ? const Color(0xFF0284C7)
                                      : AppTheme.primary,
                                  size: 20,
                                ),
                              ),
                              title: Text(
                                '${b.billNo} · $name',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              subtitle: Text(
                                '${AppDates.formatDisplayEpoch(b.billDate)} · '
                                'Due: ${Money(b.totalPaise - b.paidPaise).format()}',
                              ),
                              trailing: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    Money(b.totalPaise).format(),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 16,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  StatusPill(status: b.status),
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
