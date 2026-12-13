import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../l10n/app_localizations.dart';
import '../../alerts/data/alert_service.dart';
import '../../auth/data/auth_service.dart';

class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final alertCount =
        ref.watch(alertSnapshotProvider).asData?.value.totalCount ?? 0;
    final account = ref.watch(activeAccountProvider).asData?.value;

    final items = <(IconData, String, String, String?, Color?)>[
      (
        Icons.qr_code_scanner,
        'Smart Scan (QR / Bill / Product OCR)',
        '/scan',
        'NEW',
        const Color(0xFF0284C7),
      ),
      (
        Icons.folder_copy_outlined,
        'Local Storage Vault (Media & DB)',
        '/more/vault',
        null,
        const Color(0xFFD97706),
      ),
      (
        Icons.manage_accounts_outlined,
        'My Profile, PIN & Biometrics',
        '/more/profile',
        null,
        AppTheme.primary,
      ),
      (Icons.receipt_long_outlined, l10n.bills, '/more/bills', null, null),
      (
        Icons.shopping_bag_outlined,
        l10n.purchases,
        '/more/purchases',
        null,
        null,
      ),
      (
        Icons.local_shipping_outlined,
        l10n.suppliers,
        '/more/suppliers',
        null,
        null,
      ),
      (Icons.bar_chart_outlined, l10n.reports, '/more/reports', null, null),
      (
        Icons.notifications_outlined,
        l10n.alerts,
        '/more/alerts',
        alertCount > 0 ? '$alertCount' : null,
        AppTheme.danger,
      ),
      (Icons.backup_outlined, l10n.backupRestore, '/more/backup', null, null),
      (
        Icons.health_and_safety_outlined,
        l10n.diagnostics,
        '/more/diagnostics',
        null,
        null,
      ),
      (Icons.settings_outlined, l10n.settings, '/more/settings', null, null),
    ];

    return Scaffold(
      appBar: AppBar(title: Text(l10n.navMore)),
      body: ListView(
        padding: const EdgeInsets.all(AppTheme.space12),
        children: [
          if (account != null) ...[
            FadeSlideIn(
              child: Container(
                padding: const EdgeInsets.all(AppTheme.space16),
                decoration: BoxDecoration(
                  gradient: AppTheme.heroGradient,
                  borderRadius: BorderRadius.circular(AppTheme.radius),
                ),
                child: InkWell(
                  onTap: () => context.push('/more/profile'),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 26,
                        backgroundColor: Colors.white,
                        backgroundImage:
                            account.avatarPath != null &&
                                File(account.avatarPath!).existsSync()
                            ? FileImage(File(account.avatarPath!))
                            : null,
                        child: account.avatarPath == null
                            ? Text(
                                account.displayName
                                    .substring(0, 1)
                                    .toUpperCase(),
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                  color: AppTheme.primary,
                                ),
                              )
                            : null,
                      ),
                      const SizedBox(width: AppTheme.space12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              account.displayName,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              'ID: ${account.userId}'
                              '${account.shopName?.isNotEmpty == true ? ' · ${account.shopName}' : ''}',
                              style: const TextStyle(
                                color: Color(0xFFD1FAE5),
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right, color: Colors.white),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppTheme.space12),
          ],
          ...items.map((item) {
            final color = item.$5 ?? AppTheme.primary;
            return Padding(
              padding: const EdgeInsets.only(bottom: AppTheme.space8),
              child: Card(
                child: ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: color.withAlpha(22),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(item.$1, color: color, size: 22),
                  ),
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
                            color: color,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            item.$4!,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      const Icon(Icons.chevron_right),
                    ],
                  ),
                  onTap: () => context.push(item.$3),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}
