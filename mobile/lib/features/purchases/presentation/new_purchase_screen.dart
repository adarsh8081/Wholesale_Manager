import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/db/app_database.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/money.dart';
import '../../../core/utils/qty.dart';
import '../../products/data/product_repository.dart';
import '../data/purchase_service.dart';

class _DraftPurchaseLine {
  _DraftPurchaseLine({
    required this.product,
    required this.qtyCtrl,
    required this.costCtrl,
  });

  final Product product;
  final TextEditingController qtyCtrl;
  final TextEditingController costCtrl;

  void dispose() {
    qtyCtrl.dispose();
    costCtrl.dispose();
  }
}

class NewPurchaseScreen extends ConsumerStatefulWidget {
  const NewPurchaseScreen({super.key});

  @override
  ConsumerState<NewPurchaseScreen> createState() => _NewPurchaseScreenState();
}

class _NewPurchaseScreenState extends ConsumerState<NewPurchaseScreen> {
  int? _supplierId;
  DateTime _date = DateTime.now();
  String _search = '';
  final _invoiceCtrl = TextEditingController();
  final _paidCtrl = TextEditingController(text: '0');
  final List<_DraftPurchaseLine> _lines = [];
  bool _saving = false;

  @override
  void dispose() {
    _invoiceCtrl.dispose();
    _paidCtrl.dispose();
    for (final l in _lines) {
      l.dispose();
    }
    super.dispose();
  }

  void _addProduct(Product p) {
    _lines.add(
      _DraftPurchaseLine(
        product: p,
        qtyCtrl: TextEditingController(text: '1'),
        costCtrl: TextEditingController(
          text: Money(p.purchasePricePaise).toPlainString(),
        ),
      ),
    );
    setState(() => _search = '');
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final lineDrafts = _lines
          .map(
            (l) => PurchaseLineDraft(
              productId: l.product.id,
              qtyMilli: Qty.parse(l.qtyCtrl.text).milli,
              costPaise: Money.parse(l.costCtrl.text).paise,
            ),
          )
          .toList();
      await ref
          .read(purchaseServiceProvider)
          .createPurchase(
            supplierId: _supplierId,
            invoiceNo: _invoiceCtrl.text,
            purchaseDate: _date,
            paidPaise: Money.parse(
              _paidCtrl.text.isEmpty ? '0' : _paidCtrl.text,
            ).paise,
            lines: lineDrafts,
          );
      if (mounted) context.pop();
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final suppliers =
        ref.watch(suppliersListProvider).asData?.value ?? const [];
    final products =
        ref.watch(activeProductsProvider).asData?.value ?? const [];

    final matches = _search.trim().isEmpty
        ? const <Product>[]
        : products
              .where(
                (p) => p.name.toLowerCase().contains(_search.toLowerCase()),
              )
              .take(6)
              .toList();

    var total = 0;
    for (final l in _lines) {
      final q = Qty.tryParse(l.qtyCtrl.text)?.milli ?? 0;
      final c = Money.tryParse(l.costCtrl.text)?.paise ?? 0;
      total += mulRound(q, c);
    }

    return Scaffold(
      appBar: AppBar(title: const Text('New Purchase')),
      body: ListView(
        padding: const EdgeInsets.all(AppTheme.space12),
        children: [
          DropdownButtonFormField<int?>(
            initialValue: _supplierId,
            decoration: const InputDecoration(labelText: 'Supplier (optional)'),
            items: [
              const DropdownMenuItem<int?>(
                value: null,
                child: Text('Direct / Cash vendor'),
              ),
              ...suppliers.map(
                (s) => DropdownMenuItem<int?>(value: s.id, child: Text(s.name)),
              ),
            ],
            onChanged: (v) => setState(() => _supplierId = v),
          ),
          const SizedBox(height: AppTheme.space8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _invoiceCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Supplier invoice no',
                  ),
                ),
              ),
              const SizedBox(width: AppTheme.space8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final d = await showDatePicker(
                      context: context,
                      initialDate: _date,
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2035),
                    );
                    if (d != null) setState(() => _date = d);
                  },
                  icon: const Icon(Icons.calendar_today, size: 16),
                  label: Text(AppDates.formatDisplay(_date)),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppTheme.space12),
          TextField(
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Search product to restock',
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
                        trailing: Text(Money(p.purchasePricePaise).format()),
                        onTap: () => _addProduct(p),
                      ),
                    )
                    .toList(),
              ),
            ),
          const SizedBox(height: AppTheme.space12),
          ...List.generate(_lines.length, (i) {
            final l = _lines[i];
            return Card(
              margin: const EdgeInsets.only(bottom: AppTheme.space8),
              child: Padding(
                padding: const EdgeInsets.all(AppTheme.space12),
                child: Column(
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
                        IconButton(
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () {
                            l.dispose();
                            setState(() => _lines.removeAt(i));
                          },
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
                            controller: l.costCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Cost ₹',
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
            TextField(
              controller: _paidCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(labelText: 'Paid now ₹'),
            ),
            const SizedBox(height: AppTheme.space12),
            Card(
              child: ListTile(
                title: const Text('Total Purchase'),
                trailing: Text(
                  Money(total).format(),
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppTheme.space12),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: Text(_saving ? 'Saving...' : 'Save Purchase'),
            ),
          ],
        ],
      ),
    );
  }
}
