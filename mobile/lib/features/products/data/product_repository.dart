import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/app_database.dart';
import '../../../core/db/database_provider.dart';
import '../../../core/errors/app_exception.dart';

class ProductDraft {
  const ProductDraft({
    required this.name,
    required this.brand,
    required this.category,
    required this.unit,
    required this.packSizeMilli,
    required this.hsn,
    required this.gstRateBp,
    required this.purchasePricePaise,
    required this.sellingPricePaise,
    required this.mrpPaise,
    required this.openingStockMilli,
    required this.reorderLevelMilli,
    this.barcode = '',
    this.imagePath,
  });

  final String name;
  final String brand;
  final String category;
  final String unit;
  final int packSizeMilli;
  final String hsn;
  final int gstRateBp;
  final int purchasePricePaise;
  final int sellingPricePaise;
  final int mrpPaise;
  final int openingStockMilli;
  final int reorderLevelMilli;
  final String barcode;
  final String? imagePath;
}

class ProductRepository {
  ProductRepository(this._db);

  final AppDatabase _db;

  Stream<List<Product>> watchActiveProducts() {
    return (_db.select(_db.products)
          ..where((p) => p.isActive.equals(1))
          ..orderBy([(p) => OrderingTerm.asc(p.name)]))
        .watch();
  }

  Stream<Product?> watchProduct(int id) {
    return (_db.select(
      _db.products,
    )..where((p) => p.id.equals(id))).watchSingleOrNull();
  }

  Stream<List<StockMovement>> watchMovements(int productId) {
    return (_db.select(_db.stockMovements)
          ..where((m) => m.productId.equals(productId))
          ..orderBy([
            (m) => OrderingTerm.desc(m.createdAt),
            (m) => OrderingTerm.desc(m.id),
          ]))
        .watch();
  }

  /// Creates a product and its OPENING stock movement atomically in one DB transaction.
  Future<int> addProduct(ProductDraft draft) async {
    final cleanName = draft.name.trim();
    if (cleanName.isEmpty) {
      throw const AppException('INVALID_NAME', 'Product name is required');
    }
    if (draft.purchasePricePaise < 0 || draft.sellingPricePaise < 0) {
      throw const AppException('INVALID_PRICE', 'Prices cannot be negative');
    }

    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    return _db.transaction(() async {
      final productId = await _db
          .into(_db.products)
          .insert(
            ProductsCompanion.insert(
              name: cleanName,
              brand: Value(draft.brand.trim()),
              category: Value(draft.category.trim()),
              unit: draft.unit.trim().isEmpty ? 'pkt' : draft.unit.trim(),
              packSizeMilli: Value(
                draft.packSizeMilli > 0 ? draft.packSizeMilli : 1000,
              ),
              hsn: Value(draft.hsn.trim()),
              gstRateBp: Value(draft.gstRateBp),
              purchasePricePaise: Value(draft.purchasePricePaise),
              sellingPricePaise: Value(draft.sellingPricePaise),
              mrpPaise: Value(draft.mrpPaise),
              stockMilli: Value(draft.openingStockMilli),
              reorderLevelMilli: Value(draft.reorderLevelMilli),
              barcode: Value(draft.barcode.trim()),
              imagePath: Value(draft.imagePath),
              isActive: const Value(1),
              createdAt: now,
              updatedAt: now,
            ),
          );

      if (draft.openingStockMilli != 0) {
        await _db
            .into(_db.stockMovements)
            .insert(
              StockMovementsCompanion.insert(
                productId: productId,
                type: 'OPENING',
                qtyDeltaMilli: draft.openingStockMilli,
                reason: const Value('Opening stock'),
                createdAt: now,
              ),
            );
      }
      return productId;
    });
  }

