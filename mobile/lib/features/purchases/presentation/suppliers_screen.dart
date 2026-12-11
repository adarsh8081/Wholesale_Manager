import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/app_database.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../l10n/app_localizations.dart';
import '../data/purchase_service.dart';

class SuppliersScreen extends ConsumerWidget {
  const SuppliersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final suppliersAsync = ref.watch(suppliersListProvider);
    final purchases =
        ref.watch(purchasesListProvider).asData?.value ?? const [];

    return Scaffold(
      appBar: AppBar(title: Text(l10n.suppliers)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showSupplierForm(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Add Supplier'),
      ),
      body: suppliersAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text(e.toString())),
        data: (suppliers) {
          if (suppliers.isEmpty) {
            return EmptyStateWidget(
              icon: Icons.local_shipping_outlined,
              title: l10n.emptySuppliersTitle,
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(
              AppTheme.space12,
              AppTheme.space12,
              AppTheme.space12,
              88,
            ),
            itemCount: suppliers.length,
            separatorBuilder: (_, _) => const SizedBox(height: AppTheme.space8),
            itemBuilder: (context, index) {
              final s = suppliers[index];
              final payable =
                  s.openingPayablePaise +
                  purchases
                      .where(
                        (p) => p.supplierId == s.id && p.status != 'CANCELLED',
                      )
                      .fold<int>(
                        0,
                        (acc, p) => acc + p.totalPaise - p.paidPaise,
                      );
              return Card(
                child: ListTile(
                  title: Text(
                    s.name,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text('${s.phone ?? ''} ${s.address ?? ''}'.trim()),
                  trailing: Text(
                    Money(payable).format(),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  onTap: () => _showSupplierForm(context, ref, existing: s),
                ),
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _showSupplierForm(
    BuildContext context,
    WidgetRef ref, {
    Supplier? existing,
  }) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final phoneCtrl = TextEditingController(text: existing?.phone ?? '');
    final addrCtrl = TextEditingController(text: existing?.address ?? '');
    final gstCtrl = TextEditingController(text: existing?.gstin ?? '');
    final openCtrl = TextEditingController(
      text: existing != null
          ? Money(existing.openingPayablePaise).toPlainString()
          : '0',
    );

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          AppTheme.space16,
          AppTheme.space16,
          AppTheme.space16,
          MediaQuery.viewInsetsOf(ctx).bottom + AppTheme.space16,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                existing == null ? 'Add Supplier' : 'Edit Supplier',
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
              const SizedBox(height: AppTheme.space12),
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Supplier name *'),
              ),
              const SizedBox(height: AppTheme.space8),
              TextField(
                controller: phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Phone'),
              ),
              const SizedBox(height: AppTheme.space8),
              TextField(
                controller: addrCtrl,
                decoration: const InputDecoration(labelText: 'Address'),
              ),
              const SizedBox(height: AppTheme.space8),
              TextField(
                controller: gstCtrl,
                decoration: const InputDecoration(labelText: 'GSTIN'),
              ),
              const SizedBox(height: AppTheme.space8),
              TextField(
                controller: openCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Opening payable ₹',
                ),
              ),
              const SizedBox(height: AppTheme.space16),
              FilledButton(
                onPressed: () async {
                  try {
                    await ref
                        .read(purchaseServiceProvider)
                        .upsertSupplier(
                          SupplierDraft(
                            name: nameCtrl.text,
                            phone: phoneCtrl.text,
                            address: addrCtrl.text,
                            gstin: gstCtrl.text,
                            openingPayablePaise: Money.parse(
                              openCtrl.text.isEmpty ? '0' : openCtrl.text,
                            ).paise,
                          ),
                          id: existing?.id,
                        );
                    if (ctx.mounted) Navigator.pop(ctx);
                  } catch (e) {
                    if (ctx.mounted) showErrorSnackBar(ctx, e);
                  }
                },
                child: const Text('Save'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
