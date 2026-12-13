import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:printing/printing.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/money.dart';
import '../../../core/utils/qty.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../l10n/app_localizations.dart';
import '../../customers/data/customer_repository.dart';
import '../../payments/presentation/add_payment_sheet.dart';
import '../../settings/data/settings_repository.dart';
import '../../settings/domain/app_settings_model.dart';
import '../../storage/data/local_vault_service.dart';
import '../data/bill_pdf_builder.dart';
import '../data/billing_service.dart';

class BillDetailScreen extends ConsumerStatefulWidget {
  const BillDetailScreen({super.key, required this.billId});

  final int billId;

  @override
  ConsumerState<BillDetailScreen> createState() => _BillDetailScreenState();
}

class _BillDetailScreenState extends ConsumerState<BillDetailScreen> {
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final service = ref.watch(billingServiceProvider);
    final settings =
        ref.watch(businessSettingsProvider).asData?.value ??
        const BusinessSettings();

    // Watch bills list so cancel/payment actions rebuild detail automatically.
    ref.watch(billsListProvider);

    return FutureBuilder<BillDetailData?>(
      future: service.getBillDetail(widget.billId),
      builder: (context, snap) {
        final detail = snap.data;
        if (detail == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const Center(child: CircularProgressIndicator()),
          );
        }
        final b = detail.bill;
        final c = detail.customer;
        final duePaise = b.totalPaise - b.paidPaise;

        return Scaffold(
          appBar: AppBar(
            title: Text(b.billNo),
            actions: [
              IconButton(
                icon: const Icon(Icons.share),
                tooltip: l10n.sharePdf,
                onPressed: () async {
                  final bytes = await BillPdfBuilder.buildInvoice(
                    bill: b,
                    customer: c,
                    items: detail.items,
                    settings: settings,
                  );
                  await ref
                      .read(localVaultServiceProvider)
                      .savePdf(
                        bytes: bytes,
                        filename: '${b.billNo}.pdf',
                        entityType: 'bill',
                        entityId: b.id,
                      );
                  ref.invalidate(mediaVaultStreamProvider);
                  await Printing.sharePdf(
                    bytes: bytes,
                    filename: '${b.billNo}.pdf',
                  );
                },
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(AppTheme.space16),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppTheme.space16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              c.shopName?.isNotEmpty == true
                                  ? c.shopName!
                                  : c.name,
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                          ),
                          StatusPill(status: b.status),
                        ],
                      ),
                      const SizedBox(height: AppTheme.space4),
                      Text('Date: ${AppDates.formatDisplayEpoch(b.billDate)}'),
                      if (b.dueDate != null)
                        Text('Due: ${AppDates.formatDisplayEpoch(b.dueDate!)}'),
                      if (b.cancelReason?.isNotEmpty == true)
                        Text(
                          'Cancelled: ${b.cancelReason}',
                          style: const TextStyle(color: AppTheme.danger),
                        ),
                      const Divider(height: 20),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _metricCol('Total', Money(b.totalPaise).format()),
                          _metricCol(
                            'Paid',
                            Money(b.paidPaise).format(),
                            color: AppTheme.success,
                          ),
                          _metricCol(
                            'Due',
                            Money(duePaise).format(),
                            color: duePaise > 0
                                ? AppTheme.danger
                                : AppTheme.success,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              if (b.attachmentPath != null &&
                  File(b.attachmentPath!).existsSync()) ...[
                const SizedBox(height: AppTheme.space12),
                Card(
                  child: InkWell(
                    onTap: () => showPhotoViewer(
                      context,
                      File(b.attachmentPath!),
                      title: '${b.billNo} Photo',
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(AppTheme.space12),
                      child: Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Image.file(
                              File(b.attachmentPath!),
                              width: 56,
                              height: 56,
                              fit: BoxFit.cover,
                            ),
                          ),
                          const SizedBox(width: AppTheme.space12),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Scanned Bill Photo (Vault)',
                                  style: TextStyle(fontWeight: FontWeight.w700),
                                ),
                                Text(
                                  'Tap to zoom full receipt',
                                  style: TextStyle(fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                          const Icon(Icons.zoom_in),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: AppTheme.space12),
              Text('Items', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: AppTheme.space8),
              ...detail.items.map(
                (i) => Card(
                  margin: const EdgeInsets.only(bottom: AppTheme.space8),
                  child: ListTile(
                    title: Text(i.productName),
                    subtitle: Text(
                      '${Qty(i.qtyMilli).format(unit: i.unit)} × ${Money(i.ratePaise).format()}'
                      '${i.taxPaise > 0 ? ' (+GST ${Money(i.taxPaise).format()})' : ''}',
                    ),
                    trailing: Text(
                      Money(i.lineTotalPaise).format(),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppTheme.space16),
              if (b.status != 'CANCELLED') ...[
                FilledButton.icon(
                  onPressed: () => showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    builder: (_) => AddPaymentSheet(
                      initialCustomerId: c.id,
                      preferBillId: b.id,
                    ),
                  ),
                  icon: const Icon(Icons.payments_outlined),
                  label: Text(l10n.addPayment),
                ),
                const SizedBox(height: AppTheme.space8),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.danger,
                  ),
                  onPressed: () async {
                    final reason = await showReasonDialog(
                      context,
                      title: l10n.cancelBill,
                      message:
                          'Cancel ${b.billNo}? Stock will be restored and payments re-allocated.',
                      confirmLabel: l10n.cancelBill,
                    );
                    if (reason != null && context.mounted) {
                      try {
                        await service.cancelBill(b.id, reason);
                        ref.invalidate(customerSummariesProvider);
                        if (mounted) setState(() {});
                      } catch (e) {
                        if (context.mounted) showErrorSnackBar(context, e);
                      }
                    }
                  },
                  icon: const Icon(Icons.cancel_outlined),
                  label: Text(l10n.cancelBill),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _metricCol(String label, String value, {Color? color}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 12)),
        Text(
          value,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
      ],
    );
  }
}
