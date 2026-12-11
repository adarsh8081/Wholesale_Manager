import 'dart:io';

import 'package:csv/csv.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../core/db/app_database.dart';
import '../../../core/db/database_provider.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/utils/money.dart';
import '../../../core/utils/qty.dart';
import '../../customers/data/customer_repository.dart';
import '../../products/data/product_repository.dart';
import '../../settings/data/settings_repository.dart';

class CsvParseResult<T> {
  const CsvParseResult({required this.validRows, required this.errors});
  final List<T> validRows;
  final List<String> errors;
}

class BackupService {
  BackupService(this._db, this._settingsRepo);

  final AppDatabase _db;
  final SettingsRepository _settingsRepo;

  /// Checkpoints WAL and exports a timestamped SQLite backup copy.
  Future<File> createBackupFile() async {
    await _db.customStatement('PRAGMA wal_checkpoint(TRUNCATE)');
    final source = await AppDatabase.databaseFile();
    if (!await source.exists()) {
      throw const AppException('NO_DB', 'Database file not found');
    }
    final tempDir = await getTemporaryDirectory();
    final stamp = DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
    final target = File(p.join(tempDir.path, 'wholesale_backup_$stamp.db'));
    await source.copy(target.path);
    await _settingsRepo.updateKey(
      'last_backup_at',
      DateTime.now().toUtc().millisecondsSinceEpoch.toString(),
    );
    return target;
  }

  /// Validates an external SQLite backup file (`PRAGMA integrity_check` + core tables).
  Future<void> validateBackupFile(File file) async {
    if (!await file.exists()) {
      throw const AppException(
        'MISSING_FILE',
        'Selected backup file does not exist',
      );
    }
    final testDb = NativeDatabase(file);
    try {
      final integrity = await testDb.runSelect('PRAGMA integrity_check', []);
      final ok =
          integrity.isNotEmpty &&
          integrity.first.values.first?.toString().toLowerCase() == 'ok';
      if (!ok) {
        throw const AppException(
          'CORRUPT_BACKUP',
          'Backup file failed integrity check',
        );
      }
      final tables = await testDb.runSelect(
        "SELECT name FROM sqlite_master WHERE type='table'",
        [],
      );
      final names = tables.map((r) => r['name']?.toString()).toSet();
      const required = {
        'customers',
        'products',
        'bills',
        'payments',
        'stock_movements',
      };
      if (!names.containsAll(required)) {
        throw const AppException(
          'INVALID_BACKUP',
          'File is not a valid Wholesale Manager backup',
        );
      }
      final versionRows = await testDb.runSelect('PRAGMA user_version', []);
      final version =
          int.tryParse(
            versionRows.firstOrNull?.values.first?.toString() ?? '0',
          ) ??
          0;
      if (version > _db.schemaVersion) {
        throw const AppException(
          'NEWER_SCHEMA',
          'Backup was created by a newer version of the app',
        );
      }
    } finally {
      await testDb.close();
    }
  }

  /// Replaces the local DB file after validating the backup.
  Future<void> restoreFromFile(File backupFile) async {
    await validateBackupFile(backupFile);
    final dest = await AppDatabase.databaseFile();
    await _db.close();
    await backupFile.copy(dest.path);
  }

  /// Parses `sample_products.csv` format:
  /// `name,brand,category,unit,pack_size,purchase_price,selling_price,mrp,reorder_level,opening_stock`
  static CsvParseResult<ProductDraft> parseProductsCsv(String csvContent) {
    final rows = const CsvDecoder().convert(csvContent);
    if (rows.isEmpty) {
      return const CsvParseResult(validRows: [], errors: ['CSV file is empty']);
    }
    final valid = <ProductDraft>[];
    final errors = <String>[];

    for (var i = 1; i < rows.length; i++) {
      final r = rows[i];
      if (r.isEmpty || r.every((e) => e.toString().trim().isEmpty)) continue;
      if (r.length < 10) {
        errors.add('Row ${i + 1}: expected 10 columns, found ${r.length}');
        continue;
      }
      try {
        final name = r[0].toString().trim();
        if (name.isEmpty) throw const FormatException('Name is required');
        valid.add(
          ProductDraft(
            name: name,
            brand: r[1].toString().trim(),
            category: r[2].toString().trim(),
            unit: r[3].toString().trim().isEmpty
                ? 'pkt'
                : r[3].toString().trim(),
            packSizeMilli: Qty.parse(
              r[4].toString().trim().isEmpty ? '1' : r[4].toString(),
            ).milli,
            hsn: '',
            gstRateBp: 0,
            purchasePricePaise: Money.parse(
              r[5].toString().trim().isEmpty ? '0' : r[5].toString(),
            ).paise,
            sellingPricePaise: Money.parse(
              r[6].toString().trim().isEmpty ? '0' : r[6].toString(),
            ).paise,
            mrpPaise: Money.parse(
              r[7].toString().trim().isEmpty ? '0' : r[7].toString(),
            ).paise,
            reorderLevelMilli: Qty.parse(
              r[8].toString().trim().isEmpty ? '0' : r[8].toString(),
            ).milli,
            openingStockMilli: Qty.parse(
              r[9].toString().trim().isEmpty ? '0' : r[9].toString(),
            ).milli,
          ),
        );
      } catch (e) {
        errors.add('Row ${i + 1}: $e');
      }
    }
    return CsvParseResult(validRows: valid, errors: errors);
  }

  /// Parses `sample_customers.csv` format:
  /// `name,shop_name,phone,address,area,gstin,credit_limit,opening_balance`
  static CsvParseResult<CustomerDraft> parseCustomersCsv(String csvContent) {
    final rows = const CsvDecoder().convert(csvContent);
    if (rows.isEmpty) {
      return const CsvParseResult(validRows: [], errors: ['CSV file is empty']);
    }
    final valid = <CustomerDraft>[];
    final errors = <String>[];

    for (var i = 1; i < rows.length; i++) {
      final r = rows[i];
      if (r.isEmpty || r.every((e) => e.toString().trim().isEmpty)) continue;
      if (r.length < 8) {
        errors.add('Row ${i + 1}: expected 8 columns, found ${r.length}');
        continue;
      }
      try {
        final name = r[0].toString().trim();
        if (name.isEmpty) throw const FormatException('Name is required');
        valid.add(
          CustomerDraft(
            name: name,
            shopName: r[1].toString().trim(),
            phone: r[2].toString().trim(),
            address: r[3].toString().trim(),
            area: r[4].toString().trim(),
            gstin: r[5].toString().trim(),
            creditLimitPaise: Money.parse(
              r[6].toString().trim().isEmpty ? '0' : r[6].toString(),
            ).paise,
            openingBalancePaise: Money.parse(
              r[7].toString().trim().isEmpty ? '0' : r[7].toString(),
            ).paise,
          ),
        );
      } catch (e) {
        errors.add('Row ${i + 1}: $e');
      }
    }
    return CsvParseResult(validRows: valid, errors: errors);
  }

  static String encodeCsv(List<List<dynamic>> rows) {
    return const CsvEncoder().convert(rows);
  }
}

final backupServiceProvider = Provider<BackupService>((ref) {
  return BackupService(
    ref.watch(appDatabaseProvider),
    ref.watch(settingsRepositoryProvider),
  );
});