  /// Updates product metadata/prices without modifying cached `stock_milli`.
  Future<void> updateProduct(int id, ProductDraft draft) async {
    final cleanName = draft.name.trim();
    if (cleanName.isEmpty) {
      throw const AppException('INVALID_NAME', 'Product name is required');
    }
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    await (_db.update(_db.products)..where((p) => p.id.equals(id))).write(
      ProductsCompanion(
        name: Value(cleanName),
        brand: Value(draft.brand.trim()),
        category: Value(draft.category.trim()),
        unit: Value(draft.unit.trim().isEmpty ? 'pkt' : draft.unit.trim()),
        packSizeMilli: Value(
          draft.packSizeMilli > 0 ? draft.packSizeMilli : 1000,
        ),
        hsn: Value(draft.hsn.trim()),
        gstRateBp: Value(draft.gstRateBp),
        purchasePricePaise: Value(draft.purchasePricePaise),
        sellingPricePaise: Value(draft.sellingPricePaise),
        mrpPaise: Value(draft.mrpPaise),
        reorderLevelMilli: Value(draft.reorderLevelMilli),
        barcode: Value(draft.barcode.trim()),
        imagePath: draft.imagePath != null
            ? Value(draft.imagePath)
            : const Value.absent(),
        updatedAt: Value(now),
      ),
    );
  }

  Future<void> deactivateProduct(int id) async {
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    await (_db.update(_db.products)..where((p) => p.id.equals(id))).write(
      ProductsCompanion(isActive: const Value(0), updatedAt: Value(now)),
    );
  }

  /// Records an ADJUST stock movement and updates `products.stock_milli` in one transaction.
  Future<void> adjustStock({
    required int productId,
    required int qtyDeltaMilli,
    required String reason,
  }) async {
    if (qtyDeltaMilli == 0) {
      throw const AppException('ZERO_ADJUST', 'Quantity change cannot be zero');
    }
    final cleanReason = reason.trim();
    if (cleanReason.isEmpty) {
      throw const AppException('NO_REASON', 'Please provide a reason');
    }
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;

    await _db.transaction(() async {
      final product = await (_db.select(
        _db.products,
      )..where((p) => p.id.equals(productId))).getSingleOrNull();
      if (product == null) {
        throw const AppException('NOT_FOUND', 'Product not found');
      }
      await _db
          .into(_db.stockMovements)
          .insert(
            StockMovementsCompanion.insert(
              productId: productId,
              type: 'ADJUST',
              qtyDeltaMilli: qtyDeltaMilli,
              reason: Value(cleanReason),
              createdAt: now,
            ),
          );
      await (_db.update(
        _db.products,
      )..where((p) => p.id.equals(productId))).write(
        ProductsCompanion(
          stockMilli: Value(product.stockMilli + qtyDeltaMilli),
          updatedAt: Value(now),
        ),
      );
    });
  }

  /// Imports products atomically inside a single transaction.
  Future<int> importProductsBatch(List<ProductDraft> drafts) async {
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    return _db.transaction(() async {
      var count = 0;
      for (final d in drafts) {
        final productId = await _db
            .into(_db.products)
            .insert(
              ProductsCompanion.insert(
                name: d.name.trim(),
                brand: Value(d.brand.trim()),
                category: Value(d.category.trim()),
                unit: d.unit.trim().isEmpty ? 'pkt' : d.unit.trim(),
                packSizeMilli: Value(
                  d.packSizeMilli > 0 ? d.packSizeMilli : 1000,
                ),
                hsn: Value(d.hsn.trim()),
                gstRateBp: Value(d.gstRateBp),
                purchasePricePaise: Value(d.purchasePricePaise),
                sellingPricePaise: Value(d.sellingPricePaise),
                mrpPaise: Value(d.mrpPaise),
                stockMilli: Value(d.openingStockMilli),
                reorderLevelMilli: Value(d.reorderLevelMilli),
                isActive: const Value(1),
                createdAt: now,
                updatedAt: now,
              ),
            );
        if (d.openingStockMilli != 0) {
          await _db
              .into(_db.stockMovements)
              .insert(
                StockMovementsCompanion.insert(
                  productId: productId,
                  type: 'OPENING',
                  qtyDeltaMilli: d.openingStockMilli,
                  reason: const Value('CSV import'),
                  createdAt: now,
                ),
              );
        }
        count++;
      }
      return count;
    });
  }
}

final productRepositoryProvider = Provider<ProductRepository>((ref) {
  return ProductRepository(ref.watch(appDatabaseProvider));
});

final activeProductsProvider = StreamProvider<List<Product>>((ref) {
  return ref.watch(productRepositoryProvider).watchActiveProducts();
});
