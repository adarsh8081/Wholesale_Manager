import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:printing/printing.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/db/app_database.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/money.dart';
import '../../../core/utils/qty.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../l10n/app_localizations.dart';
import '../../billing/data/bill_pdf_builder.dart';
import '../../payments/data/payment_service.dart';
import '../../payments/presentation/add_payment_sheet.dart';
import '../../settings/data/settings_repository.dart';
import '../../settings/domain/app_settings_model.dart';
import '../data/customer_repository.dart';
import 'customer_form_sheet.dart';

class CustomerDetailScreen extends ConsumerWidget {
  const CustomerDetailScreen({super.key, required this.customerId});

  final int customerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final summariesAsync = ref.watch(customerSummariesProvider);
    final summary = summariesAsync.asData?.value
        .where((s) => s.customer.id == customerId)
        .firstOrNull;

    if (summary == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final c = summary.customer;
    final repo = ref.watch(customerRepositoryProvider);
    final settings =
        ref.watch(businessSettingsProvider).asData?.value ??
        const BusinessSettings();

    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          title: Text(c.shopName?.isNotEmpty == true ? c.shopName! : c.name),
          actions: [
            IconButton(
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                builder: (_) => CustomerFormSheet(existing: c),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.archive_outlined),
              onPressed: () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: Text(l10n.delete),
                    content: Text('Deactivate ${c.name}?'),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: Text(l10n.cancel),
                      ),
                      FilledButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        child: Text(l10n.confirm),
                      ),
                    ],
                  ),
                );
                if (ok == true && context.mounted) {
                  await repo.deactivateCustomer(c.id);
                  if (context.mounted) context.pop();
                }
              },
            ),
          ],
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(AppTheme.space12),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppTheme.space16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Pending Balance'),
                              Text(
                                Money(summary.balancePaise).format(),
                                style: TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w700,
                                  color: summary.balancePaise > 0
                                      ? AppTheme.danger
                                      : AppTheme.success,
                                ),
                              ),
                            ],
                          ),
                          FilledButton.icon(
                            onPressed: () => showModalBottomSheet<void>(
                              context: context,
                              isScrollControlled: true,
                              builder: (_) =>
                                  AddPaymentSheet(initialCustomerId: c.id),
                            ),
                            icon: const Icon(Icons.payments_outlined),
                            label: Text(l10n.addPayment),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppTheme.space12),
                      Wrap(
                        spacing: AppTheme.space8,
                        runSpacing: AppTheme.space8,
                        children: [
                          if (c.phone?.isNotEmpty == true)
                            OutlinedButton.icon(
                              onPressed: () =>
                                  launchUrl(Uri.parse('tel:${c.phone}')),
                              icon: const Icon(Icons.call),
                              label: Text(l10n.call),
                            ),
                          if (c.phone?.isNotEmpty == true)
                            OutlinedButton.icon(
                              onPressed: () {
                                final digits = c.phone!.replaceAll(
                                  RegExp(r'\D'),
                                  '',
                                );
                                final msg = Uri.encodeComponent(
                                  'Hello ${c.name}, your pending balance with '
                                  '${settings.businessName} is ${Money(summary.balancePaise).format()}. '
                                  'Please arrange payment. Thank you.',
                                );
                                launchUrl(
                                  Uri.parse(
                                    'https://wa.me/91$digits?text=$msg',
                                  ),
                                  mode: LaunchMode.externalApplication,
                                );
                              },
                              icon: const Icon(Icons.chat_outlined),
                              label: Text(l10n.whatsapp),
                            ),
                          OutlinedButton.icon(
                            onPressed: () async {
                              final bills = await repo.getCustomerBills(c.id);
                              final payments = await repo.getCustomerPayments(
                                c.id,
                              );
                              final bytes =
                                  await BillPdfBuilder.buildCustomerStatement(
                                    customer: c,
                                    bills: bills,
                                    payments: payments,
                                    closingBalancePaise: summary.balancePaise,
                                    settings: settings,
                                  );
                              await Printing.sharePdf(
                                bytes: bytes,
                                filename: '${c.name}-statement.pdf',
                              );
                            },
                            icon: const Icon(Icons.picture_as_pdf_outlined),
                            label: Text(l10n.statementPdf),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppTheme.space12),
                      _AgeingStrip(summary: summary.ageing),
                    ],
                  ),
                ),
              ),
            ),
            const TabBar(
              tabs: [
                Tab(text: 'Bills'),
                Tab(text: 'Payments'),
                Tab(text: 'Top Items'),
                Tab(text: 'Monthly'),
              ],
            ),
            Expanded(
              child: TabBarView(
                children: [
                  _BillsTab(customerId: c.id),
                  _PaymentsTab(customerId: c.id),
                  _TopItemsTab(customerId: c.id),
                  _MonthlyTab(customerId: c.id),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AgeingStrip extends StatelessWidget {
  const _AgeingStrip({required this.summary});

  final dynamic summary;

  @override
  Widget build(BuildContext context) {
    final buckets = <(String, int)>[
      ('Current', summary.currentNotDuePaise as int),
      ('1-7d', summary.days1To7Paise as int),
      ('8-15d', summary.days8To15Paise as int),
      ('16-30d', summary.days16To30Paise as int),
      ('31-60d', summary.days31To60Paise as int),
      ('60+/Open', summary.total60PlusIncludingOpening as int),
    ];

    return Wrap(
      spacing: 8,
      runSpacing: 6,
      children: buckets
          .map(
            (b) => Chip(
              label: Text('${b.$1}: ${Money(b.$2).format()}'),
              visualDensity: VisualDensity.compact,
            ),
          )
          .toList(),
    );
  }
}

class _BillsTab extends ConsumerWidget {
  const _BillsTab({required this.customerId});

  final int customerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return FutureBuilder<List<Bill>>(
      future: ref
          .watch(customerRepositoryProvider)
          .getCustomerBills(customerId),
      builder: (context, snap) {
        final rows = snap.data ?? const [];
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (rows.isEmpty) {
          return const EmptyStateWidget(
            icon: Icons.receipt_long_outlined,
            title: 'No bills yet',
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.all(AppTheme.space12),
          itemCount: rows.length,
          itemBuilder: (context, i) {
            final b = rows[i];
            return Card(
              margin: const EdgeInsets.only(bottom: AppTheme.space8),
              child: ListTile(
                onTap: () => context.push('/more/bills/${b.id}'),
                title: Text(b.billNo),
                subtitle: Text(AppDates.formatDisplayEpoch(b.billDate)),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      Money(b.totalPaise).format(),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(width: 8),
                    StatusPill(status: b.status),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _PaymentsTab extends ConsumerWidget {
  const _PaymentsTab({required this.customerId});

  final int customerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return FutureBuilder<List<Payment>>(
      future: ref
          .watch(customerRepositoryProvider)
          .getCustomerPayments(customerId),
      builder: (context, snap) {
        final rows = snap.data ?? const [];
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (rows.isEmpty) {
          return const EmptyStateWidget(
            icon: Icons.payments_outlined,
            title: 'No payments yet',
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.all(AppTheme.space12),
          itemCount: rows.length,
          itemBuilder: (context, i) {
            final p = rows[i];
            final isVoid = p.isVoid == 1;
            return Card(
              margin: const EdgeInsets.only(bottom: AppTheme.space8),
              child: ListTile(
                title: Text(
                  Money(p.amountPaise).format(),
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    decoration: isVoid ? TextDecoration.lineThrough : null,
                  ),
                ),
                subtitle: Text(
                  '${AppDates.formatDisplayEpoch(p.paidOn)} · ${p.mode}'
                  '${p.reference?.isNotEmpty == true ? ' · ${p.reference}' : ''}'
                  '${isVoid ? ' (VOID: ${p.voidReason})' : ''}',
                ),
                trailing: isVoid
                    ? const StatusPill(status: 'CANCELLED')
                    : TextButton(
                        onPressed: () async {
                          final reason = await showReasonDialog(
                            context,
                            title: l10n.voidPayment,
                            message: 'Void this payment? Bill balances will be recalculated.',
                            confirmLabel: l10n.voidPayment,
                          );
                          if (reason != null && context.mounted) {
                            try {
                              await ref
                                  .read(paymentServiceProvider)
                                  .voidPayment(p.id, reason);
                              ref.invalidate(customerSummariesProvider);
                            } catch (e) {
                              if (context.mounted) {
                                showErrorSnackBar(context, e);
                              }
                            }
                          }
                        },
                        child: Text(l10n.voidPayment),
                      ),
              ),
            );
          },
        );
      },
    );
  }
}

class _TopItemsTab extends ConsumerWidget {
  const _TopItemsTab({required this.customerId});

  final int customerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return FutureBuilder<List<CustomerItemAggregate>>(
      future: ref
          .watch(customerRepositoryProvider)
          .getCustomerTopItems(customerId),
      builder: (context, snap) {
        final rows = snap.data ?? const [];
        if (rows.isEmpty) {
          return const EmptyStateWidget(
            icon: Icons.shopping_basket_outlined,
            title: 'No items purchased yet',
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.all(AppTheme.space12),
          itemCount: rows.length,
          itemBuilder: (context, i) {
            final item = rows[i];
            return Card(
              margin: const EdgeInsets.only(bottom: AppTheme.space8),
              child: ListTile(
                title: Text(item.productName),
                subtitle: Text(Qty(item.qtyMilli).format(unit: item.unit)),
                trailing: Text(
                  Money(item.totalPaise).format(),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _MonthlyTab extends ConsumerWidget {
  const _MonthlyTab({required this.customerId});

  final int customerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return FutureBuilder<List<CustomerMonthlyTotal>>(
      future: ref
          .watch(customerRepositoryProvider)
          .getCustomerMonthlyPurchases(customerId),
      builder: (context, snap) {
        final rows = snap.data ?? const [];
        if (rows.isEmpty) {
          return const EmptyStateWidget(
            icon: Icons.calendar_month_outlined,
            title: 'No monthly history yet',
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.all(AppTheme.space12),
          itemCount: rows.length,
          itemBuilder: (context, i) {
            final m = rows[i];
            return Card(
              margin: const EdgeInsets.only(bottom: AppTheme.space8),
              child: ListTile(
                title: Text(m.monthKey),
                subtitle: Text('${m.billCount} bills'),
                trailing: Text(
                  Money(m.totalPaise).format(),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
