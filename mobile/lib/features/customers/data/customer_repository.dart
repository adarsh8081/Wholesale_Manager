import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/app_database.dart';
import '../../../core/db/database_provider.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/utils/dates.dart';
import '../domain/customer_models.dart';

class CustomerDraft {
  const CustomerDraft({
    required this.name,
    this.shopName = '',
    this.phone = '',
    this.address = '',
    this.area = '',
    this.gstin = '',
    this.creditLimitPaise = 0,
    this.openingBalancePaise = 0,
    this.notes = '',
  });

  final String name;
  final String shopName;
  final String phone;
  final String address;
  final String area;
  final String gstin;
  final int creditLimitPaise;
  final int openingBalancePaise;
  final String notes;
}

class CustomerItemAggregate {
  const CustomerItemAggregate({
    required this.productName,
    required this.unit,
    required this.qtyMilli,
    required this.totalPaise,
  });

  final String productName;
  final String unit;
  final int qtyMilli;
  final int totalPaise;
}

class CustomerMonthlyTotal {
  const CustomerMonthlyTotal({
    required this.monthKey,
    required this.totalPaise,
    required this.billCount,
  });

  final String monthKey;
  final int totalPaise;
  final int billCount;
}

class CustomerRepository {
  CustomerRepository(this._db);

  final AppDatabase _db;

  /// Reactively computes balance, overdue amount, and 6-bucket ageing for all active customers.
  Stream<List<CustomerSummary>> watchCustomerSummaries() {
    final query = _db.select(_db.customers)
      ..where((c) => c.isActive.equals(1))
      ..orderBy([(c) => OrderingTerm.asc(c.name)]);

    return query.watch().asyncMap((customers) async {
      final bills = await (_db.select(
        _db.bills,
      )..where((b) => b.status.equals('CANCELLED').not())).get();
      final payments = await (_db.select(
        _db.payments,
      )..where((p) => p.isVoid.equals(0))).get();
      final todayEpoch = AppDates.toUtcDayEpochMs(DateTime.now());

      return customers.map((c) {
        final cBills = bills.where((b) => b.customerId == c.id).toList();
        final cPayments = payments.where((p) => p.customerId == c.id).toList();
        final totalBills = cBills.fold<int>(0, (sum, b) => sum + b.totalPaise);
        final totalPayments = cPayments.fold<int>(
          0,
          (sum, p) => sum + p.amountPaise,
        );
        final bal = c.openingBalancePaise + totalBills - totalPayments;
        final ageing = computeAgeing(
          openingBalancePaise: c.openingBalancePaise,
          activeBills: cBills,
          totalNonVoidPaymentsPaise: totalPayments,
          todayEpochMs: todayEpoch,
        );
        return CustomerSummary(
          customer: c,
          balancePaise: bal,
          overduePaise: ageing.totalOverduePaise,
          ageing: ageing,
        );
      }).toList();
    });
  }

  Future<int> addCustomer(CustomerDraft draft) async {
    final cleanName = draft.name.trim();
    if (cleanName.isEmpty) {
      throw const AppException('INVALID_NAME', 'Customer name is required');
    }
    final cleanPhone = draft.phone.trim();
    if (cleanPhone.isNotEmpty &&
        !RegExp(r'^\d{10}$')
            .hasMatch(cleanPhone.replaceAll(RegExp(r'\s+'), ''))) {
      throw const AppException(
        'INVALID_PHONE',
        'Enter a 10-digit phone number',
      );
    }
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    return _db
        .into(_db.customers)
        .insert(
          CustomersCompanion.insert(
            name: cleanName,
            shopName: Value(draft.shopName.trim()),
            phone: Value(cleanPhone),
            address: Value(draft.address.trim()),
            area: Value(draft.area.trim()),
            gstin: Value(draft.gstin.trim().toUpperCase()),
            creditLimitPaise: Value(draft.creditLimitPaise),
            openingBalancePaise: Value(draft.openingBalancePaise),
            notes: Value(draft.notes.trim()),
            isActive: const Value(1),
            createdAt: now,
            updatedAt: now,
          ),
        );
  }

