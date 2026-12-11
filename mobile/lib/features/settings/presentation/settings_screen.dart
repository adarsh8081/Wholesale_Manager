import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../l10n/app_localizations.dart';
import '../data/settings_repository.dart';
import '../domain/app_settings_model.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final _nameCtrl = TextEditingController();
  final _addrCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _gstinCtrl = TextEditingController();
  final _prefixCtrl = TextEditingController();
  final _dueDaysCtrl = TextEditingController();
  final _notifyTimeCtrl = TextEditingController();
  bool _loaded = false;
  late BusinessSettings _draft;

  @override
  void dispose() {
    for (final c in [
      _nameCtrl,
      _addrCtrl,
      _phoneCtrl,
      _gstinCtrl,
      _prefixCtrl,
      _dueDaysCtrl,
      _notifyTimeCtrl,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  void _syncFrom(BusinessSettings s) {
    if (_loaded) return;
    _loaded = true;
    _draft = s;
    _nameCtrl.text = s.businessName;
    _addrCtrl.text = s.businessAddress;
    _phoneCtrl.text = s.businessPhone;
    _gstinCtrl.text = s.gstin;
    _prefixCtrl.text = s.billPrefix;
    _dueDaysCtrl.text = s.defaultDueDays.toString();
    _notifyTimeCtrl.text = s.notifyTime;
  }

  Future<void> _save() async {
    final next = _draft.copyWith(
      businessName: _nameCtrl.text.trim().isEmpty
          ? 'Wholesale Manager'
          : _nameCtrl.text.trim(),
      businessAddress: _addrCtrl.text.trim(),
      businessPhone: _phoneCtrl.text.trim(),
      gstin: _gstinCtrl.text.trim().toUpperCase(),
      billPrefix: _prefixCtrl.text.trim().isEmpty
          ? 'INV'
          : _prefixCtrl.text.trim(),
      defaultDueDays: int.tryParse(_dueDaysCtrl.text.trim()) ?? 7,
      notifyTime: _notifyTimeCtrl.text.trim().isEmpty
          ? '09:00'
          : _notifyTimeCtrl.text.trim(),
    );
    await ref.read(settingsRepositoryProvider).saveSettings(next);
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Settings saved')));
    }
  }

  Future<void> _configurePin() async {
    final pinCtrl = TextEditingController();
    final pin = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Set 4-digit PIN'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'If you forget your PIN, you will need to restore from a backup.',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: pinCtrl,
              keyboardType: TextInputType.number,
              maxLength: 4,
              obscureText: true,
              decoration: const InputDecoration(labelText: '4-digit PIN'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final text = pinCtrl.text.trim();
              if (!RegExp(r'^\d{4}$').hasMatch(text)) return;
              Navigator.pop(ctx, text);
            },
            child: const Text('Save PIN'),
          ),
        ],
      ),
    );
    if (pin != null) {
      await ref.read(settingsRepositoryProvider).setPin(pin);
      if (mounted) {
        setState(() => _loaded = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final settingsAsync = ref.watch(businessSettingsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.settings),
        actions: [TextButton(onPressed: _save, child: Text(l10n.save))],
      ),
      body: settingsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text(e.toString())),
        data: (s) {
          _syncFrom(s);
          return ListView(
            padding: const EdgeInsets.all(AppTheme.space16),
            children: [
              Text(
                'Business Profile',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: AppTheme.space8),
              TextField(
                controller: _nameCtrl,
                decoration: const InputDecoration(labelText: 'Business name'),
              ),
              const SizedBox(height: AppTheme.space8),
              TextField(
                controller: _addrCtrl,
                decoration: const InputDecoration(labelText: 'Address'),
              ),
              const SizedBox(height: AppTheme.space8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _phoneCtrl,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(labelText: 'Phone'),
                    ),
                  ),
                  const SizedBox(width: AppTheme.space8),
                  Expanded(
                    child: TextField(
                      controller: _gstinCtrl,
                      decoration: const InputDecoration(labelText: 'GSTIN'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppTheme.space8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _prefixCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Bill prefix',
                      ),
                    ),
                  ),
                  const SizedBox(width: AppTheme.space8),
                  Expanded(
                    child: TextField(
                      controller: _dueDaysCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Default due days',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppTheme.space16),
              Text(
                'Billing & Display',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              SwitchListTile(
                title: const Text('GST billing enabled'),
                value: _draft.gstEnabled,
                onChanged: (v) =>
                    setState(() => _draft = _draft.copyWith(gstEnabled: v)),
              ),
              SwitchListTile(
                title: const Text('Round total to nearest ₹1'),
                value: _draft.roundOff,
                onChanged: (v) =>
                    setState(() => _draft = _draft.copyWith(roundOff: v)),
              ),
              SwitchListTile(
                title: const Text('Allow negative stock (with warning)'),
                value: _draft.allowNegativeStock,
                onChanged: (v) => setState(
                  () => _draft = _draft.copyWith(allowNegativeStock: v),
                ),
              ),
              ListTile(
                title: const Text('PDF Paper Size'),
                trailing: SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'A4', label: Text('A4')),
                    ButtonSegment(value: 'A5', label: Text('A5')),
                  ],
                  selected: {_draft.pdfPaperSize},
                  onSelectionChanged: (sel) => setState(
                    () => _draft = _draft.copyWith(pdfPaperSize: sel.first),
                  ),
                ),
              ),
              ListTile(
                title: Text(l10n.language),
                trailing: SegmentedButton<String>(
                  segments: [
                    ButtonSegment(value: 'en', label: Text(l10n.english)),
                    ButtonSegment(value: 'hi', label: Text(l10n.hindi)),
                  ],
                  selected: {_draft.language},
                  onSelectionChanged: (sel) async {
                    final lang = sel.first;
                    setState(() => _draft = _draft.copyWith(language: lang));
                    await ref
                        .read(settingsRepositoryProvider)
                        .updateKey('language', lang);
                  },
                ),
              ),
              const Divider(height: 24),
              Text(
                'Security & Alerts',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: AppTheme.space8),
              TextField(
                controller: _notifyTimeCtrl,
                decoration: const InputDecoration(
                  labelText: 'Daily alert time (HH:mm)',
                ),
              ),
              const SizedBox(height: AppTheme.space8),
              ListTile(
                title: const Text('App PIN Lock'),
                subtitle: Text(s.hasPin ? '4-digit PIN enabled' : 'Disabled'),
                trailing: s.hasPin
                    ? TextButton(
                        onPressed: () async {
                          await ref.read(settingsRepositoryProvider).clearPin();
                          if (mounted) setState(() => _loaded = false);
                        },
                        child: const Text('Disable'),
                      )
                    : FilledButton(
                        onPressed: _configurePin,
                        child: const Text('Set PIN'),
                      ),
              ),
              const SizedBox(height: AppTheme.space16),
              FilledButton(onPressed: _save, child: Text(l10n.save)),
            ],
          );
        },
      ),
    );
  }
}
