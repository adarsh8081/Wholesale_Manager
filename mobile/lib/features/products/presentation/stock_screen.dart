import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/db/app_database.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/money.dart';
import '../../../core/utils/qty.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../l10n/app_localizations.dart';
import '../data/product_repository.dart';
import 'product_form_sheet.dart';

class StockScreen extends ConsumerStatefulWidget {
  const StockScreen({super.key});

  @override
  ConsumerState<StockScreen> createState() => _StockScreenState();
}

class _StockScreenState extends ConsumerState<StockScreen> {
  String _search = '';
  String _category = 'ALL';
  bool _lowOnly = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final productsAsync = ref.watch(activeProductsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.navStock),
        actions: [
          IconButton(
            icon: const Icon(Icons.qr_code_scanner),
            tooltip: 'Scan Product / Barcode',
            onPressed: () => context.push('/scan?tab=2'),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          builder: (_) => const ProductFormSheet(),
        ),
        icon: const Icon(Icons.add),
        label: Text(l10n.addProduct),
      ),
      body: productsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text(e.toString())),
        data: (allProducts) {
          final categories = <String>{
            'ALL',
            ...allProducts
                .map((p) => p.category ?? '')
                .where((c) => c.trim().isNotEmpty),
          };
          if (!categories.contains(_category)) {
            _category = 'ALL';
          }

          final filtered = allProducts.where((p) {
            final q = _search.toLowerCase();
            final matchesSearch =
                q.isEmpty ||
                p.name.toLowerCase().contains(q) ||
                (p.brand ?? '').toLowerCase().contains(q) ||
                (p.barcode ?? '').toLowerCase().contains(q);
            final matchesCat =
                _category == 'ALL' || (p.category ?? '') == _category;
            final matchesLow = !_lowOnly || p.stockMilli <= p.reorderLevelMilli;
            return matchesSearch && matchesCat && matchesLow;
          }).toList();

          final lowCount = allProducts
              .where((p) => p.stockMilli <= p.reorderLevelMilli)
              .length;
          final stockValuation = allProducts.fold<int>(
            0,
            (sum, p) =>
                sum +
                (p.stockMilli > 0
                    ? mulRound(p.stockMilli, p.purchasePricePaise)
                    : 0),
          );

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppTheme.space12,
                  AppTheme.space8,
                  AppTheme.space12,
                  AppTheme.space8,
                ),
                child: Row(
                  children: [
                    _StockSummaryChip(
                      label: '${allProducts.length} SKUs',
                      icon: Icons.inventory_2_outlined,
                      color: AppTheme.primary,
                    ),
                    const SizedBox(width: AppTheme.space8),
                    _StockSummaryChip(
                      label: '$lowCount Low',
                      icon: Icons.warning_amber_rounded,
                      color: lowCount > 0 ? AppTheme.danger : AppTheme.success,
                    ),
                    const SizedBox(width: AppTheme.space8),
                    Expanded(
                      child: _StockSummaryChip(
                        label: Money(stockValuation).format(),
                        icon: Icons.currency_rupee,
                        color: const Color(0xFF0284C7),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppTheme.space12,
                ),
                child: Column(
                  children: [
                    TextField(
                      decoration: InputDecoration(
                        prefixIcon: const Icon(Icons.search),
                        hintText: l10n.searchProductsHint,
                      ),
                      onChanged: (v) => setState(() => _search = v),
                    ),
                    const SizedBox(height: AppTheme.space8),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            initialValue: _category,
                            decoration: const InputDecoration(
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                            ),
                            items: categories
                                .map(
                                  (c) => DropdownMenuItem(
                                    value: c,
                                    child: Text(
                                      c == 'ALL' ? 'All categories' : c,
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) =>
                                setState(() => _category = v ?? 'ALL'),
                          ),
                        ),
                        const SizedBox(width: AppTheme.space8),
                        FilterChip(
                          label: Text(l10n.lowStockFilter),
                          selected: _lowOnly,
                          onSelected: (v) => setState(() => _lowOnly = v),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppTheme.space8),
              Expanded(
                child: filtered.isEmpty
                    ? EmptyStateWidget(
                        icon: Icons.inventory_2_outlined,
                        title: l10n.emptyStockTitle,
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(
                          AppTheme.space12,
                          0,
                          AppTheme.space12,
                          88,
                        ),
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: AppTheme.space8),
                        itemBuilder: (context, index) {
                          final p = filtered[index];
                          return _ProductTile(product: p);
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _StockSummaryChip extends StatelessWidget {
  const _StockSummaryChip({
    required this.label,
    required this.icon,
    required this.color,
  });

  final String label;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProductTile extends StatelessWidget {
  const _ProductTile({required this.product});

  final Product product;

  @override
  Widget build(BuildContext context) {
    final isLow = product.stockMilli <= product.reorderLevelMilli;
    final hasPhoto =
        product.imagePath != null && File(product.imagePath!).existsSync();

    return Card(
      child: ListTile(
        onTap: () => context.push('/stock/${product.id}'),
        leading: hasPhoto
            ? ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.file(
                  File(product.imagePath!),
                  width: 46,
                  height: 46,
                  fit: BoxFit.cover,
                ),
              )
            : Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: isLow
                      ? const Color(0xFFFFF3E0)
                      : const Color(0xFFE7F3EC),
                  borderRadius: BorderRadius.circular(10),
                ),
                alignment: Alignment.center,
                child: Text(
                  product.name.substring(0, 1).toUpperCase(),
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 18,
                    color: isLow ? const Color(0xFF8D6E00) : AppTheme.primary,
                  ),
                ),
              ),
        title: Text(
          product.name,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          '${product.brand?.isNotEmpty == true ? '${product.brand} · ' : ''}'
          'Stock: ${Qty(product.stockMilli).format(unit: product.unit)}',
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              Money(product.sellingPricePaise).format(),
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
            if (isLow)
              Container(
                margin: const EdgeInsets.only(top: 4),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFECB3),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Text(
                  'LOW',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF8D6E00),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
