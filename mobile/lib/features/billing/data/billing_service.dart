import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/app_database.dart';
import '../../../core/db/database_provider.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/utils/dates.dart';
import '../../payments/data/payment_service.dart';
import '../../settings/data/settings_repository.dart';
import '../domain/bill_calculator.dart';

class BillLineDraft {
  const BillLineDraft({
    required this.productId,
    required this.qtyMilli,
    required this.ratePaise,
    this.discountPaise = 0,
  });

  final int productId;
  final int qtyMilli;
  final int ratePaise;
  final int discountPaise;
}

class BillDraft {
  const BillDraft({
    required this.customerId,
    required this.billDate,
    this.dueDate,
    required this.lines,
    this.billDiscountPaise = 0,
    this.initialPaymentPaise = 0,
    this.paymentMode = 'CASH',
    this.notes = '',
    this.attachmentPath,
  });

  final int customerId;
  final DateTime billDate;
  final DateTime? dueDate;
  final List<BillLineDraft> lines;
  final int billDiscountPaise;
  final int initialPaymentPaise;
  final String paymentMode;
  final String notes;
  final String? attachmentPath;
}

class CreateBillResult {
  const CreateBillResult({
    required this.billId,
    required this.billNo,
    required this.negativeStockWarnings,
  });

  final int billId;
  final String billNo;
  final List<String> negativeStockWarnings;
}

class BillDetailData {
  const BillDetailData({
    required this.bill,
    required this.customer,
    required this.items,
  });

  final Bill bill;
  final Customer customer;
  final List<BillItem> items;
}

class BillingService {
  BillingService(this._db, this._settingsRepo, this._paymentService);

  final AppDatabase _db;
  final SettingsRepository _settingsRepo;
  final PaymentService _paymentService;

  Stream<List<Bill>> watchBills() {
    return (_db.select(_db.bills)..orderBy([
          (b) => OrderingTerm.desc(b.billDate),
          (b) => OrderingTerm.desc(b.id),
        ]))
        .watch();
  }

  Future<BillDetailData?> getBillDetail(int billId) async {
    final bill = await (_db.select(
      _db.bills,
    )..where((b) => b.id.equals(billId))).getSingleOrNull();
    if (bill == null) return null;
    final customer = await (_db.select(
      _db.customers,
    )..where((c) => c.id.equals(bill.customerId))).getSingle();
    final items = await (_db.select(
      _db.billItems,
    )..where((i) => i.billId.equals(billId))).get();
    return BillDetailData(bill: bill, customer: customer, items: items);
  }

