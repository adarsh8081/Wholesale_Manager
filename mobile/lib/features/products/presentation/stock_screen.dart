import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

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
      appBar: AppBar(title: Text(l10n.navStock)),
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
                (p.brand ?? '').toLowerCase().contains(q);
            final matchesCat =
                _category == 'ALL' || (p.category ?? '') == _category;
            final matchesLow = !_lowOnly || p.stockMilli <= p.reorderLevelMilli;
            return matchesSearch && matchesCat && matchesLow;
          }).toList();

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(AppTheme.space12),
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

class _ProductTile extends StatelessWidget {
  const _ProductTile({required this.product});

  final Product product;

  @override
  Widget build(BuildContext context) {
    final isLow = product.stockMilli <= product.reorderLevelMilli;
    return Card(
      child: ListTile(
        onTap: () => context.push('/stock/${product.id}'),
        title: Text(
          product.name,
          style: const TextStyle(fontWeight: FontWeight.w600),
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
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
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
                    fontSize: 11,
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
