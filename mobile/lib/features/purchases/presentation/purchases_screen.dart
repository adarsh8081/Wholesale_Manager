import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../l10n/app_localizations.dart';
import '../data/purchase_service.dart';

class PurchasesScreen extends ConsumerWidget {
  const PurchasesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final purchasesAsync = ref.watch(purchasesListProvider);
    final suppliers =
        ref.watch(suppliersListProvider).asData?.value ?? const [];
    final supplierNames = {for (final s in suppliers) s.id: s.name};

    return Scaffold(
      appBar: AppBar(title: Text(l10n.purchases)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/more/purchases/new'),
        icon: const Icon(Icons.add),
        label: const Text('New Purchase'),
      ),
      body: purchasesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text(e.toString())),
        data: (rows) {
          if (rows.isEmpty) {
            return EmptyStateWidget(
              icon: Icons.shopping_bag_outlined,
              title: l10n.emptyPurchasesTitle,
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(
              AppTheme.space12,
              AppTheme.space12,
              AppTheme.space12,
              88,
            ),
            itemCount: rows.length,
            separatorBuilder: (_, _) => const SizedBox(height: AppTheme.space8),
            itemBuilder: (context, i) {
              final p = rows[i];
              final sName = p.supplierId != null
                  ? (supplierNames[p.supplierId] ?? 'Supplier #${p.supplierId}')
                  : 'Direct Purchase';
              return Card(
                child: ListTile(
                  title: Text(
                    '${p.invoiceNo?.isNotEmpty == true ? p.invoiceNo : 'Purchase #${p.id}'} · $sName',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    '${AppDates.formatDisplayEpoch(p.purchaseDate)} · '
                    'Payable: ${Money(p.totalPaise - p.paidPaise).format()}',
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        Money(p.totalPaise).format(),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(width: 8),
                      if (p.status != 'CANCELLED')
                        IconButton(
                          icon: const Icon(
                            Icons.cancel_outlined,
                            color: AppTheme.danger,
                          ),
                          onPressed: () async {
                            final reason = await showReasonDialog(
                              context,
                              title: 'Cancel Purchase',
                              message:
                                  'Cancel this purchase and reverse stock?',
                              confirmLabel: 'Cancel Purchase',
                            );
                            if (reason != null && context.mounted) {
                              try {
                                await ref
                                    .read(purchaseServiceProvider)
                                    .cancelPurchase(p.id, reason);
                              } catch (e) {
                                if (context.mounted) {
                                  showErrorSnackBar(context, e);
                                }
                              }
                            }
                          },
                        )
                      else
                        const StatusPill(status: 'CANCELLED'),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
