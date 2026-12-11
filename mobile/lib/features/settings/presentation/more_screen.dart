import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../l10n/app_localizations.dart';
import '../../alerts/data/alert_service.dart';

class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final alertCount =
        ref.watch(alertSnapshotProvider).asData?.value.totalCount ?? 0;

    final items = <(IconData, String, String, String?)>[
      (Icons.receipt_long_outlined, l10n.bills, '/more/bills', null),
      (Icons.shopping_bag_outlined, l10n.purchases, '/more/purchases', null),
      (Icons.local_shipping_outlined, l10n.suppliers, '/more/suppliers', null),
      (Icons.bar_chart_outlined, l10n.reports, '/more/reports', null),
      (
        Icons.notifications_outlined,
        l10n.alerts,
        '/more/alerts',
        alertCount > 0 ? '$alertCount' : null,
      ),
      (Icons.backup_outlined, l10n.backupRestore, '/more/backup', null),
      (
        Icons.health_and_safety_outlined,
        l10n.diagnostics,
        '/more/diagnostics',
        null,
      ),
      (Icons.settings_outlined, l10n.settings, '/more/settings', null),
    ];

    return Scaffold(
      appBar: AppBar(title: Text(l10n.navMore)),
      body: ListView.separated(
        padding: const EdgeInsets.all(AppTheme.space12),
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(height: AppTheme.space8),
        itemBuilder: (context, i) {
          final item = items[i];
          return Card(
            child: ListTile(
              leading: Icon(item.$1, color: AppTheme.primary),
              title: Text(
                item.$2,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (item.$4 != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.danger,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        item.$4!,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  const Icon(Icons.chevron_right),
                ],
              ),
              onTap: () => context.push(item.$3),
            ),
          );
        },
      ),
    );
  }
}
