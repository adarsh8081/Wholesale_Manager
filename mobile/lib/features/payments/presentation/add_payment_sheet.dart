import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/app_database.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/money.dart';
import '../../../l10n/app_localizations.dart';
import '../../billing/data/billing_service.dart';
import '../../customers/data/customer_repository.dart';
import '../data/payment_service.dart';
import '../domain/payment_allocator.dart';

class AddPaymentSheet extends ConsumerStatefulWidget {
  const AddPaymentSheet({super.key, this.initialCustomerId, this.preferBillId});

  final int? initialCustomerId;
  final int? preferBillId;

  @override
  ConsumerState<AddPaymentSheet> createState() => _AddPaymentSheetState();
}

class _AddPaymentSheetState extends ConsumerState<AddPaymentSheet> {
  int? _customerId;
  int? _preferBillId;
  String _mode = 'CASH';
  DateTime _paidOn = DateTime.now();
  final _amountCtrl = TextEditingController();
  final _refCtrl = TextEditingController();
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _customerId = widget.initialCustomerId;
    _preferBillId = widget.preferBillId;
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _refCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_customerId == null) {
      showErrorSnackBar(
        context,
        const AppException('NO_CUSTOMER', 'Select a customer'),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      final amount = Money.parse(_amountCtrl.text).paise;
      await ref
          .read(paymentServiceProvider)
          .record(
            customerId: _customerId!,
            amountPaise: amount,
            mode: _mode,
            paidOn: _paidOn,
            preferBillId: _preferBillId,
            reference: _refCtrl.text,
          );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final customers =
        ref.watch(customerSummariesProvider).asData?.value ?? const [];
    final allBills = ref.watch(billsListProvider).asData?.value ?? const [];

    final openBills = _customerId == null
        ? <Bill>[]
        : (allBills
              .where(
                (b) =>
                    b.customerId == _customerId &&
                    b.status != 'CANCELLED' &&
                    b.paidPaise < b.totalPaise,
              )
              .toList()
            ..sort((a, b) => a.billDate.compareTo(b.billDate)));

    if (_preferBillId != null && !openBills.any((b) => b.id == _preferBillId)) {
      _preferBillId = null;
    }

    final parsedAmount = Money.tryParse(_amountCtrl.text)?.paise ?? 0;
    final plan = planAllocation(
      parsedAmount,
      openBills
          .map(
            (b) => OpenBillRef(
              billId: b.id,
              billNo: b.billNo,
              duePaise: b.totalPaise - b.paidPaise,
              billDate: b.billDate,
            ),
          )
          .toList(),
      preferBillId: _preferBillId,
    );

    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppTheme.space16,
        AppTheme.space16,
        AppTheme.space16,
        MediaQuery.viewInsetsOf(context).bottom + AppTheme.space16,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.addPayment,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: AppTheme.space12),
            DropdownButtonFormField<int>(
              initialValue: _customerId,
              decoration: const InputDecoration(labelText: 'Customer *'),
              items: customers
                  .map(
                    (c) => DropdownMenuItem(
                      value: c.customer.id,
                      child: Text(
                        '${c.customer.shopName?.isNotEmpty == true ? c.customer.shopName! : c.customer.name} '
                        '(${Money(c.balancePaise).format()})',
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (v) => setState(() {
                _customerId = v;
                _preferBillId = null;
              }),
            ),
            const SizedBox(height: AppTheme.space8),
            TextField(
              controller: _amountCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Amount received (₹) *',
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: AppTheme.space8),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _mode,
                    decoration: const InputDecoration(labelText: 'Mode'),
                    items: const ['CASH', 'UPI', 'CHEQUE', 'BANK']
                        .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                        .toList(),
                    onChanged: (v) => setState(() => _mode = v ?? 'CASH'),
                  ),
                ),
                const SizedBox(width: AppTheme.space8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: _paidOn,
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2035),
                      );
                      if (picked != null) setState(() => _paidOn = picked);
                    },
                    icon: const Icon(Icons.calendar_today, size: 16),
                    label: Text(AppDates.formatDisplay(_paidOn)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppTheme.space8),
            if (openBills.isNotEmpty)
              DropdownButtonFormField<int?>(
                initialValue: _preferBillId,
                decoration: const InputDecoration(
                  labelText: 'Apply to specific bill (optional)',
                ),
                items: [
                  const DropdownMenuItem<int?>(
                    value: null,
                    child: Text('Auto FIFO (oldest unpaid first)'),
                  ),
                  ...openBills.map(
                    (b) => DropdownMenuItem<int?>(
                      value: b.id,
                      child: Text(
                        '${b.billNo} · Due ${Money(b.totalPaise - b.paidPaise).format()}',
                      ),
                    ),
                  ),
                ],
                onChanged: (v) => setState(() => _preferBillId = v),
              ),
            const SizedBox(height: AppTheme.space8),
            TextField(
              controller: _refCtrl,
              decoration: const InputDecoration(
                labelText: 'Reference (optional)',
              ),
            ),
            if (plan.allocations.isNotEmpty) ...[
              const SizedBox(height: AppTheme.space12),
              Text(
                'Allocation Preview',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              ...plan.allocations.map(
                (a) => Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(a.billNo),
                    Text(
                      Money(a.amountPaise).format(),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ],
            if (plan.unallocatedPaise > 0) ...[
              const SizedBox(height: AppTheme.space8),
              Text(
                '${Money(plan.unallocatedPaise).format()} reduces opening balance or remains as advance credit.',
                style: const TextStyle(color: AppTheme.primary),
              ),
            ],
            const SizedBox(height: AppTheme.space16),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: Text(_saving ? 'Saving...' : 'Save Payment'),
            ),
          ],
        ),
      ),
    );
  }
}
