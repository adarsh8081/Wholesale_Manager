import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:printing/printing.dart';

import '../../../core/db/app_database.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/money.dart';
import '../../../core/utils/qty.dart';
import '../../../l10n/app_localizations.dart';
import '../../customers/data/customer_repository.dart';
import '../../customers/presentation/customer_form_sheet.dart';
import '../../products/data/product_repository.dart';
import '../../settings/data/settings_repository.dart';
import '../../settings/domain/app_settings_model.dart';
import '../data/bill_pdf_builder.dart';
import '../data/billing_service.dart';
import '../domain/bill_calculator.dart';

class _DraftBillLine {
  _DraftBillLine({
    required this.product,
    required this.qtyCtrl,
    required this.rateCtrl,
    required this.discCtrl,
  });

  final Product product;
  final TextEditingController qtyCtrl;
  final TextEditingController rateCtrl;
  final TextEditingController discCtrl;

  void dispose() {
    qtyCtrl.dispose();
    rateCtrl.dispose();
    discCtrl.dispose();
  }
}

class NewBillScreen extends ConsumerStatefulWidget {
  const NewBillScreen({super.key});

  @override
  ConsumerState<NewBillScreen> createState() => _NewBillScreenState();
}

class _NewBillScreenState extends ConsumerState<NewBillScreen> {
  int? _customerId;
  DateTime _billDate = DateTime.now();
  DateTime? _dueDate;
  String _search = '';
  String _mode = 'CASH';
  final _billDiscountCtrl = TextEditingController(text: '0');
  final _paidNowCtrl = TextEditingController(text: '0');
  final _notesCtrl = TextEditingController();
  final List<_DraftBillLine> _lines = [];
  bool _saving = false;

  @override
  void dispose() {
    _billDiscountCtrl.dispose();
    _paidNowCtrl.dispose();
    _notesCtrl.dispose();
    for (final l in _lines) {
      l.dispose();
    }
    super.dispose();
  }

  void _addProduct(Product p) {
    final existingIdx = _lines.indexWhere((l) => l.product.id == p.id);
    if (existingIdx >= 0) {
      final line = _lines[existingIdx];
      final currentQty = Qty.tryParse(line.qtyCtrl.text)?.milli ?? 1000;
      line.qtyCtrl.text = Qty(currentQty + 1000).format();
    } else {
      _lines.add(
        _DraftBillLine(
          product: p,
          qtyCtrl: TextEditingController(text: '1'),
          rateCtrl: TextEditingController(
            text: Money(p.sellingPricePaise).toPlainString(),
          ),
          discCtrl: TextEditingController(text: '0'),
        ),
      );
    }
    setState(() => _search = '');
  }

  void _removeLine(int index) {
    _lines[index].dispose();
    setState(() => _lines.removeAt(index));
  }