  Future<void> updateCustomer(int id, CustomerDraft draft) async {
    final cleanName = draft.name.trim();
    if (cleanName.isEmpty) {
      throw const AppException('INVALID_NAME', 'Customer name is required');
    }
    final cleanPhone = draft.phone.trim();
    if (cleanPhone.isNotEmpty &&
        !RegExp(r'^\d{10}$')
            .hasMatch(cleanPhone.replaceAll(RegExp(r'\s+'), ''))) {
      throw const AppException(
        'INVALID_PHONE',
        'Enter a 10-digit phone number',
      );
    }
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    await (_db.update(_db.customers)..where((c) => c.id.equals(id))).write(
      CustomersCompanion(
        name: Value(cleanName),
        shopName: Value(draft.shopName.trim()),
        phone: Value(cleanPhone),
        address: Value(draft.address.trim()),
        area: Value(draft.area.trim()),
        gstin: Value(draft.gstin.trim().toUpperCase()),
        creditLimitPaise: Value(draft.creditLimitPaise),
        openingBalancePaise: Value(draft.openingBalancePaise),
        notes: Value(draft.notes.trim()),
        updatedAt: Value(now),
      ),
    );
  }

  Future<void> deactivateCustomer(int id) async {
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    await (_db.update(_db.customers)..where((c) => c.id.equals(id))).write(
      CustomersCompanion(isActive: const Value(0), updatedAt: Value(now)),
    );
  }

  Future<List<Bill>> getCustomerBills(int customerId) {
    return (_db.select(_db.bills)
          ..where((b) => b.customerId.equals(customerId))
          ..orderBy([
            (b) => OrderingTerm.desc(b.billDate),
            (b) => OrderingTerm.desc(b.id),
          ]))
        .get();
  }

  Future<List<Payment>> getCustomerPayments(int customerId) {
    return (_db.select(_db.payments)
          ..where((p) => p.customerId.equals(customerId))
          ..orderBy([
            (p) => OrderingTerm.desc(p.paidOn),
            (p) => OrderingTerm.desc(p.id),
          ]))
        .get();
  }

  Future<List<CustomerItemAggregate>> getCustomerTopItems(
    int customerId,
  ) async {
    final rows = await _db
        .customSelect(
          '''
      SELECT bi.product_name, bi.unit,
             SUM(bi.qty_milli) AS total_qty,
             SUM(bi.line_total_paise) AS total_amount
      FROM bill_items bi
      JOIN bills b ON b.id = bi.bill_id
      WHERE b.customer_id = ? AND b.status != 'CANCELLED'
      GROUP BY bi.product_id, bi.product_name, bi.unit
      ORDER BY total_amount DESC
      ''',
          variables: [Variable.withInt(customerId)],
        )
        .get();

    return rows
        .map(
          (r) => CustomerItemAggregate(
            productName: r.read<String>('product_name'),
            unit: r.read<String>('unit'),
            qtyMilli: r.read<int>('total_qty'),
            totalPaise: r.read<int>('total_amount'),
          ),
        )
        .toList();
  }

  Future<List<CustomerMonthlyTotal>> getCustomerMonthlyPurchases(
    int customerId,
  ) async {
    final bills =
        await (_db.select(_db.bills)
              ..where(
                (b) =>
                    b.customerId.equals(customerId) &
                    b.status.equals('CANCELLED').not(),
              )
              ..orderBy([(b) => OrderingTerm.desc(b.billDate)]))
            .get();

    final grouped = <String, ({int total, int count})>{};
    for (final b in bills) {
      final d = AppDates.fromEpochMs(b.billDate);
      final key = '${d.year}-${d.month.toString().padLeft(2, '0')}';
      final prev = grouped[key] ?? (total: 0, count: 0);
      grouped[key] = (total: prev.total + b.totalPaise, count: prev.count + 1);
    }

    return grouped.entries
        .map(
          (e) => CustomerMonthlyTotal(
            monthKey: e.key,
            totalPaise: e.value.total,
            billCount: e.value.count,
          ),
        )
        .toList();
  }

  Future<int> importCustomersBatch(List<CustomerDraft> drafts) async {
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    return _db.transaction(() async {
      var count = 0;
      for (final d in drafts) {
        await _db
            .into(_db.customers)
            .insert(
              CustomersCompanion.insert(
                name: d.name.trim(),
                shopName: Value(d.shopName.trim()),
                phone: Value(d.phone.trim()),
                address: Value(d.address.trim()),
                area: Value(d.area.trim()),
                gstin: Value(d.gstin.trim().toUpperCase()),
                creditLimitPaise: Value(d.creditLimitPaise),
                openingBalancePaise: Value(d.openingBalancePaise),
                notes: Value(d.notes.trim()),
                isActive: const Value(1),
                createdAt: now,
                updatedAt: now,
              ),
            );
        count++;
      }
      return count;
    });
  }
}

final customerRepositoryProvider = Provider<CustomerRepository>((ref) {
  return CustomerRepository(ref.watch(appDatabaseProvider));
});

final customerSummariesProvider = StreamProvider<List<CustomerSummary>>((ref) {
  return ref.watch(customerRepositoryProvider).watchCustomerSummaries();
});
