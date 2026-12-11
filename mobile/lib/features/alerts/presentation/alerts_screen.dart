import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/money.dart';
import '../../../core/utils/qty.dart';
import '../../../l10n/app_localizations.dart';
import '../data/alert_service.dart';

class AlertsScreen extends ConsumerWidget {
  const AlertsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final alertsAsync = ref.watch(alertSnapshotProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.alerts),
        actions: [
          if (alertsAsync.asData?.value != null)
            IconButton(
              icon: const Icon(Icons.notifications_active_outlined),
              tooltip: 'Test notification',
              onPressed: () async {
                final a = alertsAsync.asData!.value;
                await NotificationHelper.ensureNotificationPermission();
                await NotificationHelper.showSummaryNotification(
                  lowStockCount: a.lowStockProducts.length,
                  overdueCount: a.overdueCustomers.length,
                  overduePaise: a.totalOverduePaise,
                );
              },
            ),
        ],
      ),
      body: alertsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text(e.toString())),
        data: (alerts) {
          return ListView(
            padding: const EdgeInsets.all(AppTheme.space12),
            children: [
              Text(
                'Overdue Customers (${alerts.overdueCustomers.length})',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: AppTheme.space8),
              if (alerts.overdueCustomers.isEmpty)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(AppTheme.space16),
                    child: Text(l10n.noOverdueCustomers),
                  ),
                )
              else
                ...alerts.overdueCustomers.map(
                  (c) => Card(
                    margin: const EdgeInsets.only(bottom: AppTheme.space8),
                    child: ListTile(
                      onTap: () => context.push('/customers/${c.customer.id}'),
                      title: Text(
                        c.customer.shopName?.isNotEmpty == true
                            ? c.customer.shopName!
                            : c.customer.name,
                      ),
                      subtitle: Text(
                        'Overdue: ${Money(c.overduePaise).format()}',
                        style: const TextStyle(color: AppTheme.danger),
                      ),
                      trailing: c.customer.phone?.isNotEmpty == true
                          ? IconButton(
                              icon: const Icon(
                                Icons.call,
                                color: AppTheme.primary,
                              ),
                              onPressed: () => launchUrl(
                                Uri.parse('tel:${c.customer.phone}'),
                              ),
                            )
                          : null,
                    ),
                  ),
                ),
              const SizedBox(height: AppTheme.space16),
              Text(
                'Low Stock (${alerts.lowStockProducts.length})',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: AppTheme.space8),
              if (alerts.lowStockProducts.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(AppTheme.space16),
                    child: Text('All products are above reorder level'),
                  ),
                )
              else
                ...alerts.lowStockProducts.map(
                  (p) => Card(
                    margin: const EdgeInsets.only(bottom: AppTheme.space8),
                    child: ListTile(
                      onTap: () => context.push('/stock/${p.id}'),
                      title: Text(p.name),
                      subtitle: Text(
                        'Available: ${Qty(p.stockMilli).format(unit: p.unit)} · '
                        'Reorder at: ${Qty(p.reorderLevelMilli).format(unit: p.unit)}',
                      ),
                      trailing: TextButton(
                        onPressed: () => context.push('/more/purchases/new'),
                        child: const Text('Restock'),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
