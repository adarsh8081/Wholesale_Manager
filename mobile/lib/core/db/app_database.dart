import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

part 'app_database.g.dart';

class Customers extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  TextColumn get shopName => text().named('shop_name').nullable()();
  TextColumn get phone => text().nullable()();
  TextColumn get address => text().nullable()();
  TextColumn get area => text().nullable()();
  TextColumn get gstin => text().nullable()();
  IntColumn get creditLimitPaise =>
      integer().named('credit_limit_paise').withDefault(const Constant(0))();
  IntColumn get openingBalancePaise =>
      integer().named('opening_balance_paise').withDefault(const Constant(0))();
  TextColumn get notes => text().nullable()();
  IntColumn get isActive =>
      integer().named('is_active').withDefault(const Constant(1))();
  IntColumn get createdAt => integer().named('created_at')();
  IntColumn get updatedAt => integer().named('updated_at')();
}

class Suppliers extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  TextColumn get phone => text().nullable()();
  TextColumn get address => text().nullable()();
  TextColumn get gstin => text().nullable()();
  TextColumn get notes => text().nullable()();
  IntColumn get openingPayablePaise =>
      integer().named('opening_payable_paise').withDefault(const Constant(0))();
  IntColumn get isActive =>
      integer().named('is_active').withDefault(const Constant(1))();
  IntColumn get createdAt => integer().named('created_at')();
  IntColumn get updatedAt => integer().named('updated_at')();
}

class Products extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  TextColumn get brand => text().nullable()();
  TextColumn get category => text().nullable()();
  TextColumn get unit => text()();
  IntColumn get packSizeMilli =>
      integer().named('pack_size_milli').withDefault(const Constant(1000))();
  TextColumn get hsn => text().nullable()();
  IntColumn get gstRateBp =>
      integer().named('gst_rate_bp').withDefault(const Constant(0))();
  IntColumn get purchasePricePaise =>
      integer().named('purchase_price_paise').withDefault(const Constant(0))();
  IntColumn get sellingPricePaise =>
      integer().named('selling_price_paise').withDefault(const Constant(0))();
  IntColumn get mrpPaise =>
      integer().named('mrp_paise').withDefault(const Constant(0))();
  IntColumn get stockMilli =>
      integer().named('stock_milli').withDefault(const Constant(0))();
  IntColumn get reorderLevelMilli =>
      integer().named('reorder_level_milli').withDefault(const Constant(0))();
  TextColumn get barcode => text().nullable()();
  TextColumn get imagePath => text().named('image_path').nullable()();
  IntColumn get isActive =>
      integer().named('is_active').withDefault(const Constant(1))();
  IntColumn get createdAt => integer().named('created_at')();
  IntColumn get updatedAt => integer().named('updated_at')();
}

class Bills extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get billNo => text().named('bill_no').unique()();
  TextColumn get fy => text()();
  IntColumn get customerId =>
      integer().named('customer_id').references(Customers, #id)();
  IntColumn get billDate => integer().named('bill_date')();
  IntColumn get dueDate => integer().named('due_date').nullable()();
  IntColumn get subtotalPaise => integer().named('subtotal_paise')();
  IntColumn get discountPaise =>
      integer().named('discount_paise').withDefault(const Constant(0))();
  IntColumn get taxPaise =>
      integer().named('tax_paise').withDefault(const Constant(0))();
  IntColumn get roundOffPaise =>
      integer().named('round_off_paise').withDefault(const Constant(0))();
  IntColumn get totalPaise => integer().named('total_paise')();
  IntColumn get paidPaise =>
      integer().named('paid_paise').withDefault(const Constant(0))();
  TextColumn get status => text().withDefault(const Constant('UNPAID'))();
  TextColumn get notes => text().nullable()();
  TextColumn get attachmentPath => text().named('attachment_path').nullable()();
  IntColumn get cancelledAt => integer().named('cancelled_at').nullable()();
  TextColumn get cancelReason => text().named('cancel_reason').nullable()();
  IntColumn get createdAt => integer().named('created_at')();
}

class BillItems extends Table {
  @override
  String get tableName => 'bill_items';

