import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../l10n/app_localizations.dart';
import '../../auth/data/auth_service.dart';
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
    final accountAsync = ref.watch(activeAccountProvider);

    final now = DateTime.now();
    final todayMs = AppDates.toUtcDayEpochMs(now);
    final monthStartMs = AppDates.toUtcDayEpochMs(
      DateTime(now.year, now.month, 1),
    );

    final bills = billsAsync.asData?.value ?? const [];
    final activeBills = bills.where((b) => b.status != 'CANCELLED').toList();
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
    final account = accountAsync.asData?.value;
    final lastBackupMs = settings?.lastBackupAtMs ?? 0;
    final daysSinceBackup = lastBackupMs > 0
        ? (DateTime.now().toUtc().millisecondsSinceEpoch - lastBackupMs) ~/
              Duration.millisecondsPerDay
        : -1;

    // 7-day sales pulse
    final dailyTotals = List<int>.generate(7, (idx) {
      final day = now.subtract(Duration(days: 6 - idx));
      final dayMs = AppDates.toUtcDayEpochMs(day);
      return activeBills
          .where((b) => b.billDate == dayMs)
          .fold<int>(0, (s, b) => s + b.totalPaise);
    });
    final maxDaySale = dailyTotals.fold<int>(1, (a, b) => a > b ? a : b);

    return Scaffold(
      appBar: AppBar(
        title: GestureDetector(
          onTap: () => context.push('/more/profile'),
          child: Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: const Color(0xFFD1FAE5),
                backgroundImage:
                    account?.avatarPath != null &&
                        File(account!.avatarPath!).existsSync()
                    ? FileImage(File(account.avatarPath!))
                    : null,
                child: account?.avatarPath == null
                    ? Text(
                        (account?.displayName ?? settings?.businessName ?? 'W')
                            .substring(0, 1)
                            .toUpperCase(),
                        style: const TextStyle(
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
                      settings?.businessName ?? l10n.appTitle,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (account != null)
                      Text(
                        'Hi, ${account.displayName}',
                        style: TextStyle(
                          fontSize: 12,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.qr_code_scanner),
            tooltip: 'Scan QR / OCR',
            onPressed: () => context.push('/scan'),
          ),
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
          if (daysSinceBackup < 0 || daysSinceBackup >= 7) ...[
            FadeSlideIn(
              child: Card(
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
            ),
            const SizedBox(height: AppTheme.space12),
          ],

          // Hero Gradient Business Summary
          FadeSlideIn(
            child: Container(
              padding: const EdgeInsets.all(AppTheme.space16),
              decoration: BoxDecoration(
                gradient: AppTheme.heroGradient,
                borderRadius: BorderRadius.circular(20),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x220F5132),
                    blurRadius: 16,
                    offset: Offset(0, 6),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'MARKET RECEIVABLES',
                        style: TextStyle(
                          color: Color(0xFFA7F3D0),
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.0,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withAlpha(32),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '${customers.length} Parties · ${products.length} SKUs',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    Money(totalPending).format(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: AppTheme.space12),
                  Row(
                    children: [
                      Expanded(
                        child: _HeroStat(
                          label: l10n.todaysSales,
                          value: Money(todaySales).format(),
                        ),
                      ),
                      Container(width: 1, height: 28, color: Colors.white24),
                      const SizedBox(width: AppTheme.space12),
                      Expanded(
                        child: _HeroStat(
                          label: l10n.overdueAmount,
                          value: Money(totalOverdue).format(),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppTheme.space16),

          // Quick Actions Row
          FadeSlideIn(
            delayMs: 60,
            child: Row(
              children: [
                Expanded(
                  child: _QuickActionTile(
                    icon: Icons.add_circle_outline,
                    label: l10n.navNewBill,
                    color: AppTheme.primary,
                    onTap: () => context.go('/new-bill'),
                  ),
                ),
                const SizedBox(width: AppTheme.space8),
                Expanded(
                  child: _QuickActionTile(
                    icon: Icons.qr_code_scanner,
                    label: 'Scan QR/OCR',
                    color: const Color(0xFF0284C7),
                    onTap: () => context.push('/scan'),
                  ),
                ),
                const SizedBox(width: AppTheme.space8),
                Expanded(
                  child: _QuickActionTile(
                    icon: Icons.payments_outlined,
                    label: l10n.addPayment,
                    color: AppTheme.success,
                    onTap: () => showModalBottomSheet<void>(
                      context: context,
                      isScrollControlled: true,
                      builder: (_) => const AddPaymentSheet(),
                    ),
                  ),
                ),
                const SizedBox(width: AppTheme.space8),
                Expanded(
                  child: _QuickActionTile(
                    icon: Icons.folder_copy_outlined,
                    label: 'Local Vault',
                    color: const Color(0xFFD97706),
                    onTap: () => context.push('/more/vault'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppTheme.space16),

          // 2x2 KPI Grid
          FadeSlideIn(
            delayMs: 110,
            child: GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: AppTheme.space12,
              mainAxisSpacing: AppTheme.space12,
              childAspectRatio: 1.4,
              children: [
                MetricCard(
                  label: l10n.todaysSales,
                  value: Money(todaySales).format(),
                  subtitle:
                      '${activeBills.where((b) => b.billDate == todayMs).length} bills today',
                  icon: Icons.receipt_long,
                  onTap: () => context.push('/more/bills'),
                ),
                MetricCard(
                  label: l10n.thisMonthSales,
                  value: Money(monthSales).format(),
                  subtitle: 'Month to date',
                  icon: Icons.trending_up,
                  accentColor: AppTheme.success,
                  onTap: () => context.push('/more/reports'),
                ),
                MetricCard(
                  label: l10n.totalPending,
                  value: Money(totalPending).format(),
                  subtitle: 'Credit outstanding',
                  icon: Icons.account_balance_wallet,
                  accentColor: AppTheme.danger,
                  onTap: () => context.go('/customers'),
                ),
                MetricCard(
                  label: l10n.overdueAmount,
                  value: Money(totalOverdue).format(),
                  subtitle: '${overdueList.length} overdue accounts',
                  icon: Icons.schedule,
                  accentColor: AppTheme.danger,
                  onTap: () => context.push('/more/alerts'),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppTheme.space12),

          // 7-Day Sales Trend Bar Card
          FadeSlideIn(
            delayMs: 150,
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(AppTheme.space16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SectionHeader(
                      title: 'Last 7 Days Sales',
                      actionLabel: 'Reports',
                      onAction: () => context.push('/more/reports'),
                    ),
                    const SizedBox(height: AppTheme.space12),
                    SizedBox(
                      height: 82,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: List.generate(7, (idx) {
                          final val = dailyTotals[idx];
                          final frac = maxDaySale > 0 ? val / maxDaySale : 0.0;
                          final day = now.subtract(Duration(days: 6 - idx));
                          const days = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
                          final label = days[day.weekday - 1];
                          return Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                AnimatedContainer(
                                  duration: const Duration(milliseconds: 350),
                                  width: 18,
                                  height: (frac * 54).clamp(6.0, 54.0),
                                  decoration: BoxDecoration(
                                    color: idx == 6
                                        ? AppTheme.primary
                                        : AppTheme.primary.withAlpha(110),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  label,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: idx == 6
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                      ),
                    ),
                  ],
                ),
              ),
            ),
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
          const SizedBox(height: AppTheme.space24),

          SectionHeader(
            title: l10n.topOverdueCustomers,
            actionLabel: 'View all',
            onAction: () => context.go('/customers'),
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
                        leading: CircleAvatar(
                          backgroundColor: const Color(0xFFFFEBEE),
                          child: Text(
                            c.customer.name.substring(0, 1).toUpperCase(),
                            style: const TextStyle(
                              color: AppTheme.danger,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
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
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (c.customer.phone?.isNotEmpty == true)
                              IconButton(
                                icon: const Icon(
                                  Icons.call,
                                  color: AppTheme.primary,
                                ),
                                tooltip: l10n.call,
                                onPressed: () => launchUrl(
                                  Uri.parse('tel:${c.customer.phone}'),
                                ),
                              ),
                            IconButton(
                              icon: const Icon(
                                Icons.payments_outlined,
                                color: AppTheme.success,
                              ),
                              tooltip: l10n.addPayment,
                              onPressed: () => showModalBottomSheet<void>(
                                context: context,
                                isScrollControlled: true,
                                builder: (_) => AddPaymentSheet(
                                  initialCustomerId: c.customer.id,
                                ),
                              ),
                            ),
                          ],
                        ),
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

class _HeroStat extends StatelessWidget {
  const _HeroStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(color: Color(0xFFD1FAE5), fontSize: 11),
        ),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _QuickActionTile extends StatelessWidget {
  const _QuickActionTile({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppTheme.radius),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: color.withAlpha(24),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color, size: 22),
              ),
              const SizedBox(height: 6),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
