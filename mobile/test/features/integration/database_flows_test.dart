import 'package:drift/drift.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wholesale_manager/core/db/app_database.dart';
import 'package:wholesale_manager/core/errors/app_exception.dart';
import 'package:wholesale_manager/features/backup/data/backup_service.dart';
import 'package:wholesale_manager/features/billing/data/billing_service.dart';
import 'package:wholesale_manager/features/customers/data/customer_repository.dart';
import 'package:wholesale_manager/features/customers/domain/customer_models.dart';
import 'package:wholesale_manager/features/diagnostics/data/integrity_service.dart';
import 'package:wholesale_manager/features/payments/data/payment_service.dart';
import 'package:wholesale_manager/features/products/data/product_repository.dart';
import 'package:wholesale_manager/features/purchases/data/purchase_service.dart';
import 'package:wholesale_manager/features/settings/data/settings_repository.dart';

void main() {
  late AppDatabase db;
  late SettingsRepository settingsRepo;
  late ProductRepository productRepo;
  late CustomerRepository customerRepo;
  late PaymentService paymentService;
  late BillingService billingService;
  late PurchaseService purchaseService;
  late IntegrityService integrityService;

  setUp(() async {
    db = AppDatabase.inMemory();
    settingsRepo = SettingsRepository(db);
    productRepo = ProductRepository(db);
    customerRepo = CustomerRepository(db);
    paymentService = PaymentService(db);
    billingService = BillingService(db, settingsRepo, paymentService);
    purchaseService = PurchaseService(db);
    integrityService = IntegrityService(db);
    // Ensure schema is initialized
    await settingsRepo.getSettings();
  });

  tearDown(() async {
    await db.close();
  });

  test(
    'createBill rolls back completely if failure happens mid-transaction',
    () async {
      final pid = await productRepo.addProduct(
        const ProductDraft(
          name: 'Rice',
          brand: 'India Gate',
          category: 'Rice',
          unit: 'kg',
          packSizeMilli: 1000,
          hsn: '',
          gstRateBp: 0,
          purchasePricePaise: 10000,
          sellingPricePaise: 12000,
          mrpPaise: 13000,
          openingStockMilli: 50000,
          reorderLevelMilli: 5000,
        ),
      );
      final cid = await customerRepo.addCustomer(
        const CustomerDraft(name: 'Ramesh', phone: '9876500001'),
      );

      await expectLater(
        billingService.createBill(
          BillDraft(
            customerId: cid,
            billDate: DateTime(2026, 4, 1),
            lines: [
              BillLineDraft(productId: pid, qtyMilli: 2000, ratePaise: 12000),
            ],
          ),
          testInjectedFailureBeforeCommit: () async =>
              throw Exception('Simulated crash'),
        ),
        throwsException,
      );

      expect(await db.select(db.bills).get(), isEmpty);
      final product = await (db.select(
        db.products,
      )..where((p) => p.id.equals(pid))).getSingle();
      expect(product.stockMilli, 50000);
    },
  );

  test(
    'cancelBill restores stock and reallocates freed payments FIFO',
    () async {
      final pid = await productRepo.addProduct(
        const ProductDraft(
          name: 'Oil',
          brand: 'Fortune',
          category: 'Oil',
          unit: 'pkt',
          packSizeMilli: 1000,
          hsn: '',
          gstRateBp: 0,
          purchasePricePaise: 12000,
          sellingPricePaise: 15000,
          mrpPaise: 16000,
          openingStockMilli: 20000,
          reorderLevelMilli: 5000,
        ),
      );
      final cid = await customerRepo.addCustomer(
        const CustomerDraft(name: 'Anita', phone: '9876500002'),
      );

      final b1 = await billingService.createBill(
        BillDraft(
          customerId: cid,
          billDate: DateTime(2026, 3, 31),
          lines: [
            BillLineDraft(productId: pid, qtyMilli: 2000, ratePaise: 15000),
          ],
        ),
      );
      final b2 = await billingService.createBill(
        BillDraft(
          customerId: cid,
          billDate: DateTime(2026, 4, 1),
          lines: [
            BillLineDraft(productId: pid, qtyMilli: 3000, ratePaise: 15000),
          ],
        ),
      );
      expect(b1.billNo, 'INV-2025-26-0001');
      expect(b2.billNo, 'INV-2026-27-0001');

      // Pay ₹300 -> allocates to b1
      final payId = await paymentService.record(
        customerId: cid,
        amountPaise: 30000,
        mode: 'UPI',
      );
      await billingService.cancelBill(b1.billId, 'Wrong items');

      final prod = await (db.select(
        db.products,
      )..where((p) => p.id.equals(pid))).getSingle();
      expect(prod.stockMilli, 17000); // 20 - 2 - 3 + 2 = 17

      final bill2 = await (db.select(
        db.bills,
      )..where((b) => b.id.equals(b2.billId))).getSingle();
      expect(bill2.paidPaise, 30000);
      expect(bill2.status, 'PARTIAL');

      await paymentService.voidPayment(payId, 'Cheque bounced');
      final bill2AfterVoid = await (db.select(
        db.bills,
      )..where((b) => b.id.equals(b2.billId))).getSingle();
      expect(bill2AfterVoid.paidPaise, 0);
      expect(bill2AfterVoid.status, 'UNPAID');
    },
  );

  test('blocks negative stock when allow_negative_stock is disabled', () async {
    await settingsRepo.updateKey('allow_negative_stock', '0');
    final pid = await productRepo.addProduct(
      const ProductDraft(
        name: 'Salt',
        brand: 'Tata',
        category: 'Salt',
        unit: 'pkt',
        packSizeMilli: 1000,
        hsn: '',
        gstRateBp: 0,
        purchasePricePaise: 2000,
        sellingPricePaise: 2500,
        mrpPaise: 2800,
        openingStockMilli: 1000,
        reorderLevelMilli: 500,
      ),
    );
    final cid = await customerRepo.addCustomer(
      const CustomerDraft(name: 'Suresh'),
    );

    await expectLater(
      billingService.createBill(
        BillDraft(
          customerId: cid,
          billDate: DateTime(2026, 4, 2),
          lines: [
            BillLineDraft(productId: pid, qtyMilli: 2000, ratePaise: 2500),
          ],
        ),
      ),
      throwsA(isA<AppException>()),
    );
  });

  test('Purchase increases stock/updates cost and IntegrityService fixes cache drift', () async {
    final sid = await purchaseService.upsertSupplier(
      const SupplierDraft(name: 'Metro Traders'),
    );
    final pid = await productRepo.addProduct(
      const ProductDraft(
        name: 'Almonds',
        brand: 'Local',
        category: 'Dry Fruits',
        unit: 'kg',
        packSizeMilli: 1000,
        hsn: '',
        gstRateBp: 0,
        purchasePricePaise: 60000,
        sellingPricePaise: 69000,
        mrpPaise: 0,
        openingStockMilli: 5000,
        reorderLevelMilli: 2000,
      ),
    );

    final purId = await purchaseService.createPurchase(
      supplierId: sid,
      lines: [
        PurchaseLineDraft(productId: pid, qtyMilli: 3000, costPaise: 62000),
      ],
    );
    var p = await (db.select(
      db.products,
    )..where((x) => x.id.equals(pid))).getSingle();
    expect(p.stockMilli, 8000);
    expect(p.purchasePricePaise, 62000);

    // Deliberately corrupt stock cache and check IntegrityService repairs it
    await (db.update(db.products)..where((x) => x.id.equals(pid))).write(
      const ProductsCompanion(stockMilli: Value(999)),
    );
    final report = await integrityService.runCheck();
    expect(report.isHealthy, isFalse);
    expect(report.issues.first.kind, 'STOCK_MISMATCH');

    await integrityService.fixCachedValues();
    final repaired = await integrityService.runCheck();
    expect(repaired.isHealthy, isTrue);

    await purchaseService.cancelPurchase(purId, 'Returned');
    p = await (db.select(
      db.products,
    )..where((x) => x.id.equals(pid))).getSingle();
    expect(p.stockMilli, 5000);
  });

  test('computeAgeing clears opening balance when payment covers it', () {
    final ageing = computeAgeing(
      openingBalancePaise: 10000,
      activeBills: const [],
      totalNonVoidPaymentsPaise: 10000,
      todayEpochMs: 1000000000,
    );
    expect(ageing.unpaidOpeningPaise, 0);
    expect(ageing.totalOverduePaise, 0);
  });

  test('CSV parsers validate and report row errors', () {
    final res = BackupService.parseProductsCsv(
      'name,brand,category,unit,pack_size,purchase_price,selling_price,mrp,reorder_level,opening_stock\n'
      'Rice,India Gate,Rice,kg,1,100.00,120.00,130.00,10,50\n'
      ',BadRow,Cat,pkt,1,10,20,30,5,5\n',
    );
    expect(res.validRows.length, 1);
    expect(res.errors.length, 1);
  });
}
