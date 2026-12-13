import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/db/app_database.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/money.dart';
import '../../../core/utils/qty.dart';
import '../../../l10n/app_localizations.dart';
import '../../settings/data/settings_repository.dart';
import '../../storage/data/local_vault_service.dart';
import '../data/product_repository.dart';

class ProductFormSheet extends ConsumerStatefulWidget {
  const ProductFormSheet({super.key, this.existing});

  final Product? existing;

  @override
  ConsumerState<ProductFormSheet> createState() => _ProductFormSheetState();
}

class _ProductFormSheetState extends ConsumerState<ProductFormSheet> {
  static const _units = ['kg', 'g', 'pkt', 'box', 'carton', 'litre', 'pcs'];

  late final TextEditingController _name;
  late final TextEditingController _brand;
  late final TextEditingController _category;
  late final TextEditingController _packSize;
  late final TextEditingController _purchase;
  late final TextEditingController _selling;
  late final TextEditingController _mrp;
  late final TextEditingController _reorder;
  late final TextEditingController _opening;
  late final TextEditingController _hsn;
  late final TextEditingController _gstPercent;
  late final TextEditingController _barcode;
  late String _unit;
  String? _imagePath;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final p = widget.existing;
    _name = TextEditingController(text: p?.name ?? '');
    _brand = TextEditingController(text: p?.brand ?? '');
    _category = TextEditingController(text: p?.category ?? '');
    _packSize = TextEditingController(
      text: p != null ? Qty(p.packSizeMilli).format() : '1',
    );
    _purchase = TextEditingController(
      text: p != null ? Money(p.purchasePricePaise).toPlainString() : '0',
    );
    _selling = TextEditingController(
      text: p != null ? Money(p.sellingPricePaise).toPlainString() : '0',
    );
    _mrp = TextEditingController(
      text: p != null ? Money(p.mrpPaise).toPlainString() : '0',
    );
    _reorder = TextEditingController(
      text: p != null ? Qty(p.reorderLevelMilli).format() : '0',
    );
    _opening = TextEditingController(text: '0');
    _hsn = TextEditingController(text: p?.hsn ?? '');
    _gstPercent = TextEditingController(
      text: p != null ? (p.gstRateBp / 100).toString() : '0',
    );
    _barcode = TextEditingController(text: p?.barcode ?? '');
    _imagePath = p?.imagePath;
    _unit = p != null && _units.contains(p.unit) ? p.unit : 'pkt';
  }

  @override
  void dispose() {
    for (final c in [
      _name,
      _brand,
      _category,
      _packSize,
      _purchase,
      _selling,
      _mrp,
      _reorder,
      _opening,
      _hsn,
      _gstPercent,
      _barcode,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickPhoto(ImageSource source) async {
    final picked = await ImagePicker().pickImage(
      source: source,
      imageQuality: 85,
      maxWidth: 1400,
    );
    if (picked == null) return;
    final saved = await ref
        .read(localVaultServiceProvider)
        .saveFile(
          source: File(picked.path),
          entityType: 'product',
          kind: 'image',
          entityId: widget.existing?.id,
          title: _name.text.trim().isEmpty
              ? 'Product Photo'
              : _name.text.trim(),
        );
    if (mounted) {
      ref.invalidate(mediaVaultStreamProvider);
      setState(() => _imagePath = saved.filePath);
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final gstPct = double.tryParse(_gstPercent.text.trim()) ?? 0;
      final draft = ProductDraft(
        name: _name.text,
        brand: _brand.text,
        category: _category.text,
        unit: _unit,
        packSizeMilli: Qty.parse(_packSize.text.isEmpty ? '1' : _packSize.text)
            .milli,
        hsn: _hsn.text,
        barcode: _barcode.text,
        imagePath: _imagePath,
        gstRateBp: (gstPct * 100).round(),
        purchasePricePaise: Money.parse(
          _purchase.text.isEmpty ? '0' : _purchase.text,
        ).paise,
        sellingPricePaise: Money.parse(
          _selling.text.isEmpty ? '0' : _selling.text,
        ).paise,
        mrpPaise: Money.parse(_mrp.text.isEmpty ? '0' : _mrp.text).paise,
        openingStockMilli: widget.existing == null
            ? Qty.parse(_opening.text.isEmpty ? '0' : _opening.text).milli
            : widget.existing!.stockMilli,
        reorderLevelMilli: Qty.parse(
          _reorder.text.isEmpty ? '0' : _reorder.text,
        ).milli,
      );
      final repo = ref.read(productRepositoryProvider);
      if (widget.existing == null) {
        await repo.addProduct(draft);
      } else {
        await repo.updateProduct(widget.existing!.id, draft);
      }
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
    final gstEnabled =
        ref.watch(businessSettingsProvider).asData?.value.gstEnabled ?? false;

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
              widget.existing == null ? l10n.addProduct : l10n.editProduct,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: AppTheme.space12),
            Row(
              children: [
                if (_imagePath != null && File(_imagePath!).existsSync())
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.file(
                      File(_imagePath!),
                      width: 64,
                      height: 64,
                      fit: BoxFit.cover,
                    ),
                  )
                else
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: const Color(0xFFE7F3EC),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.inventory_2_outlined,
                      color: AppTheme.primary,
                    ),
                  ),
                const SizedBox(width: AppTheme.space12),
                Expanded(
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () => _pickPhoto(ImageSource.camera),
                        icon: const Icon(Icons.camera_alt_outlined, size: 18),
                        label: const Text('Camera'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _pickPhoto(ImageSource.gallery),
                        icon: const Icon(Icons.photo_outlined, size: 18),
                        label: const Text('Gallery'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppTheme.space12),
            TextField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'Product name *'),
            ),
            const SizedBox(height: AppTheme.space8),
            TextField(
              controller: _barcode,
              decoration: const InputDecoration(
                labelText: 'Barcode / QR Code',
                prefixIcon: Icon(Icons.qr_code),
              ),
            ),
            const SizedBox(height: AppTheme.space8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _brand,
                    decoration: const InputDecoration(labelText: 'Brand'),
                  ),
                ),
                const SizedBox(width: AppTheme.space8),
                Expanded(
                  child: TextField(
                    controller: _category,
                    decoration: const InputDecoration(labelText: 'Category'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppTheme.space8),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _unit,
                    decoration: const InputDecoration(labelText: 'Unit'),
                    items: _units
                        .map((u) => DropdownMenuItem(value: u, child: Text(u)))
                        .toList(),
                    onChanged: (v) => setState(() => _unit = v ?? 'pkt'),
                  ),
                ),
                const SizedBox(width: AppTheme.space8),
                Expanded(
                  child: TextField(
                    controller: _packSize,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(labelText: 'Pack size'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppTheme.space8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _purchase,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(labelText: 'Purchase ₹'),
                  ),
                ),
                const SizedBox(width: AppTheme.space8),
                Expanded(
                  child: TextField(
                    controller: _selling,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(labelText: 'Selling ₹'),
                  ),
                ),
                const SizedBox(width: AppTheme.space8),
                Expanded(
                  child: TextField(
                    controller: _mrp,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(labelText: 'MRP ₹'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppTheme.space8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _reorder,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Reorder level',
                    ),
                  ),
                ),
                if (widget.existing == null) ...[
                  const SizedBox(width: AppTheme.space8),
                  Expanded(
                    child: TextField(
                      controller: _opening,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Opening stock',
                      ),
                    ),
                  ),
                ],
              ],
            ),
            if (gstEnabled) ...[
              const SizedBox(height: AppTheme.space8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _hsn,
                      decoration: const InputDecoration(labelText: 'HSN code'),
                    ),
                  ),
                  const SizedBox(width: AppTheme.space8),
                  Expanded(
                    child: TextField(
                      controller: _gstPercent,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(labelText: 'GST %'),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: AppTheme.space16),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: Text(_saving ? 'Saving...' : l10n.save),
            ),
          ],
        ),
      ),
    );
  }
}
