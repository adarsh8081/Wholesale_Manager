import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/app_database.dart';
import '../../../core/db/database_provider.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/money.dart';

enum ReportPeriod { today, week, month, fy }

class TopProductRow {
  const TopProductRow({
    required this.productName,
    required this.unit,
    required this.qtyMilli,
    required this.salesPaise,
    required this.profitPaise,
  });

  final String productName;
  final String unit;
  final int qtyMilli;
  final int salesPaise;
  final int profitPaise;
}

class TopCustomerRow {
  const TopCustomerRow({
    required this.customerName,
    required this.billCount,
    required this.salesPaise,
  });

  final String customerName;
  final int billCount;
  final int salesPaise;
}

class BrandSalesRow {
  const BrandSalesRow({required this.brand, required this.salesPaise});
  final String brand;
  final int salesPaise;
}

class DailySalesPoint {
  const DailySalesPoint({required this.dateMs, required this.totalPaise});
  final int dateMs;
  final int totalPaise;
}

class ReportData {
  const ReportData({
    required this.fromEpochMs,
    required this.toEpochMs,
    required this.netSalesPaise,
    required this.costOfGoodsPaise,
    required this.grossProfitPaise,
    required this.stockValuationPaise,
    required this.bills,
    required this.topProducts,
    required this.topCustomers,
    required this.brandSales,
    required this.dailySeries,
  });

  final int fromEpochMs;
  final int toEpochMs;
  final int netSalesPaise;
  final int costOfGoodsPaise;
  final int grossProfitPaise;
  final int stockValuationPaise;
  final List<Bill> bills;
  final List<TopProductRow> topProducts;
  final List<TopCustomerRow> topCustomers;
  final List<BrandSalesRow> brandSales;
  final List<DailySalesPoint> dailySeries;
}

class ReportService {
  ReportService(this._db);

  final AppDatabase _db;