  /// Creates a bill, line items, SALE stock movements, and optional initial payment in ONE transaction.
  Future<CreateBillResult> createBill(
    BillDraft draft, {
    Future<void> Function()? testInjectedFailureBeforeCommit,
  }) async {
    if (draft.lines.isEmpty) {
      throw const AppException(
        'EMPTY_BILL',
        'Add at least one item to the bill',
      );
    }
    if (draft.initialPaymentPaise < 0) {
      throw const AppException('INVALID_PAYMENT', 'Payment cannot be negative');
    }

    final settings = await _settingsRepo.getSettings();

    return _db.transaction(() async {
      final customer =
          await (_db.select(_db.customers)..where(
                (c) => c.id.equals(draft.customerId) & c.isActive.equals(1),
              ))
              .getSingleOrNull();
      if (customer == null) {
        throw const AppException(
          'CUSTOMER_NOT_FOUND',
          'Choose an active customer',
        );
      }

      final lineInputs = <BillLineInput>[];
      final productMap = <int, Product>{};
      final warnings = <String>[];

      for (final l in draft.lines) {
        final product =
            await (_db.select(_db.products)..where(
                  (p) => p.id.equals(l.productId) & p.isActive.equals(1),
                ))
                .getSingleOrNull();
        if (product == null) {
          throw const AppException(
            'PRODUCT_NOT_FOUND',
            'Selected product is unavailable',
          );
        }
        productMap[product.id] = product;

        if (product.stockMilli < l.qtyMilli) {
          if (!settings.allowNegativeStock) {
            throw AppException(
              'INSUFFICIENT_STOCK',
              'Not enough stock for ${product.name}',
            );
          }
          warnings.add(product.name);
        }

        lineInputs.add(
          BillLineInput(
            productId: product.id,
            productName: product.name,
            unit: product.unit,
            qtyMilli: l.qtyMilli,
            ratePaise: l.ratePaise,
            costPaiseSnapshot: product.purchasePricePaise,
            discountPaise: l.discountPaise,
            taxBp: product.gstRateBp,
          ),
        );
      }

      final totals = BillCalculator.calculate(
        lineInputs,
        gstEnabled: settings.gstEnabled,
        billDiscountPaise: draft.billDiscountPaise,
        roundOff: settings.roundOff,
      );

      if (draft.initialPaymentPaise > totals.totalPaise) {
        throw const AppException(
          'PAYMENT_EXCEEDS_TOTAL',
          'Paid amount cannot exceed the bill total',
        );
      }

      final fy = AppDates.fiscalYear(draft.billDate);
      final existingSeq = await (_db.select(
        _db.billSequences,
      )..where((s) => s.fy.equals(fy))).getSingleOrNull();
      final nextSeq = (existingSeq?.lastNo ?? 0) + 1;
      await _db
          .into(_db.billSequences)
          .insertOnConflictUpdate(
            BillSequencesCompanion.insert(fy: fy, lastNo: Value(nextSeq)),
          );

      final billNo = AppDates.formatBillNumber(
        settings.billPrefix,
        draft.billDate,
        nextSeq,
      );
      final billDateMs = AppDates.toUtcDayEpochMs(draft.billDate);
      final dueDateMs = AppDates.toUtcDayEpochMs(
        draft.dueDate ??
            draft.billDate.add(Duration(days: settings.defaultDueDays)),
      );
      final now = DateTime.now().toUtc().millisecondsSinceEpoch;

      final billId = await _db
          .into(_db.bills)
          .insert(
            BillsCompanion.insert(
              billNo: billNo,
              fy: fy,
              customerId: customer.id,
              billDate: billDateMs,
              dueDate: Value(dueDateMs),
              subtotalPaise: totals.subtotalPaise,
              discountPaise: Value(totals.billDiscountPaise),
              taxPaise: Value(totals.taxPaise),
              roundOffPaise: Value(totals.roundOffPaise),
              totalPaise: totals.totalPaise,
              paidPaise: const Value(0),
              status: Value(totals.totalPaise == 0 ? 'PAID' : 'UNPAID'),
              notes: Value(draft.notes.trim()),
              attachmentPath: Value(draft.attachmentPath),
              createdAt: now,
            ),
          );

      // Accumulate stock deltas in case the same product appears on multiple lines.
      final stockDeltaByProduct = <int, int>{};

      for (final calc in totals.lines) {
        await _db
            .into(_db.billItems)
            .insert(
              BillItemsCompanion.insert(
                billId: billId,
                productId: calc.input.productId,
                productName: calc.input.productName,
                unit: calc.input.unit,
                qtyMilli: calc.input.qtyMilli,
                ratePaise: calc.input.ratePaise,
                costPaise: calc.input.costPaiseSnapshot,
                discountPaise: Value(calc.input.discountPaise),
                taxBp: Value(settings.gstEnabled ? calc.input.taxBp : 0),
                taxablePaise: calc.taxablePaise,
                taxPaise: Value(calc.taxPaise),
                lineTotalPaise: calc.lineTotalPaise,
              ),
            );

        await _db
            .into(_db.stockMovements)
            .insert(
              StockMovementsCompanion.insert(
                productId: calc.input.productId,
                type: 'SALE',
                qtyDeltaMilli: -calc.input.qtyMilli,
                refType: const Value('bill'),
                refId: Value(billId),
                createdAt: now,
              ),
            );

        stockDeltaByProduct[calc.input.productId] =
            (stockDeltaByProduct[calc.input.productId] ?? 0) -
            calc.input.qtyMilli;
      }

      for (final entry in stockDeltaByProduct.entries) {
        final product = productMap[entry.key]!;
        await (_db.update(
          _db.products,
        )..where((p) => p.id.equals(entry.key))).write(
          ProductsCompanion(
            stockMilli: Value(product.stockMilli + entry.value),
            updatedAt: Value(now),
          ),
        );
      }

      if (testInjectedFailureBeforeCommit != null) {
        await testInjectedFailureBeforeCommit();
      }

      if (draft.initialPaymentPaise > 0) {
        await _paymentService.recordInTxn(
          customerId: customer.id,
          amountPaise: draft.initialPaymentPaise,
          mode: draft.paymentMode,
          paidOn: draft.billDate,
          preferBillId: billId,
          reference: billNo,
        );
      }

      return CreateBillResult(
        billId: billId,
        billNo: billNo,
        negativeStockWarnings: warnings,
      );
    });
  }

