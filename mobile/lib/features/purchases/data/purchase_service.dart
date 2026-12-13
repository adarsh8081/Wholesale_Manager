import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/app_database.dart';
import '../../../core/db/database_provider.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/money.dart';

class SupplierDraft {
  const SupplierDraft({
    required this.name,
    this.phone = '',
    this.address = '',
    this.gstin = '',
    this.openingPayablePaise = 0,
    this.notes = '',
  });

  final String name;
  final String phone;
  final String address;
  final String gstin;
  final int openingPayablePaise;
  final String notes;
}

class PurchaseLineDraft {
  const PurchaseLineDraft({
    required this.productId,
    required this.qtyMilli,
    required this.costPaise,
  });

  final int productId;
  final int qtyMilli;
  final int costPaise;
}

class PurchaseService {
  PurchaseService(this._db);

  final AppDatabase _db;

  Stream<List<Supplier>> watchSuppliers() {
    return (_db.select(_db.suppliers)
          ..where((s) => s.isActive.equals(1))
          ..orderBy([(s) => OrderingTerm.asc(s.name)]))
        .watch();
  }

  Stream<List<Purchase>> watchPurchases() {
    return (_db.select(_db.purchases)..orderBy([
          (p) => OrderingTerm.desc(p.purchaseDate),
          (p) => OrderingTerm.desc(p.id),
        ]))
        .watch();
  }

  Future<int> upsertSupplier(SupplierDraft draft, {int? id}) async {
    final cleanName = draft.name.trim();
    if (cleanName.isEmpty) {
      throw const AppException('INVALID_NAME', 'Supplier name is required');
    }
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    if (id == null) {
      return _db
          .into(_db.suppliers)
          .insert(
            SuppliersCompanion.insert(
              name: cleanName,
              phone: Value(draft.phone.trim()),
              address: Value(draft.address.trim()),
              gstin: Value(draft.gstin.trim().toUpperCase()),
              openingPayablePaise: Value(draft.openingPayablePaise),
              notes: Value(draft.notes.trim()),
              isActive: const Value(1),
              createdAt: now,
              updatedAt: now,
            ),
          );
    }
    await (_db.update(_db.suppliers)..where((s) => s.id.equals(id))).write(
      SuppliersCompanion(
        name: Value(cleanName),
        phone: Value(draft.phone.trim()),
        address: Value(draft.address.trim()),
        gstin: Value(draft.gstin.trim().toUpperCase()),
        openingPayablePaise: Value(draft.openingPayablePaise),
        notes: Value(draft.notes.trim()),
        updatedAt: Value(now),
      ),
    );
    return id;
  }

