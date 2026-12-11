import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../l10n/app_localizations.dart';
import '../../billing/data/billing_service.dart';
import '../../customers/data/customer_repository.dart';
import '../../payments/presentation/add_payment_sheet.dart';
import '../../products/data/product_repository.dart';
import '../../settings/data/settings_repository.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final billsAsync = ref.watch(billsListProvider);
    final customersAsync = ref.watch(customerSummariesProvider);
    final productsAsync = ref.watch(activeProductsProvider);
    final settingsAsync = ref.watch(businessSettingsProvider);

    final now = DateTime.now();
    final todayMs = AppDates.toUtcDayEpochMs(now);
    final monthStartMs = AppDates.toUtcDayEpochMs(
      DateTime(now.year, now.month, 1),
    );

    final bills = billsAsync.asData?.value ?? const [];
    final activeBills = bills.where((b) => b.status != 'CANCELLED');
    final todaySales = activeBills
        .where((b) => b.billDate == todayMs)
        .fold<int>(0, (s, b) => s + b.totalPaise);
    final monthSales = activeBills
        .where((b) => b.billDate >= monthStartMs && b.billDate <= todayMs)
        .fold<int>(0, (s, b) => s + b.totalPaise);

    final customers = customersAsync.asData?.value ?? const [];
    final totalPending = customers
        .where((c) => c.balancePaise > 0)
        .fold<int>(0, (s, c) => s + c.balancePaise);
    final totalOverdue = customers.fold<int>(0, (s, c) => s + c.overduePaise);
    final overdueList = customers.where((c) => c.overduePaise > 0).toList()
      ..sort((a, b) => b.overduePaise.compareTo(a.overduePaise));

    final products = productsAsync.asData?.value ?? const [];
    final lowStockCount = products
        .where((p) => p.stockMilli <= p.reorderLevelMilli)
        .length;

    final settings = settingsAsync.asData?.value;
    final lastBackupMs = settings?.lastBackupAtMs ?? 0;
    final daysSinceBackup = lastBackupMs > 0
        ? (DateTime.now().toUtc().millisecondsSinceEpoch - lastBackupMs) ~/
              Duration.millisecondsPerDay
        : -1;

    return Scaffold(
      appBar: AppBar(
        title: Text(settings?.businessName ?? l10n.appTitle),
        actions: [
          IconButton(
            icon: const Icon(Icons.notifications_outlined),
            tooltip: l10n.alerts,
            onPressed: () => context.push('/more/alerts'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppTheme.space16),
        children: [
          if (daysSinceBackup < 0 || daysSinceBackup >= 7)
            Card(
              color: daysSinceBackup < 0 || daysSinceBackup >= 14
                  ? const Color(0xFFFFEBEE)
                  : const Color(0xFFFFF8E1),
              child: ListTile(
                leading: Icon(
                  Icons.backup_outlined,
                  color: daysSinceBackup < 0 || daysSinceBackup >= 14
                      ? AppTheme.danger
                      : const Color(0xFF8D6E00),
                ),
                title: Text(
                  daysSinceBackup < 0
                      ? l10n.neverBackedUp
                      : l10n.lastBackupDays(daysSinceBackup),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/more/backup'),
              ),
            ),
          if (daysSinceBackup < 0 || daysSinceBackup >= 7)
            const SizedBox(height: AppTheme.space12),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: AppTheme.space12,
            mainAxisSpacing: AppTheme.space12,
            childAspectRatio: 1.45,
            children: [
              MetricCard(
                label: l10n.todaysSales,
                value: Money(todaySales).format(),
                icon: Icons.receipt_long,
                onTap: () => context.push('/more/bills'),
              ),
              MetricCard(
                label: l10n.thisMonthSales,
                value: Money(monthSales).format(),
                icon: Icons.trending_up,
                accentColor: AppTheme.success,
                onTap: () => context.push('/more/reports'),
              ),
              MetricCard(
                label: l10n.totalPending,
                value: Money(totalPending).format(),
                icon: Icons.account_balance_wallet,
                accentColor: AppTheme.danger,
                onTap: () => context.go('/customers'),
              ),
              MetricCard(
                label: l10n.overdueAmount,
                value: Money(totalOverdue).format(),
                icon: Icons.schedule,
                accentColor: AppTheme.danger,
                onTap: () => context.push('/more/alerts'),
              ),
            ],
          ),
          const SizedBox(height: AppTheme.space12),
          Card(
            child: ListTile(
              leading: Icon(
                Icons.inventory_2_outlined,
                color: lowStockCount > 0
                    ? const Color(0xFFE65100)
                    : AppTheme.success,
              ),
              title: Text(l10n.lowStockCount),
              subtitle: Text('$lowStockCount items at or below reorder level'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.go('/stock'),
            ),
          ),
          const SizedBox(height: AppTheme.space16),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => context.go('/new-bill'),
                  icon: const Icon(Icons.add),
                  label: Text(l10n.navNewBill),
                ),
              ),
              const SizedBox(width: AppTheme.space12),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    builder: (_) => const AddPaymentSheet(),
                  ),
                  icon: const Icon(Icons.payments_outlined),
                  label: Text(l10n.addPayment),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppTheme.space24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                l10n.topOverdueCustomers,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              TextButton(
                onPressed: () => context.go('/customers'),
                child: const Text('View all'),
              ),
            ],
          ),
          const SizedBox(height: AppTheme.space8),
          if (overdueList.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(AppTheme.space16),
                child: Text(l10n.noOverdueCustomers),
              ),
            )
          else
            ...overdueList
                .take(5)
                .map(
                  (c) => Padding(
                    padding: const EdgeInsets.only(bottom: AppTheme.space8),
                    child: Card(
                      child: ListTile(
                        title: Text(
                          c.customer.shopName?.isNotEmpty == true
                              ? c.customer.shopName!
                              : c.customer.name,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          '${c.customer.name} · Overdue: ${Money(c.overduePaise).format()}',
                          style: const TextStyle(color: AppTheme.danger),
                        ),
                        trailing: c.customer.phone?.isNotEmpty == true
                            ? IconButton(
                                icon: const Icon(
                                  Icons.call,
                                  color: AppTheme.primary,
                                ),
                                tooltip: l10n.call,
                                onPressed: () => launchUrl(
                                  Uri.parse('tel:${c.customer.phone}'),
                                ),
                              )
                            : const Icon(Icons.chevron_right),
                        onTap: () =>
                            context.push('/customers/${c.customer.id}'),
                      ),
                    ),
                  ),
                ),
        ],
      ),
    );
  }
}