  Future<void> _save({required bool sharePdf}) async {
    if (_customerId == null) {
      showErrorSnackBar(
        context,
        const AppException('NO_CUSTOMER', 'Select a customer first'),
      );
      return;
    }
    if (_lines.isEmpty) {
      showErrorSnackBar(
        context,
        const AppException('EMPTY_LINES', 'Add at least one product'),
      );
      return;
    }

    final settings =
        ref.read(businessSettingsProvider).asData?.value ??
        const BusinessSettings();
    final lineDrafts = <BillLineDraft>[];
    final calcInputs = <BillLineInput>[];
    final lowStockNames = <String>[];

    try {
      for (final l in _lines) {
        final q = Qty.parse(l.qtyCtrl.text).milli;
        final r = Money.parse(l.rateCtrl.text).paise;
        final d = Money.parse(l.discCtrl.text.isEmpty ? '0' : l.discCtrl.text)
            .paise;
        if (l.product.stockMilli < q) {
          lowStockNames.add(l.product.name);
        }
        lineDrafts.add(
          BillLineDraft(
            productId: l.product.id,
            qtyMilli: q,
            ratePaise: r,
            discountPaise: d,
          ),
        );
        calcInputs.add(
          BillLineInput(
            productId: l.product.id,
            productName: l.product.name,
            unit: l.product.unit,
            qtyMilli: q,
            ratePaise: r,
            costPaiseSnapshot: l.product.purchasePricePaise,
            discountPaise: d,
            taxBp: l.product.gstRateBp,
          ),
        );
      }

      final billDisc = Money.parse(
        _billDiscountCtrl.text.isEmpty ? '0' : _billDiscountCtrl.text,
      ).paise;
      final paidNow = Money.parse(
        _paidNowCtrl.text.isEmpty ? '0' : _paidNowCtrl.text,
      ).paise;

      final preview = BillCalculator.calculate(
        calcInputs,
        gstEnabled: settings.gstEnabled,
        billDiscountPaise: billDisc,
        roundOff: settings.roundOff,
      );

      if (lowStockNames.isNotEmpty && settings.allowNegativeStock) {
        final proceed = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Stock warning'),
            content: Text(
              'Stock will go negative for: ${lowStockNames.join(', ')}. Save anyway?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Save anyway'),
              ),
            ],
          ),
        );
        if (proceed != true) return;
      }

      if (!mounted) return;
      setState(() => _saving = true);

      final due =
          _dueDate ?? _billDate.add(Duration(days: settings.defaultDueDays));
      final billing = ref.read(billingServiceProvider);
      final result = await billing.createBill(
        BillDraft(
          customerId: _customerId!,
          billDate: _billDate,
          dueDate: due,
          lines: lineDrafts,
          billDiscountPaise: billDisc,
          initialPaymentPaise: paidNow,
          paymentMode: _mode,
          notes: _notesCtrl.text,
        ),
      );

      if (sharePdf) {
        final detail = await billing.getBillDetail(result.billId);
        if (detail != null) {
          final bytes = await BillPdfBuilder.buildInvoice(
            bill: detail.bill,
            customer: detail.customer,
            items: detail.items,
            settings: settings,
          );
          await Printing.sharePdf(
            bytes: bytes,
            filename: '${detail.bill.billNo}.pdf',
          );
        }
      }

      if (!mounted) return;
      final billId = result.billId;
      final billNo = result.billNo;
      setState(() {
        _customerId = null;
        _billDiscountCtrl.text = '0';
        _paidNowCtrl.text = '0';
        _notesCtrl.clear();
        for (final l in _lines) {
          l.dispose();
        }
        _lines.clear();
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Saved $billNo (Total: ${Money(preview.totalPaise).format()})',
          ),
        ),
      );
      unawaited(context.push('/more/bills/$billId'));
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
    final products =
        ref.watch(activeProductsProvider).asData?.value ?? const [];
    final settings =
        ref.watch(businessSettingsProvider).asData?.value ??
        const BusinessSettings();

    final effectiveDue =
        _dueDate ?? _billDate.add(Duration(days: settings.defaultDueDays));

    BillTotals? preview;
    String? calcError;
    if (_lines.isNotEmpty) {
      try {
        final inputs = _lines.map((l) {
          return BillLineInput(
            productId: l.product.id,
            productName: l.product.name,
            unit: l.product.unit,
            qtyMilli: Qty.parse(l.qtyCtrl.text).milli,
            ratePaise: Money.parse(l.rateCtrl.text).paise,
            costPaiseSnapshot: l.product.purchasePricePaise,
            discountPaise: Money.parse(
              l.discCtrl.text.isEmpty ? '0' : l.discCtrl.text,
            ).paise,
            taxBp: l.product.gstRateBp,
          );
        }).toList();
        preview = BillCalculator.calculate(
          inputs,
          gstEnabled: settings.gstEnabled,
          billDiscountPaise: Money.parse(
            _billDiscountCtrl.text.isEmpty ? '0' : _billDiscountCtrl.text,
          ).paise,
          roundOff: settings.roundOff,
        );
      } catch (e) {
        calcError = e is AppException ? e.userMessage : e.toString();
      }
    }

    final selectedCustomer = customers
        .where((c) => c.customer.id == _customerId)
        .firstOrNull;
    final exceedsCredit =
        selectedCustomer != null &&
        selectedCustomer.customer.creditLimitPaise > 0 &&
        preview != null &&
        (selectedCustomer.balancePaise + preview.totalPaise) >
            selectedCustomer.customer.creditLimitPaise;

    final matches = _search.trim().isEmpty
        ? const <Product>[]
        : products
              .where(
                (p) =>
                    p.name.toLowerCase().contains(_search.toLowerCase()) ||
                    (p.brand ?? '').toLowerCase().contains(
                      _search.toLowerCase(),
                    ),
              )
              .take(8)
              .toList();

    return Scaffold(
      appBar: AppBar(title: Text(l10n.navNewBill)),
      body: ListView(
        padding: const EdgeInsets.all(AppTheme.space12),
        children: [
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<int>(
                  initialValue: _customerId,
                  decoration: const InputDecoration(labelText: 'Customer *'),
                  items: customers
                      .map(
                        (c) => DropdownMenuItem(
                          value: c.customer.id,
                          child: Text(
                            c.customer.shopName?.isNotEmpty == true
                                ? '${c.customer.shopName} (${c.customer.name})'
                                : c.customer.name,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (v) => setState(() => _customerId = v),
                ),
              ),
              const SizedBox(width: AppTheme.space8),
              IconButton.filledTonal(
                onPressed: () => showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => const CustomerFormSheet(),
                ),
                icon: const Icon(Icons.person_add),
                tooltip: l10n.addCustomer,
              ),
            ],
          ),
          const SizedBox(height: AppTheme.space8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final d = await showDatePicker(
                      context: context,
                      initialDate: _billDate,
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2035),
                    );
                    if (d != null) setState(() => _billDate = d);
                  },
                  icon: const Icon(Icons.calendar_today, size: 16),
                  label: Text('Date: ${AppDates.formatDisplay(_billDate)}'),
                ),
              ),
              const SizedBox(width: AppTheme.space8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final d = await showDatePicker(
                      context: context,
                      initialDate: effectiveDue,
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2035),
                    );
                    if (d != null) setState(() => _dueDate = d);
                  },
                  icon: const Icon(Icons.event, size: 16),
                  label: Text('Due: ${AppDates.formatDisplay(effectiveDue)}'),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppTheme.space12),
          TextField(
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: l10n.searchProductsHint,
            ),
            onChanged: (v) => setState(() => _search = v),
          ),
          if (matches.isNotEmpty)
            Card(
              margin: const EdgeInsets.only(top: AppTheme.space8),
              child: Column(
                children: matches
                    .map(
                      (p) => ListTile(
                        title: Text(p.name),
                        subtitle: Text(
                          '${Qty(p.stockMilli).format(unit: p.unit)} avail',
                        ),
                        trailing: Text(
                          Money(p.sellingPricePaise).format(),
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        onTap: () => _addProduct(p),
                      ),
                    )
                    .toList(),
              ),
            ),
          const SizedBox(height: AppTheme.space12),
          ...List.generate(_lines.length, (i) {
            final l = _lines[i];
            final qtyVal = Qty.tryParse(l.qtyCtrl.text)?.milli ?? 0;
            final rateVal = Money.tryParse(l.rateCtrl.text)?.paise ?? 0;
            final discVal =
                Money.tryParse(l.discCtrl.text.isEmpty ? '0' : l.discCtrl.text)
                    ?.paise ??
                0;
            final lineAmt = mulRound(qtyVal, rateVal) - discVal;
            return Card(
              margin: const EdgeInsets.only(bottom: AppTheme.space8),
              child: Padding(
                padding: const EdgeInsets.all(AppTheme.space12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            l.product.name,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                        Text(
                          Money(lineAmt).format(),
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => _removeLine(i),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: l.qtyCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: InputDecoration(
                              labelText: 'Qty (${l.product.unit})',
                            ),
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                        const SizedBox(width: AppTheme.space8),
                        Expanded(
                          child: TextField(
                            controller: l.rateCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Rate ₹',
                            ),
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                        const SizedBox(width: AppTheme.space8),
                        Expanded(
                          child: TextField(
                            controller: l.discCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Disc ₹',
                            ),
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),
          if (_lines.isNotEmpty) ...[
            const SizedBox(height: AppTheme.space8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _billDiscountCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Bill Discount ₹',
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: AppTheme.space8),
                Expanded(
                  child: TextField(
                    controller: _paidNowCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(labelText: 'Paid now ₹'),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: AppTheme.space8),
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
              ],
            ),
            const SizedBox(height: AppTheme.space8),
            TextField(
              controller: _notesCtrl,
              decoration: const InputDecoration(labelText: 'Notes (optional)'),
            ),
            const SizedBox(height: AppTheme.space12),
            if (calcError != null)
              Text(calcError, style: const TextStyle(color: AppTheme.danger)),
            if (exceedsCredit)
              Card(
                color: const Color(0xFFFFF8E1),
                child: Padding(
                  padding: const EdgeInsets.all(AppTheme.space12),
                  child: Text(
                    'Note: Customer balance + this bill exceeds credit limit (${Money(selectedCustomer.customer.creditLimitPaise).format()}).',
                  ),
                ),
              ),
            if (preview != null)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppTheme.space16),
                  child: Column(
                    children: [
                      _summaryRow(
                        l10n.subtotal,
                        Money(preview.subtotalPaise).format(),
                      ),
                      if (preview.billDiscountPaise > 0)
                        _summaryRow(
                          l10n.discount,
                          '-${Money(preview.billDiscountPaise).format()}',
                        ),
                      if (settings.gstEnabled)
                        _summaryRow(l10n.gst, Money(preview.taxPaise).format()),
                      if (preview.roundOffPaise != 0)
                        _summaryRow(
                          l10n.roundOff,
                          Money(preview.roundOffPaise)
                              .format(showDecimals: true),
                        ),
                      const Divider(),
                      _summaryRow(
                        l10n.total,
                        Money(preview.totalPaise).format(),
                        bold: true,
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: AppTheme.space12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _saving ? null : () => _save(sharePdf: false),
                    icon: const Icon(Icons.save_outlined),
                    label: Text(l10n.saveBill),
                  ),
                ),
                const SizedBox(width: AppTheme.space8),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _saving ? null : () => _save(sharePdf: true),
                    icon: const Icon(Icons.share),
                    label: Text(l10n.saveAndShare),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _summaryRow(String label, String value, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
              fontSize: bold ? 18 : 15,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontWeight: bold ? FontWeight.w700 : FontWeight.w600,
              fontSize: bold ? 20 : 15,
            ),
          ),
        ],
      ),
    );
  }
}