  /// Records a purchase atomically: inserts PURCHASE movements, increases stock, updates cost price.
  Future<int> createPurchase({
    int? supplierId,
    String invoiceNo = '',
    DateTime? purchaseDate,
    int paidPaise = 0,
    String notes = '',
    String? attachmentPath,
    required List<PurchaseLineDraft> lines,
  }) async {
    if (lines.isEmpty) {
      throw const AppException('EMPTY_PURCHASE', 'Add at least one item');
    }
    if (paidPaise < 0) {
      throw const AppException(
        'INVALID_PAID',
        'Paid amount cannot be negative',
      );
    }

    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    final dateMs = AppDates.toUtcDayEpochMs(purchaseDate ?? DateTime.now());

    return _db.transaction(() async {
      var total = 0;
      for (final l in lines) {
        if (l.qtyMilli <= 0 || l.costPaise < 0) {
          throw const AppException('INVALID_LINE', 'Invalid quantity or cost');
        }
        total += mulRound(l.qtyMilli, l.costPaise);
      }
      if (paidPaise > total) {
        throw const AppException(
          'PAYMENT_EXCEEDS_TOTAL',
          'Paid amount exceeds total',
        );
      }

      final purchaseId = await _db
          .into(_db.purchases)
          .insert(
            PurchasesCompanion.insert(
              supplierId: Value(supplierId),
              invoiceNo: Value(invoiceNo.trim()),
              purchaseDate: dateMs,
              totalPaise: total,
              paidPaise: Value(paidPaise),
              status: const Value('ACTIVE'),
              notes: Value(notes.trim()),
              attachmentPath: Value(attachmentPath),
              createdAt: now,
            ),
          );

      for (final l in lines) {
        final product = await (_db.select(
          _db.products,
        )..where((p) => p.id.equals(l.productId))).getSingleOrNull();
        if (product == null) {
          throw const AppException('PRODUCT_NOT_FOUND', 'Product not found');
        }
        final lineTotal = mulRound(l.qtyMilli, l.costPaise);
        await _db
            .into(_db.purchaseItems)
            .insert(
              PurchaseItemsCompanion.insert(
                purchaseId: purchaseId,
                productId: l.productId,
                qtyMilli: l.qtyMilli,
                costPaise: l.costPaise,
                lineTotalPaise: lineTotal,
              ),
            );
        await _db
            .into(_db.stockMovements)
            .insert(
              StockMovementsCompanion.insert(
                productId: l.productId,
                type: 'PURCHASE',
                qtyDeltaMilli: l.qtyMilli,
                refType: const Value('purchase'),
                refId: Value(purchaseId),
                createdAt: now,
              ),
            );
        await (_db.update(
          _db.products,
        )..where((p) => p.id.equals(l.productId))).write(
          ProductsCompanion(
            stockMilli: Value(product.stockMilli + l.qtyMilli),
            purchasePricePaise: Value(l.costPaise),
            updatedAt: Value(now),
          ),
        );
      }

      return purchaseId;
    });
  }

  /// Soft-cancels a purchase and adds reversing PURCHASE_CANCEL movements.
  Future<void> cancelPurchase(int purchaseId, String reason) async {
    final cleanReason = reason.trim();
    if (cleanReason.isEmpty) {
      throw const AppException('NO_REASON', 'Enter a cancellation reason');
    }
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    await _db.transaction(() async {
      final purchase = await (_db.select(
        _db.purchases,
      )..where((p) => p.id.equals(purchaseId))).getSingleOrNull();
      if (purchase == null) {
        throw const AppException('NOT_FOUND', 'Purchase not found');
      }
      if (purchase.status == 'CANCELLED') {
        throw const AppException(
          'ALREADY_CANCELLED',
          'Purchase already cancelled',
        );
      }
      final items = await (_db.select(
        _db.purchaseItems,
      )..where((i) => i.purchaseId.equals(purchaseId))).get();
      for (final item in items) {
        final product = await (_db.select(
          _db.products,
        )..where((p) => p.id.equals(item.productId))).getSingle();
        await _db
            .into(_db.stockMovements)
            .insert(
              StockMovementsCompanion.insert(
                productId: item.productId,
                type: 'PURCHASE_CANCEL',
                qtyDeltaMilli: -item.qtyMilli,
                refType: const Value('purchase'),
                refId: Value(purchaseId),
                reason: Value(cleanReason),
                createdAt: now,
              ),
            );
        await (_db.update(
          _db.products,
        )..where((p) => p.id.equals(item.productId))).write(
          ProductsCompanion(
            stockMilli: Value(product.stockMilli - item.qtyMilli),
            updatedAt: Value(now),
          ),
        );
      }
      await (_db.update(_db.purchases)..where((p) => p.id.equals(purchaseId)))
          .write(const PurchasesCompanion(status: Value('CANCELLED')));
    });
  }
}

final purchaseServiceProvider = Provider<PurchaseService>((ref) {
  return PurchaseService(ref.watch(appDatabaseProvider));
});

final suppliersListProvider = StreamProvider<List<Supplier>>((ref) {
  return ref.watch(purchaseServiceProvider).watchSuppliers();
});

final purchasesListProvider = StreamProvider<List<Purchase>>((ref) {
  return ref.watch(purchaseServiceProvider).watchPurchases();
});
