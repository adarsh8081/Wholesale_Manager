import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/app_database.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/money.dart';
import '../../../l10n/app_localizations.dart';
import '../data/customer_repository.dart';

class CustomerFormSheet extends ConsumerStatefulWidget {
  const CustomerFormSheet({super.key, this.existing});

  final Customer? existing;

  @override
  ConsumerState<CustomerFormSheet> createState() => _CustomerFormSheetState();
}

class _CustomerFormSheetState extends ConsumerState<CustomerFormSheet> {
  late final TextEditingController _name;
  late final TextEditingController _shop;
  late final TextEditingController _phone;
  late final TextEditingController _area;
  late final TextEditingController _address;
  late final TextEditingController _gstin;
  late final TextEditingController _creditLimit;
  late final TextEditingController _opening;
  late final TextEditingController _notes;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final c = widget.existing;
    _name = TextEditingController(text: c?.name ?? '');
    _shop = TextEditingController(text: c?.shopName ?? '');
    _phone = TextEditingController(text: c?.phone ?? '');
    _area = TextEditingController(text: c?.area ?? '');
    _address = TextEditingController(text: c?.address ?? '');
    _gstin = TextEditingController(text: c?.gstin ?? '');
    _creditLimit = TextEditingController(
      text: c != null ? Money(c.creditLimitPaise).toPlainString() : '0',
    );
    _opening = TextEditingController(
      text: c != null ? Money(c.openingBalancePaise).toPlainString() : '0',
    );
    _notes = TextEditingController(text: c?.notes ?? '');
  }

  @override
  void dispose() {
    for (final c in [
      _name,
      _shop,
      _phone,
      _area,
      _address,
      _gstin,
      _creditLimit,
      _opening,
      _notes,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final draft = CustomerDraft(
        name: _name.text,
        shopName: _shop.text,
        phone: _phone.text,
        area: _area.text,
        address: _address.text,
        gstin: _gstin.text,
        creditLimitPaise: Money.parse(
          _creditLimit.text.isEmpty ? '0' : _creditLimit.text,
        ).paise,
        openingBalancePaise: Money.parse(
          _opening.text.isEmpty ? '0' : _opening.text,
        ).paise,
        notes: _notes.text,
      );
      final repo = ref.read(customerRepositoryProvider);
      if (widget.existing == null) {
        await repo.addCustomer(draft);
      } else {
        await repo.updateCustomer(widget.existing!.id, draft);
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
              widget.existing == null ? l10n.addCustomer : l10n.editCustomer,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: AppTheme.space12),
            TextField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'Customer name *'),
            ),
            const SizedBox(height: AppTheme.space8),
            TextField(
              controller: _shop,
              decoration: const InputDecoration(labelText: 'Shop name'),
            ),
            const SizedBox(height: AppTheme.space8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _phone,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Phone (10 digits)',
                    ),
                  ),
                ),
                const SizedBox(width: AppTheme.space8),
                Expanded(
                  child: TextField(
                    controller: _area,
                    decoration: const InputDecoration(labelText: 'Area'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppTheme.space8),
            TextField(
              controller: _address,
              decoration: const InputDecoration(labelText: 'Address'),
            ),
            const SizedBox(height: AppTheme.space8),
            TextField(
              controller: _gstin,
              decoration: const InputDecoration(labelText: 'GSTIN (optional)'),
            ),
            const SizedBox(height: AppTheme.space8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _creditLimit,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Credit limit ₹',
                    ),
                  ),
                ),
                const SizedBox(width: AppTheme.space8),
                Expanded(
                  child: TextField(
                    controller: _opening,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Opening balance ₹',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppTheme.space8),
            TextField(
              controller: _notes,
              decoration: const InputDecoration(labelText: 'Notes'),
            ),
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
