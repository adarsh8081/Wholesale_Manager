import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/app_database.dart';
import '../../../core/db/database_provider.dart';

class IntegrityIssue {
  const IntegrityIssue({
    required this.kind,
    required this.description,
    required this.entityId,
    required this.cachedValue,
    required this.computedValue,
  });

  final String kind;
  final String description;
  final int entityId;
  final int cachedValue;
  final int computedValue;
}

class IntegrityReport {
  const IntegrityReport({
    required this.issues,
    required this.productCount,
    required this.customerCount,
    required this.billCount,
    required this.paymentCount,
  });

  final List<IntegrityIssue> issues;
  final int productCount;
  final int customerCount;
  final int billCount;
  final int paymentCount;

  bool get isHealthy => issues.isEmpty;
}

/// Checks and repairs cached invariants defined in `docs/05-schema.md`.
class IntegrityService {
  IntegrityService(this._db);

  final AppDatabase _db;

  Future<IntegrityReport> runCheck() async {
    final issues = <IntegrityIssue>[];

    final products = await _db.select(_db.products).get();
    final movements = await _db.select(_db.stockMovements).get();
    for (final p in products) {
      final sum = movements
          .where((m) => m.productId == p.id)
          .fold<int>(0, (acc, m) => acc + m.qtyDeltaMilli);
      if (p.stockMilli != sum) {
        issues.add(
          IntegrityIssue(
            kind: 'STOCK_MISMATCH',
            description: 'Stock cache mismatch for ${p.name}',
            entityId: p.id,
            cachedValue: p.stockMilli,
            computedValue: sum,
          ),
        );
      }
    }

    final bills = await _db.select(_db.bills).get();
    final allocations = await (_db.select(
      _db.paymentAllocations,
    )..where((a) => a.isVoid.equals(0))).get();
    for (final b in bills) {
      final expectedPaid = b.status == 'CANCELLED'
          ? 0
          : allocations
                .where((a) => a.billId == b.id)
                .fold<int>(0, (acc, a) => acc + a.amountPaise);
      if (b.paidPaise != expectedPaid) {
        issues.add(
          IntegrityIssue(
            kind: 'BILL_PAID_MISMATCH',
            description: 'Paid cache mismatch on ${b.billNo}',
            entityId: b.id,
            cachedValue: b.paidPaise,
            computedValue: expectedPaid,
          ),
        );
      }
      final expectedTotal =
          b.subtotalPaise - b.discountPaise + b.taxPaise + b.roundOffPaise;
      if (b.totalPaise != expectedTotal) {
        issues.add(
          IntegrityIssue(
            kind: 'BILL_TOTAL_MISMATCH',
            description: 'Total mismatch on ${b.billNo}',
            entityId: b.id,
            cachedValue: b.totalPaise,
            computedValue: expectedTotal,
          ),
        );
      }
    }

    final customers = await _db.select(_db.customers).get();
    final payments = await _db.select(_db.payments).get();

    return IntegrityReport(
      issues: issues,
      productCount: products.length,
      customerCount: customers.length,
      billCount: bills.length,
      paymentCount: payments.length,
    );
  }

  /// Recomputes cached `products.stock_milli` and `bills.paid_paise` / `status` from ledger tables.
  Future<int> fixCachedValues() async {
    return _db.transaction(() async {
      var fixed = 0;
      final products = await _db.select(_db.products).get();
      final movements = await _db.select(_db.stockMovements).get();
      for (final p in products) {
        final sum = movements
            .where((m) => m.productId == p.id)
            .fold<int>(0, (acc, m) => acc + m.qtyDeltaMilli);
        if (p.stockMilli != sum) {
          await (_db.update(_db.products)..where((x) => x.id.equals(p.id)))
              .write(ProductsCompanion(stockMilli: Value(sum)));
          fixed++;
        }
      }

      final bills = await _db.select(_db.bills).get();
      final allocations = await (_db.select(
        _db.paymentAllocations,
      )..where((a) => a.isVoid.equals(0))).get();
      for (final b in bills) {
        final sum = b.status == 'CANCELLED'
            ? 0
            : allocations
                  .where((a) => a.billId == b.id)
                  .fold<int>(0, (acc, a) => acc + a.amountPaise);
        final nextStatus = b.status == 'CANCELLED'
            ? 'CANCELLED'
            : sum >= b.totalPaise
            ? 'PAID'
            : sum > 0
            ? 'PARTIAL'
            : 'UNPAID';
        if (b.paidPaise != sum || b.status != nextStatus) {
          await (_db.update(_db.bills)..where((x) => x.id.equals(b.id))).write(
            BillsCompanion(paidPaise: Value(sum), status: Value(nextStatus)),
          );
          fixed++;
        }
      }
      return fixed;
    });
  }

  Future<List<ErrorLogData>> recentErrors() {
    return (_db.select(_db.errorLog)
          ..orderBy([
            (e) => OrderingTerm.desc(e.at),
            (e) => OrderingTerm.desc(e.id),
          ])
          ..limit(50))
        .get();
  }
}

final integrityServiceProvider = Provider<IntegrityService>((ref) {
  return IntegrityService(ref.watch(appDatabaseProvider));
});
