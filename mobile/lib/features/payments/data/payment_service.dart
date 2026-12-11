import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/app_database.dart';
import '../../../core/db/database_provider.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/utils/dates.dart';
import '../domain/payment_allocator.dart';

class PaymentService {
  PaymentService(this._db);

  final AppDatabase _db;

  /// Records a payment and allocates it FIFO (or to [preferBillId] first) inside one transaction.
  Future<int> record({
    required int customerId,
    required int amountPaise,
    required String mode,
    DateTime? paidOn,
    int? preferBillId,
    String reference = '',
    String notes = '',
  }) {
    return _db.transaction(() {
      return recordInTxn(
        customerId: customerId,
        amountPaise: amountPaise,
        mode: mode,
        paidOn: paidOn,
        preferBillId: preferBillId,
        reference: reference,
        notes: notes,
      );
    });
  }

  /// Executes payment recording inside an already-open DB transaction.
  Future<int> recordInTxn({
    required int customerId,
    required int amountPaise,
    required String mode,
    DateTime? paidOn,
    int? preferBillId,
    String reference = '',
    String notes = '',
  }) async {
    if (amountPaise <= 0) {
      throw const AppException(
        'INVALID_PAYMENT',
        'Payment amount must be greater than zero',
      );
    }
    const validModes = {'CASH', 'UPI', 'CHEQUE', 'BANK'};
    if (!validModes.contains(mode)) {
      throw const AppException('INVALID_MODE', 'Select a valid payment mode');
    }
    final customer = await (_db.select(
      _db.customers,
    )..where((c) => c.id.equals(customerId))).getSingleOrNull();
    if (customer == null) {
      throw const AppException('CUSTOMER_NOT_FOUND', 'Customer not found');
    }

    final paidDateMs = AppDates.toUtcDayEpochMs(paidOn ?? DateTime.now());
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;

    final paymentId = await _db
        .into(_db.payments)
        .insert(
          PaymentsCompanion.insert(
            customerId: customerId,
            amountPaise: amountPaise,
            mode: Value(mode),
            paidOn: paidDateMs,
            reference: Value(reference.trim()),
            notes: Value(notes.trim()),
            isVoid: const Value(0),
            createdAt: now,
          ),
        );

    final openBills =
        await (_db.select(_db.bills)
              ..where(
                (b) =>
                    b.customerId.equals(customerId) &
                    b.status.equals('CANCELLED').not() &
                    b.paidPaise.isSmallerThan(b.totalPaise),
              )
              ..orderBy([
                (b) => OrderingTerm.asc(b.billDate),
                (b) => OrderingTerm.asc(b.id),
              ]))
            .get();

    final plan = planAllocation(
      amountPaise,
      openBills
          .map(
            (b) => OpenBillRef(
              billId: b.id,
              billNo: b.billNo,
              duePaise: b.totalPaise - b.paidPaise,
              billDate: b.billDate,
            ),
          )
          .toList(),
      preferBillId: preferBillId,
    );

    for (final alloc in plan.allocations) {
      await _db
          .into(_db.paymentAllocations)
          .insert(
            PaymentAllocationsCompanion.insert(
              paymentId: paymentId,
              billId: alloc.billId,
              amountPaise: alloc.amountPaise,
              isVoid: const Value(0),
            ),
          );
      final target = openBills.firstWhere((b) => b.id == alloc.billId);
      final newPaid = target.paidPaise + alloc.amountPaise;
      final newStatus = newPaid >= target.totalPaise ? 'PAID' : 'PARTIAL';
      await (_db.update(_db.bills)..where((b) => b.id.equals(target.id))).write(
        BillsCompanion(paidPaise: Value(newPaid), status: Value(newStatus)),
      );
    }

    return paymentId;
  }