  IntColumn get id => integer().autoIncrement()();
  IntColumn get billId => integer().named('bill_id').references(Bills, #id)();
  IntColumn get productId =>
      integer().named('product_id').references(Products, #id)();
  TextColumn get productName => text().named('product_name')();
  TextColumn get unit => text()();
  IntColumn get qtyMilli => integer().named('qty_milli')();
  IntColumn get ratePaise => integer().named('rate_paise')();
  IntColumn get costPaise => integer().named('cost_paise')();
  IntColumn get discountPaise =>
      integer().named('discount_paise').withDefault(const Constant(0))();
  IntColumn get taxBp =>
      integer().named('tax_bp').withDefault(const Constant(0))();
  IntColumn get taxablePaise => integer().named('taxable_paise')();
  IntColumn get taxPaise =>
      integer().named('tax_paise').withDefault(const Constant(0))();
  IntColumn get lineTotalPaise => integer().named('line_total_paise')();
}

class Payments extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get customerId =>
      integer().named('customer_id').references(Customers, #id)();
  IntColumn get amountPaise => integer().named('amount_paise')();
  TextColumn get mode => text().withDefault(const Constant('CASH'))();
  IntColumn get paidOn => integer().named('paid_on')();
  TextColumn get reference => text().nullable()();
  TextColumn get notes => text().nullable()();
  IntColumn get isVoid =>
      integer().named('is_void').withDefault(const Constant(0))();
  TextColumn get voidReason => text().named('void_reason').nullable()();
  IntColumn get createdAt => integer().named('created_at')();
}

class PaymentAllocations extends Table {
  @override
  String get tableName => 'payment_allocations';

  IntColumn get id => integer().autoIncrement()();
  IntColumn get paymentId =>
      integer().named('payment_id').references(Payments, #id)();
  IntColumn get billId => integer().named('bill_id').references(Bills, #id)();
  IntColumn get amountPaise => integer().named('amount_paise')();
  IntColumn get isVoid =>
      integer().named('is_void').withDefault(const Constant(0))();
}

class Purchases extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get supplierId =>
      integer().named('supplier_id').nullable().references(Suppliers, #id)();
  TextColumn get invoiceNo => text().named('invoice_no').nullable()();
  IntColumn get purchaseDate => integer().named('purchase_date')();
  IntColumn get totalPaise => integer().named('total_paise')();
  IntColumn get paidPaise =>
      integer().named('paid_paise').withDefault(const Constant(0))();
  TextColumn get status => text().withDefault(const Constant('ACTIVE'))();
  TextColumn get notes => text().nullable()();
  TextColumn get attachmentPath => text().named('attachment_path').nullable()();
  IntColumn get createdAt => integer().named('created_at')();
}

class PurchaseItems extends Table {
  @override
  String get tableName => 'purchase_items';

  IntColumn get id => integer().autoIncrement()();
  IntColumn get purchaseId =>
      integer().named('purchase_id').references(Purchases, #id)();
  IntColumn get productId =>
      integer().named('product_id').references(Products, #id)();
  IntColumn get qtyMilli => integer().named('qty_milli')();
  IntColumn get costPaise => integer().named('cost_paise')();
  IntColumn get lineTotalPaise => integer().named('line_total_paise')();
}

class StockMovements extends Table {
  @override
  String get tableName => 'stock_movements';

  IntColumn get id => integer().autoIncrement()();
  IntColumn get productId =>
      integer().named('product_id').references(Products, #id)();
  TextColumn get type => text()();
  IntColumn get qtyDeltaMilli => integer().named('qty_delta_milli')();
  TextColumn get refType => text().named('ref_type').nullable()();
  IntColumn get refId => integer().named('ref_id').nullable()();
  TextColumn get reason => text().nullable()();
  IntColumn get createdAt => integer().named('created_at')();
}

class BillSequences extends Table {
  @override
  String get tableName => 'bill_sequences';

  TextColumn get fy => text()();
  IntColumn get lastNo =>
      integer().named('last_no').withDefault(const Constant(0))();

  @override
  Set<Column<Object>> get primaryKey => {fy};
}

class AppSettings extends Table {
  @override
  String get tableName => 'app_settings';

  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}

class ErrorLog extends Table {
  @override
  String get tableName => 'error_log';

  IntColumn get id => integer().autoIncrement()();
  IntColumn get at => integer()();
  TextColumn get area => text().nullable()();
  TextColumn get message => text().nullable()();
  TextColumn get stack => text().nullable()();
}

/// Offline-first local user profiles & credentials (User ID + salted SHA-256 password hash).
class UserAccounts extends Table {
  @override
  String get tableName => 'user_accounts';

  IntColumn get id => integer().autoIncrement()();
  TextColumn get userId => text().named('user_id').unique()();
  TextColumn get displayName => text().named('display_name')();
  TextColumn get shopName => text().named('shop_name').nullable()();
  TextColumn get phone => text().nullable()();
  TextColumn get passwordHash => text().named('password_hash')();
  TextColumn get passwordSalt => text().named('password_salt')();
  TextColumn get avatarPath => text().named('avatar_path').nullable()();
  IntColumn get isActive =>
      integer().named('is_active').withDefault(const Constant(1))();
  IntColumn get createdAt => integer().named('created_at')();
}

/// WhatsApp-style app-private media & document vault (bills, product photos, PDFs, local backups).
class MediaAttachments extends Table {
  @override
  String get tableName => 'media_attachments';

  IntColumn get id => integer().autoIncrement()();
  TextColumn get entityType => text().named('entity_type')();
  IntColumn get entityId => integer().named('entity_id').nullable()();
  TextColumn get filePath => text().named('file_path')();
  TextColumn get kind => text()();
  TextColumn get title => text().nullable()();
  TextColumn get extractedText => text().named('extracted_text').nullable()();
  IntColumn get sizeBytes =>
      integer().named('size_bytes').withDefault(const Constant(0))();
  IntColumn get createdAt => integer().named('created_at')();
}

@DriftDatabase(
  tables: [
    Customers,
    Suppliers,
    Products,
    Bills,
    BillItems,
    Payments,
    PaymentAllocations,
    Purchases,
    PurchaseItems,
    StockMovements,
    BillSequences,
    AppSettings,
    ErrorLog,
    UserAccounts,
    MediaAttachments,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _openConnection());

  AppDatabase.inMemory() : super(NativeDatabase.memory());

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      await _createIndexes();
      await _seedDefaultSettings();
    },
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await m.addColumn(products, products.barcode);
        await m.addColumn(products, products.imagePath);
        await m.addColumn(bills, bills.attachmentPath);
        await m.addColumn(purchases, purchases.attachmentPath);
        await m.createTable(userAccounts);
        await m.createTable(mediaAttachments);
        await _createV2Indexes();
        await _seedV2Settings();
      }
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );

  Future<void> _createIndexes() async {
    const indexes = [
      'CREATE INDEX IF NOT EXISTS idx_customers_name ON customers(name)',
      'CREATE INDEX IF NOT EXISTS idx_customers_phone ON customers(phone)',
      'CREATE INDEX IF NOT EXISTS idx_products_name ON products(name)',
      'CREATE INDEX IF NOT EXISTS idx_products_brand ON products(brand)',
      'CREATE INDEX IF NOT EXISTS idx_bills_customer ON bills(customer_id, bill_date)',
      'CREATE INDEX IF NOT EXISTS idx_bills_status ON bills(status, due_date)',
      'CREATE INDEX IF NOT EXISTS idx_bills_date ON bills(bill_date)',
      'CREATE INDEX IF NOT EXISTS idx_bill_items_bill ON bill_items(bill_id)',
      'CREATE INDEX IF NOT EXISTS idx_bill_items_product ON bill_items(product_id)',
      'CREATE INDEX IF NOT EXISTS idx_payments_customer ON payments(customer_id, paid_on)',
      'CREATE INDEX IF NOT EXISTS idx_alloc_bill ON payment_allocations(bill_id)',
      'CREATE INDEX IF NOT EXISTS idx_alloc_payment ON payment_allocations(payment_id)',
      'CREATE INDEX IF NOT EXISTS idx_stock_product ON stock_movements(product_id, created_at)',
    ];
    for (final sql in indexes) {
      await customStatement(sql);
    }
    await _createV2Indexes();
  }

  Future<void> _createV2Indexes() async {
    const indexes = [
      'CREATE INDEX IF NOT EXISTS idx_products_barcode ON products(barcode)',
      'CREATE INDEX IF NOT EXISTS idx_media_entity ON media_attachments(entity_type, entity_id)',
    ];
    for (final sql in indexes) {
      await customStatement(sql);
    }
  }

  Future<void> _seedDefaultSettings() async {
    const defaults = <String, String>{
      'business_name': 'Wholesale Manager',
      'business_address': '',
      'business_phone': '',
      'gstin': '',
      'bill_prefix': 'INV',
      'gst_enabled': '0',
      'prices_include_tax': '0',
      'allow_negative_stock': '1',
      'round_off': '1',
      'default_due_days': '7',
      'language': 'en',
      'notify_time': '09:00',
      'pin_hash': '',
      'pin_salt': '',
      'biometrics_enabled': '0',
      'active_user_id': '',
      'pdf_paper_size': 'A4',
      'last_backup_at': '0',
    };
    await batch((b) {
      b.insertAllOnConflictUpdate(
        appSettings,
        defaults.entries
            .map((e) => AppSettingsCompanion.insert(key: e.key, value: e.value))
            .toList(),
      );
    });
  }

  Future<void> _seedV2Settings() async {
    const v2Defaults = <String, String>{
      'biometrics_enabled': '0',
      'active_user_id': '',
    };
    for (final e in v2Defaults.entries) {
      await customInsert(
        'INSERT OR IGNORE INTO app_settings (key, value) VALUES (?, ?)',
        variables: [Variable.withString(e.key), Variable.withString(e.value)],
      );
    }
  }

  /// Returns the SQLite database file path on disk.
  static Future<File> databaseFile() async {
    final dir = await getApplicationDocumentsDirectory();
    return File(p.join(dir.path, 'wholesale_manager.db'));
  }
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final file = await AppDatabase.databaseFile();
    return NativeDatabase.createInBackground(file);
  });
}
