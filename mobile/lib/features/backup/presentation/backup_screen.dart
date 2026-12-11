import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/money.dart';
import '../../../core/utils/qty.dart';
import '../../../l10n/app_localizations.dart';
import '../../customers/data/customer_repository.dart';
import '../../products/data/product_repository.dart';
import '../../settings/data/settings_repository.dart';
import '../data/backup_service.dart';

class BackupScreen extends ConsumerStatefulWidget {
  const BackupScreen({super.key});

  @override
  ConsumerState<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends ConsumerState<BackupScreen> {
  bool _busy = false;

  Future<void> _exportDb() async {
    setState(() => _busy = true);
    try {
      final file = await ref.read(backupServiceProvider).createBackupFile();
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path)],
          text: 'Wholesale Manager DB Backup',
        ),
      );
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restoreDb() async {
    final result = await FilePicker.pickFiles(type: FileType.any);
    final path = result.firstOrNull?.path;
    if (path == null || !mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Restore Backup'),
        content: const Text(
          'This will replace your current database with the selected backup file. Continue?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Restore'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref.read(backupServiceProvider).restoreFromFile(File(path));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Backup restored. Please restart the app.'),
          ),
        );
      }
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _importProductsCsv() async {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['csv'],
    );
    final path = result.firstOrNull?.path;
    if (path == null) return;
    final content = await File(path).readAsString();
    final parsed = BackupService.parseProductsCsv(content);
    if (!mounted) return;
    final proceed = await _confirmCsvImport(
      context,
      title: 'Import Products CSV',
      validCount: parsed.validRows.length,
      errors: parsed.errors,
    );
    if (proceed != true || parsed.validRows.isEmpty) return;
    final imported = await ref
        .read(productRepositoryProvider)
        .importProductsBatch(parsed.validRows);
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Imported $imported products')));
    }
  }

  Future<void> _importCustomersCsv() async {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['csv'],
    );
    final path = result.firstOrNull?.path;
    if (path == null) return;
    final content = await File(path).readAsString();
    final parsed = BackupService.parseCustomersCsv(content);
    if (!mounted) return;
    final proceed = await _confirmCsvImport(
      context,
      title: 'Import Customers CSV',
      validCount: parsed.validRows.length,
      errors: parsed.errors,
    );
    if (proceed != true || parsed.validRows.isEmpty) return;
    final imported = await ref
        .read(customerRepositoryProvider)
        .importCustomersBatch(parsed.validRows);
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Imported $imported customers')));
    }
  }

  Future<void> _loadSampleData() async {
    setState(() => _busy = true);
    try {
      final prodCsv = await rootBundle.loadString('assets/sample_products.csv');
      final custCsv = await rootBundle.loadString(
        'assets/sample_customers.csv',
      );
      final prodRes = BackupService.parseProductsCsv(prodCsv);
      final custRes = BackupService.parseCustomersCsv(custCsv);
      final pCount = await ref
          .read(productRepositoryProvider)
          .importProductsBatch(prodRes.validRows);
      final cCount = await ref
          .read(customerRepositoryProvider)
          .importCustomersBatch(custRes.validRows);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Loaded $pCount products & $cCount customers'),
          ),
        );
      }
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _exportProductsCsv() async {
    final products = ref.read(activeProductsProvider).asData?.value ?? const [];
    final rows = <List<dynamic>>[
      [
        'name',
        'brand',
        'category',
        'unit',
        'pack_size',
        'purchase_price',
        'selling_price',
        'mrp',
        'reorder_level',
        'stock',
      ],
      ...products.map(
        (p) => [
          p.name,
          p.brand ?? '',
          p.category ?? '',
          p.unit,
          Qty(p.packSizeMilli).format(),
          Money(p.purchasePricePaise).toPlainString(),
          Money(p.sellingPricePaise).toPlainString(),
          Money(p.mrpPaise).toPlainString(),
          Qty(p.reorderLevelMilli).format(),
          Qty(p.stockMilli).format(),
        ],
      ),
    ];
    final dir = await getTemporaryDirectory();
    final file = File(p.join(dir.path, 'products_export.csv'));
    await file.writeAsString(BackupService.encodeCsv(rows));
    await SharePlus.instance.share(
      ShareParams(files: [XFile(file.path)], text: 'Products CSV'),
    );
  }

  Future<void> _exportCustomersCsv() async {
    final customers =
        ref.read(customerSummariesProvider).asData?.value ?? const [];
    final rows = <List<dynamic>>[
      [
        'name',
        'shop_name',
        'phone',
        'address',
        'area',
        'gstin',
        'credit_limit',
        'balance',
      ],
      ...customers.map(
        (c) => [
          c.customer.name,
          c.customer.shopName ?? '',
          c.customer.phone ?? '',
          c.customer.address ?? '',
          c.customer.area ?? '',
          c.customer.gstin ?? '',
          Money(c.customer.creditLimitPaise).toPlainString(),
          Money(c.balancePaise).toPlainString(),
        ],
      ),
    ];
    final dir = await getTemporaryDirectory();
    final file = File(p.join(dir.path, 'customers_export.csv'));
    await file.writeAsString(BackupService.encodeCsv(rows));
    await SharePlus.instance.share(
      ShareParams(files: [XFile(file.path)], text: 'Customers CSV'),
    );
  }

  Future<bool?> _confirmCsvImport(
    BuildContext context, {
    required String title,
    required int validCount,
    required List<String> errors,
  }) {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Ready to import $validCount valid rows.'),
              if (errors.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  'Errors (${errors.length}):',
                  style: const TextStyle(
                    color: AppTheme.danger,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                ...errors.take(10).map((e) => Text('• $e')),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          if (validCount > 0)
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Import valid rows'),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final lastBackupMs =
        ref.watch(businessSettingsProvider).asData?.value.lastBackupAtMs ?? 0;
    final days = lastBackupMs > 0
        ? (DateTime.now().toUtc().millisecondsSinceEpoch - lastBackupMs) ~/
              Duration.millisecondsPerDay
        : -1;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.backupRestore)),
      body: ListView(
        padding: const EdgeInsets.all(AppTheme.space16),
        children: [
          Card(
            child: ListTile(
              leading: const Icon(Icons.history),
              title: Text(
                days < 0 ? l10n.neverBackedUp : l10n.lastBackupDays(days),
              ),
            ),
          ),
          const SizedBox(height: AppTheme.space12),
          FilledButton.icon(
            onPressed: _busy ? null : _exportDb,
            icon: const Icon(Icons.backup_outlined),
            label: const Text('Export & Share SQLite Backup (.db)'),
          ),
          const SizedBox(height: AppTheme.space8),
          OutlinedButton.icon(
            onPressed: _busy ? null : _restoreDb,
            icon: const Icon(Icons.restore),
            label: const Text('Restore from Backup (.db)'),
          ),
          const Divider(height: 32),
          Text(
            'CSV Import / Export',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: AppTheme.space8),
          OutlinedButton.icon(
            onPressed: _busy ? null : _importProductsCsv,
            icon: const Icon(Icons.upload_file),
            label: const Text('Import Products CSV'),
          ),
          const SizedBox(height: AppTheme.space8),
          OutlinedButton.icon(
            onPressed: _busy ? null : _importCustomersCsv,
            icon: const Icon(Icons.upload_file),
            label: const Text('Import Customers CSV'),
          ),
          const SizedBox(height: AppTheme.space8),
          OutlinedButton.icon(
            onPressed: _busy ? null : _exportProductsCsv,
            icon: const Icon(Icons.download),
            label: const Text('Export Products CSV'),
          ),
          const SizedBox(height: AppTheme.space8),
          OutlinedButton.icon(
            onPressed: _busy ? null : _exportCustomersCsv,
            icon: const Icon(Icons.download),
            label: const Text('Export Customers CSV'),
          ),
          const Divider(height: 32),
          OutlinedButton.icon(
            onPressed: _busy ? null : _loadSampleData,
            icon: const Icon(Icons.dataset_outlined),
            label: const Text('Load Sample Products & Customers'),
          ),
        ],
      ),
    );
  }
}
