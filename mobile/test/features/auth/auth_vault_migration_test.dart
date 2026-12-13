import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wholesale_manager/core/db/app_database.dart';
import 'package:wholesale_manager/core/errors/app_exception.dart';
import 'package:wholesale_manager/features/auth/data/auth_service.dart';
import 'package:wholesale_manager/features/settings/data/settings_repository.dart';
import 'package:wholesale_manager/features/storage/data/local_vault_service.dart';

void main() {
  group('AuthService offline profiles & login', () {
    late AppDatabase db;
    late SettingsRepository settingsRepo;
    late AuthService authService;

    setUp(() async {
      db = AppDatabase.inMemory();
      settingsRepo = SettingsRepository(db);
      authService = AuthService(db, settingsRepo);
      await settingsRepo.getSettings();
    });

    tearDown(() async {
      await db.close();
    });

    test(
      'creates local profile, logs in, and rejects wrong password',
      () async {
        final created = await authService.createProfile(
          userId: 'Sharma_Store',
          displayName: 'Rajesh Sharma',
          password: 'pass1234',
          shopName: 'Sharma Kirana',
          phone: '9876543210',
        );

        expect(created.userId, 'sharma_store');
        expect(created.displayName, 'Rajesh Sharma');
        expect((await settingsRepo.getSettings()).activeUserId, 'sharma_store');

        await authService.logout();
        expect((await settingsRepo.getSettings()).activeUserId, '');

        await expectLater(
          () => authService.login(userId: 'sharma_store', password: 'wrong'),
          throwsA(isA<AppException>()),
        );

        final loggedIn = await authService.login(
          userId: 'SHARMA_STORE',
          password: 'pass1234',
        );
        expect(loggedIn.id, created.id);
        expect((await settingsRepo.getSettings()).activeUserId, 'sharma_store');
      },
    );

    test('updates profile and changes password safely', () async {
      final created = await authService.createProfile(
        userId: 'owner1',
        displayName: 'Amit Kumar',
        password: 'oldpass',
      );

      await authService.updateProfile(
        accountId: created.id,
        displayName: 'Amit Agrawal',
        shopName: 'Agrawal Wholesale',
        phone: '9988776655',
      );

      await authService.changePassword(
        accountId: created.id,
        currentPassword: 'oldpass',
        newPassword: 'newpass99',
      );

      await authService.logout();
      await expectLater(
        () => authService.login(userId: 'owner1', password: 'oldpass'),
        throwsA(isA<AppException>()),
      );

      final relogged = await authService.login(
        userId: 'owner1',
        password: 'newpass99',
      );
      expect(relogged.displayName, 'Amit Agrawal');
      expect(relogged.shopName, 'Agrawal Wholesale');
    });
  });

  group('StorageStats & v1->v2 DB migration', () {
    test('StorageStats.formatBytes formats human-readable sizes', () {
      expect(StorageStats.formatBytes(512), '512 B');
      expect(StorageStats.formatBytes(2048), '2.0 KB');
      expect(StorageStats.formatBytes(5 * 1024 * 1024), '5.00 MB');
    });

    test('upgrades v1 schema to v2 keeping existing records intact', () async {
      final db = AppDatabase(
        NativeDatabase.memory(
          setup: (rawDb) {
            rawDb.execute('''
              CREATE TABLE customers (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                name TEXT NOT NULL,
                shop_name TEXT,
                phone TEXT,
                address TEXT,
                area TEXT,
                gstin TEXT,
                credit_limit_paise INTEGER NOT NULL DEFAULT 0,
                opening_balance_paise INTEGER NOT NULL DEFAULT 0,
                notes TEXT,
                is_active INTEGER NOT NULL DEFAULT 1,
                created_at INTEGER NOT NULL,
                updated_at INTEGER NOT NULL
              );
              CREATE TABLE products (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                name TEXT NOT NULL,
                brand TEXT,
                category TEXT,
                unit TEXT NOT NULL,
                pack_size_milli INTEGER NOT NULL DEFAULT 1000,
                hsn TEXT,
                gst_rate_bp INTEGER NOT NULL DEFAULT 0,
                purchase_price_paise INTEGER NOT NULL,
                selling_price_paise INTEGER NOT NULL,
                mrp_paise INTEGER NOT NULL DEFAULT 0,
                stock_milli INTEGER NOT NULL DEFAULT 0,
                reorder_level_milli INTEGER NOT NULL DEFAULT 0,
                is_active INTEGER NOT NULL DEFAULT 1,
                created_at INTEGER NOT NULL,
                updated_at INTEGER NOT NULL
              );
              CREATE TABLE bills (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                bill_no TEXT NOT NULL UNIQUE,
                customer_id INTEGER NOT NULL REFERENCES customers(id),
                bill_date INTEGER NOT NULL,
                due_date INTEGER,
                subtotal_paise INTEGER NOT NULL,
                discount_paise INTEGER NOT NULL DEFAULT 0,
                tax_paise INTEGER NOT NULL DEFAULT 0,
                round_off_paise INTEGER NOT NULL DEFAULT 0,
                total_paise INTEGER NOT NULL,
                paid_paise INTEGER NOT NULL DEFAULT 0,
                status TEXT NOT NULL,
                is_gst_bill INTEGER NOT NULL DEFAULT 0,
                notes TEXT,
                cancel_reason TEXT,
                created_at INTEGER NOT NULL,
                updated_at INTEGER NOT NULL
              );
              CREATE TABLE purchases (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                supplier_id INTEGER,
                invoice_no TEXT,
                purchase_date INTEGER NOT NULL,
                total_paise INTEGER NOT NULL,
                paid_paise INTEGER NOT NULL DEFAULT 0,
                notes TEXT,
                created_at INTEGER NOT NULL
              );
              CREATE TABLE app_settings (
                key TEXT NOT NULL PRIMARY KEY,
                value TEXT NOT NULL
              );
              INSERT INTO customers (id, name, created_at, updated_at) VALUES (1, 'Legacy Shop', 1000, 1000);
              INSERT INTO products (id, name, unit, purchase_price_paise, selling_price_paise, stock_milli, created_at, updated_at)
                VALUES (1, 'Legacy Sugar', 'kg', 4000, 4500, 10000, 1000, 1000);
              INSERT INTO app_settings (key, value) VALUES ('business_name', 'Legacy Mart');
              PRAGMA user_version = 1;
            ''');
          },
        ),
      );

      final migratedProducts = await db.select(db.products).get();
      expect(migratedProducts.length, 1);
      expect(migratedProducts.first.name, 'Legacy Sugar');
      expect(migratedProducts.first.barcode, isNull);
      expect(migratedProducts.first.imagePath, isNull);

      final settings = await SettingsRepository(db).getSettings();
      expect(settings.businessName, 'Legacy Mart');
      expect(settings.biometricsEnabled, isFalse);
      expect(settings.activeUserId, '');

      final accounts = await db.select(db.userAccounts).get();
      expect(accounts, isEmpty);

      final media = await db.select(db.mediaAttachments).get();
      expect(media, isEmpty);

      await db.close();
    });
  });
}
