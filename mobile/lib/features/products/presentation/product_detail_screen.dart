import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/db/app_database.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/money.dart';
import '../../../core/utils/qty.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../l10n/app_localizations.dart';
import '../data/product_repository.dart';
import 'product_form_sheet.dart';

class ProductDetailScreen extends ConsumerWidget {
  const ProductDetailScreen({super.key, required this.productId});

  final int productId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final repo = ref.watch(productRepositoryProvider);

    return StreamBuilder<Product?>(
      stream: repo.watchProduct(productId),
      builder: (context, snapshot) {
        final product = snapshot.data;
        if (product == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const Center(child: CircularProgressIndicator()),
          );
        }
        return Scaffold(
          appBar: AppBar(
            title: Text(product.name),
            actions: [
              IconButton(
                icon: const Icon(Icons.edit_outlined),
                tooltip: l10n.editProduct,
                onPressed: () => showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => ProductFormSheet(existing: product),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.archive_outlined),
                tooltip: l10n.delete,
                onPressed: () async {
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: Text(l10n.delete),
                      content: Text(
                        'Deactivate ${product.name}? Past bills stay intact.',
                      ),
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
                    await repo.deactivateProduct(product.id);
                    if (context.mounted) context.pop();
                  }
                },
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(AppTheme.space16),
            children: [
              if (product.imagePath != null &&
                  File(product.imagePath!).existsSync()) ...[
                GestureDetector(
                  onTap: () => showPhotoViewer(
                    context,
                    File(product.imagePath!),
                    title: product.name,
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(AppTheme.radius),
                    child: Image.file(
                      File(product.imagePath!),
                      height: 180,
                      width: double.infinity,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                const SizedBox(height: AppTheme.space12),
              ],
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppTheme.space16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        Qty(product.stockMilli).format(unit: product.unit),
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      if (product.barcode != null &&
                          product.barcode!.isNotEmpty) ...[
                        const SizedBox(height: AppTheme.space4),
                        Chip(
                          avatar: const Icon(Icons.qr_code, size: 16),
                          label: Text(product.barcode!),
                        ),
                      ],
                      const SizedBox(height: AppTheme.space8),
                      Text(
                        'Purchase: ${Money(product.purchasePricePaise).format()} · '
                        'Selling: ${Money(product.sellingPricePaise).format()} · '
                        'MRP: ${Money(product.mrpPaise).format()}',
                      ),
                      const SizedBox(height: AppTheme.space12),
                      FilledButton.icon(
                        onPressed: () =>
                            _showAdjustSheet(context, ref, product),
                        icon: const Icon(Icons.swap_vert),
                        label: Text(l10n.adjustStock),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppTheme.space16),
              Text(
                'Stock Movement History',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: AppTheme.space8),
              StreamBuilder<List<StockMovement>>(
                stream: repo.watchMovements(productId),
                builder: (context, movSnap) {
                  final moves = movSnap.data ?? const [];
                  if (moves.isEmpty) {
                    return const Card(
                      child: Padding(
                        padding: EdgeInsets.all(AppTheme.space16),
                        child: Text('No stock movements yet'),
                      ),
                    );
                  }
                  return Column(
                    children: moves
                        .map(
                          (m) => Card(
                            margin: const EdgeInsets.only(
                              bottom: AppTheme.space8,
                            ),
                            child: ListTile(
                              title: Text(m.type),
                              subtitle: Text(
                                '${AppDates.formatDisplayEpoch(m.createdAt)}'
                                '${m.reason?.isNotEmpty == true ? ' · ${m.reason}' : ''}',
                              ),
                              trailing: Text(
                                '${m.qtyDeltaMilli > 0 ? '+' : ''}${Qty(m.qtyDeltaMilli).format(unit: product.unit)}',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: m.qtyDeltaMilli >= 0
                                      ? AppTheme.success
                                      : AppTheme.danger,
                                ),
                              ),
                            ),
                          ),
                        )
                        .toList(),
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _showAdjustSheet(
    BuildContext context,
    WidgetRef ref,
    Product product,
  ) async {
    final qtyCtrl = TextEditingController();
    var reason = 'Damage';

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => Padding(
          padding: EdgeInsets.fromLTRB(
            AppTheme.space16,
            AppTheme.space16,
            AppTheme.space16,
            MediaQuery.viewInsetsOf(ctx).bottom + AppTheme.space16,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Adjust Stock · ${product.name}',
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
              const SizedBox(height: AppTheme.space12),
              TextField(
                controller: qtyCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                  signed: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Quantity change (e.g. -2.5 or 5)',
                ),
              ),
              const SizedBox(height: AppTheme.space8),
              DropdownButtonFormField<String>(
                initialValue: reason,
                decoration: const InputDecoration(labelText: 'Reason'),
                items: const ['Damage', 'Correction', 'Return', 'Other']
                    .map((r) => DropdownMenuItem(value: r, child: Text(r)))
                    .toList(),
                onChanged: (v) => setState(() => reason = v ?? 'Damage'),
              ),
              const SizedBox(height: AppTheme.space16),
              FilledButton(
                onPressed: () async {
                  try {
                    final delta = Qty.parse(
                      qtyCtrl.text,
                      allowNegative: true,
                    ).milli;
                    await ref
                        .read(productRepositoryProvider)
                        .adjustStock(
                          productId: product.id,
                          qtyDeltaMilli: delta,
                          reason: reason,
                        );
                    if (ctx.mounted) Navigator.pop(ctx);
                  } catch (e) {
                    if (ctx.mounted) showErrorSnackBar(ctx, e);
                  }
                },
                child: const Text('Save Adjustment'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