  /// Voids a payment without deleting it, voids its allocations, and recomputes affected bills.
  Future<void> voidPayment(int paymentId, String reason) async {
    final cleanReason = reason.trim();
    if (cleanReason.isEmpty) {
      throw const AppException(
        'NO_REASON',
        'Please enter a reason for voiding',
      );
    }

    await _db.transaction(() async {
      final payment = await (_db.select(
        _db.payments,
      )..where((p) => p.id.equals(paymentId))).getSingleOrNull();
      if (payment == null) {
        throw const AppException('NOT_FOUND', 'Payment not found');
      }
      if (payment.isVoid == 1) {
        throw const AppException('ALREADY_VOID', 'Payment is already void');
      }

      await (_db.update(
        _db.payments,
      )..where((p) => p.id.equals(paymentId))).write(
        PaymentsCompanion(
          isVoid: const Value(1),
          voidReason: Value(cleanReason),
        ),
      );

      await reallocateCustomerPaymentsInTxn(payment.customerId);
    });
  }

  /// Voids all allocations for [customerId] and deterministically re-allocates active payments FIFO.
  Future<void> reallocateCustomerPaymentsInTxn(int customerId) async {
    final customerBills =
        await (_db.select(_db.bills)
              ..where(
                (b) =>
                    b.customerId.equals(customerId) &
                    b.status.equals('CANCELLED').not(),
              )
              ..orderBy([
                (b) => OrderingTerm.asc(b.billDate),
                (b) => OrderingTerm.asc(b.id),
              ]))
            .get();

    final customerPayments =
        await (_db.select(_db.payments)
              ..where((p) => p.customerId.equals(customerId))
              ..orderBy([
                (p) => OrderingTerm.asc(p.paidOn),
                (p) => OrderingTerm.asc(p.id),
              ]))
            .get();

    final paymentIds = customerPayments.map((p) => p.id).toList();
    if (paymentIds.isNotEmpty) {
      await (_db.update(_db.paymentAllocations)
            ..where((a) => a.paymentId.isIn(paymentIds)))
          .write(const PaymentAllocationsCompanion(isVoid: Value(1)));
    }

    final paidByBill = <int, int>{for (final b in customerBills) b.id: 0};

    for (final p in customerPayments.where((x) => x.isVoid == 0)) {
      final openRefs = customerBills
          .where((b) => (paidByBill[b.id] ?? 0) < b.totalPaise)
          .map(
            (b) => OpenBillRef(
              billId: b.id,
              billNo: b.billNo,
              duePaise: b.totalPaise - (paidByBill[b.id] ?? 0),
              billDate: b.billDate,
            ),
          )
          .toList();

      // If payment reference matches an open bill number, prioritize that bill.
      final preferred = customerBills
          .where(
            (b) =>
                b.billNo == p.reference &&
                (paidByBill[b.id] ?? 0) < b.totalPaise,
          )
          .map((b) => b.id)
          .firstOrNull;

      final plan = planAllocation(
        p.amountPaise,
        openRefs,
        preferBillId: preferred,
      );
      for (final alloc in plan.allocations) {
        await _db
            .into(_db.paymentAllocations)
            .insert(
              PaymentAllocationsCompanion.insert(
                paymentId: p.id,
                billId: alloc.billId,
                amountPaise: alloc.amountPaise,
                isVoid: const Value(0),
              ),
            );
        paidByBill[alloc.billId] =
            (paidByBill[alloc.billId] ?? 0) + alloc.amountPaise;
      }
    }

    for (final b in customerBills) {
      final paid = paidByBill[b.id] ?? 0;
      final status = paid >= b.totalPaise
          ? 'PAID'
          : paid > 0
          ? 'PARTIAL'
          : 'UNPAID';
      await (_db.update(_db.bills)..where((x) => x.id.equals(b.id))).write(
        BillsCompanion(paidPaise: Value(paid), status: Value(status)),
      );
    }
  }
}

final paymentServiceProvider = Provider<PaymentService>((ref) {
  return PaymentService(ref.watch(appDatabaseProvider));
});