  Future<ReportData> generate(ReportPeriod period, {DateTime? now}) async {
    final current = now ?? DateTime.now();
    final todayMs = AppDates.toUtcDayEpochMs(current);
    final DateTime fromDate;
    switch (period) {
      case ReportPeriod.today:
        fromDate = DateTime(current.year, current.month, current.day);
      case ReportPeriod.week:
        fromDate = DateTime(
          current.year,
          current.month,
          current.day,
        ).subtract(const Duration(days: 6));
      case ReportPeriod.month:
        fromDate = DateTime(current.year, current.month, 1);
      case ReportPeriod.fy:
        final fyStartYear = current.month >= 4
            ? current.year
            : current.year - 1;
        fromDate = DateTime(fyStartYear, 4, 1);
    }
    final fromMs = AppDates.toUtcDayEpochMs(fromDate);

    final bills =
        await (_db.select(_db.bills)
              ..where(
                (b) =>
                    b.status.equals('CANCELLED').not() &
                    b.billDate.isBiggerOrEqualValue(fromMs) &
                    b.billDate.isSmallerOrEqualValue(todayMs),
              )
              ..orderBy([(b) => OrderingTerm.desc(b.billDate)]))
            .get();

    final netSales = bills.fold<int>(
      0,
      (sum, b) => sum + b.subtotalPaise - b.discountPaise,
    );

    final itemRows = await _db
        .customSelect(
          '''
      SELECT bi.product_id, bi.product_name, bi.unit, bi.qty_milli,
             bi.cost_paise, bi.taxable_paise, bi.line_total_paise,
             COALESCE(p.brand, '') AS brand
      FROM bill_items bi
      JOIN bills b ON b.id = bi.bill_id
      LEFT JOIN products p ON p.id = bi.product_id
      WHERE b.status != 'CANCELLED' AND b.bill_date >= ? AND b.bill_date <= ?
      ''',
          variables: [Variable.withInt(fromMs), Variable.withInt(todayMs)],
        )
        .get();

    var totalCost = 0;
    final prodAgg =
        <int, ({String name, String unit, int qty, int sales, int profit})>{};
    final brandAgg = <String, int>{};

    for (final r in itemRows) {
      final pid = r.read<int>('product_id');
      final pname = r.read<String>('product_name');
      final unit = r.read<String>('unit');
      final qty = r.read<int>('qty_milli');
      final cost = r.read<int>('cost_paise');
      final taxable = r.read<int>('taxable_paise');
      final lineTotal = r.read<int>('line_total_paise');
      final brand = r.read<String>('brand').trim();

      final lineCost = mulRound(qty, cost);
      totalCost += lineCost;

      final prev =
          prodAgg[pid] ??
          (name: pname, unit: unit, qty: 0, sales: 0, profit: 0);
      prodAgg[pid] = (
        name: pname,
        unit: unit,
        qty: prev.qty + qty,
        sales: prev.sales + lineTotal,
        profit: prev.profit + (taxable - lineCost),
      );

      final brandKey = brand.isEmpty ? 'Other' : brand;
      brandAgg[brandKey] = (brandAgg[brandKey] ?? 0) + lineTotal;
    }

    final topProducts =
        prodAgg.values
            .map(
              (v) => TopProductRow(
                productName: v.name,
                unit: v.unit,
                qtyMilli: v.qty,
                salesPaise: v.sales,
                profitPaise: v.profit,
              ),
            )
            .toList()
          ..sort((a, b) => b.salesPaise.compareTo(a.salesPaise));

    final brandSales =
        brandAgg.entries
            .map((e) => BrandSalesRow(brand: e.key, salesPaise: e.value))
            .toList()
          ..sort((a, b) => b.salesPaise.compareTo(a.salesPaise));

    final custRows = await _db
        .customSelect(
          '''
      SELECT c.name, c.shop_name, COUNT(b.id) AS cnt, SUM(b.total_paise) AS total
      FROM bills b
      JOIN customers c ON c.id = b.customer_id
      WHERE b.status != 'CANCELLED' AND b.bill_date >= ? AND b.bill_date <= ?
      GROUP BY b.customer_id
      ORDER BY total DESC
      ''',
          variables: [Variable.withInt(fromMs), Variable.withInt(todayMs)],
        )
        .get();

    final topCustomers = custRows
        .map(
          (r) => TopCustomerRow(
            customerName:
                (r.readNullable<String>('shop_name')?.isNotEmpty == true)
                ? r.read<String>('shop_name')
                : r.read<String>('name'),
            billCount: r.read<int>('cnt'),
            salesPaise: r.read<int>('total'),
          ),
        )
        .toList();

    final stockValRows = await _db
        .customSelect(
          'SELECT stock_milli, purchase_price_paise FROM products WHERE is_active = 1',
        )
        .get();
    final stockValuation = stockValRows.fold<int>(
      0,
      (sum, r) =>
          sum +
          mulRound(
            r.read<int>('stock_milli'),
            r.read<int>('purchase_price_paise'),
          ),
    );

    final dailyMap = <int, int>{};
    for (final b in bills) {
      dailyMap[b.billDate] = (dailyMap[b.billDate] ?? 0) + b.totalPaise;
    }
    final dailySeries =
        dailyMap.entries
            .map((e) => DailySalesPoint(dateMs: e.key, totalPaise: e.value))
            .toList()
          ..sort((a, b) => a.dateMs.compareTo(b.dateMs));

    return ReportData(
      fromEpochMs: fromMs,
      toEpochMs: todayMs,
      netSalesPaise: netSales,
      costOfGoodsPaise: totalCost,
      grossProfitPaise: netSales - totalCost,
      stockValuationPaise: stockValuation,
      bills: bills,
      topProducts: topProducts,
      topCustomers: topCustomers,
      brandSales: brandSales,
      dailySeries: dailySeries,
    );
  }
}

final reportServiceProvider = Provider<ReportService>((ref) {
  return ReportService(ref.watch(appDatabaseProvider));
});