  /// Soft-cancels a bill, restores stock with SALE_CANCEL movements, and re-allocates freed payments.
  Future<void> cancelBill(int billId, String reason) async {
    final cleanReason = reason.trim();
    if (cleanReason.isEmpty) {
      throw const AppException('NO_REASON', 'Enter a cancellation reason');
    }

    await _db.transaction(() async {
      final bill = await (_db.select(
        _db.bills,
      )..where((b) => b.id.equals(billId))).getSingleOrNull();
      if (bill == null) {
        throw const AppException('BILL_NOT_FOUND', 'Bill not found');
      }
      if (bill.status == 'CANCELLED') {
        throw const AppException(
          'ALREADY_CANCELLED',
          'Bill is already cancelled',
        );
      }

      final items = await (_db.select(
        _db.billItems,
      )..where((i) => i.billId.equals(billId))).get();
      final now = DateTime.now().toUtc().millisecondsSinceEpoch;

      final restoreByProduct = <int, int>{};
      for (final item in items) {
        await _db
            .into(_db.stockMovements)
            .insert(
              StockMovementsCompanion.insert(
                productId: item.productId,
                type: 'SALE_CANCEL',
                qtyDeltaMilli: item.qtyMilli,
                refType: const Value('bill'),
                refId: Value(billId),
                reason: Value(cleanReason),
                createdAt: now,
              ),
            );
        restoreByProduct[item.productId] =
            (restoreByProduct[item.productId] ?? 0) + item.qtyMilli;
      }

      for (final entry in restoreByProduct.entries) {
        final product = await (_db.select(
          _db.products,
        )..where((p) => p.id.equals(entry.key))).getSingle();
        await (_db.update(
          _db.products,
        )..where((p) => p.id.equals(entry.key))).write(
          ProductsCompanion(
            stockMilli: Value(product.stockMilli + entry.value),
            updatedAt: Value(now),
          ),
        );
      }

      await (_db.update(_db.paymentAllocations)
            ..where((a) => a.billId.equals(billId)))
          .write(const PaymentAllocationsCompanion(isVoid: Value(1)));

      await (_db.update(_db.bills)..where((b) => b.id.equals(billId))).write(
        BillsCompanion(
          status: const Value('CANCELLED'),
          paidPaise: const Value(0),
          cancelledAt: Value(now),
          cancelReason: Value(cleanReason),
        ),
      );

      await _paymentService.reallocateCustomerPaymentsInTxn(bill.customerId);
    });
  }
}

final billingServiceProvider = Provider<BillingService>((ref) {
  return BillingService(
    ref.watch(appDatabaseProvider),
    ref.watch(settingsRepositoryProvider),
    ref.watch(paymentServiceProvider),
  );
});

final billsListProvider = StreamProvider<List<Bill>>((ref) {
  return ref.watch(billingServiceProvider).watchBills();
});
