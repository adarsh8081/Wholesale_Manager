---
title: 07 — Low-Level Design
status: v1
---

# 07 — LLD
## Core value types (`core/utils`)
```dart
@immutable class Money { final int paise; const Money(this.paise);
  Money operator +(Money o)=>Money(paise+o.paise); Money operator -(Money o)=>Money(paise-o.paise);
  static Money parse(String rupees);  // "1,250.50" -> 125050, rejects >2 decimals
  String format();                    // "₹1,250.50" Indian grouping
}
@immutable class Qty { final int milli; /* parse("1.5") -> 1500, format by unit */ }
int mulRound(int qtyMilli, int ratePaise) => ((qtyMilli * ratePaise) + 500) ~/ 1000; // half-up, non-negative
int pct(int amountPaise, int bp) => ((amountPaise * bp) + 5000) ~/ 10000;
```
## Billing
```dart
class BillLineDraft { int productId; int qtyMilli; int ratePaise; int discountPaise; }
class BillDraft { int customerId; DateTime date; DateTime? dueDate; List<BillLineDraft> lines;
                  int billDiscountPaise; int initialPaymentPaise; PaymentMode? mode; String? notes; }
class BillCalculator { BillTotals calculate(List<LineInput> lines, {required bool gst, int billDiscount, bool roundOff}); } // pure
class BillingService {
  Future<int> createBill(BillDraft d);   // returns bill id
  Future<void> cancelBill(int id, String reason);
}
```
**createBill algorithm (single `db.transaction`):**
1. Load customer + products; reject if inactive/empty lines/qty ≤ 0/negative price.
2. Warn-collect negative-stock lines (return warnings; block only if `allow_negative_stock=0`).
3. Compute totals via `BillCalculator` (snapshot name, unit, rate, cost).
4. FY from date; `bill_sequences` upsert → `bill_no = prefix-FY-%04d`.
5. Insert bill, items; for each line insert `SALE` movement (−qty) and update `products.stock_milli`.
6. If `initialPaymentPaise>0` → `PaymentService.recordInTxn(...)` allocating to this bill.
7. Set status from paid vs total. 8. Return id.
**cancelBill:** guard already cancelled; txn: set CANCELLED + reason; insert `SALE_CANCEL` movements (+qty); void allocations of this bill;
`PaymentService.reallocateFreedPayments(customerId)`.
## Payments
```dart
class PaymentService {
  Future<int> record({required int customerId, required int amountPaise, required PaymentMode mode, DateTime? on, int? billId, String? ref});
  Future<void> voidPayment(int id, String reason);   // voids allocations, recomputes bills
  List<Allocation> planAllocation(int amountPaise, List<OpenBill> openBillsOldestFirst, {int? preferBillId}); // pure
}
```
`planAllocation`: preferred bill first (≤ its due), then FIFO; remainder → unallocated (advance).
## Stock
`StockService.adjust(productId, deltaMilli, reason)`; `recompute(productId)`; `integrityReport()` lists mismatches.
## Balance & ageing (SQL)
```sql
SELECT c.id, c.opening_balance_paise
  + COALESCE((SELECT SUM(total_paise) FROM bills WHERE customer_id=c.id AND status!='CANCELLED'),0)
  - COALESCE((SELECT SUM(amount_paise) FROM payments WHERE customer_id=c.id AND is_void=0),0) AS balance
FROM customers c;
```
Ageing: per open bill `days_overdue = today − COALESCE(due_date,bill_date)`; bucket via CASE. Opening balance shown as separate "Opening" row (bucket 60+ by default).
## Alerts
`AlertService.compute()` → `{lowStock: List<Product>, overdue: List<CustomerOverdue>, totals}`. Daily worker posts one summary;
Alert Center renders live from the same queries (no stored alerts needed).
## Reports (SQL aggregates)
Sales = Σ taxable by date range, ACTIVE bills. Cost = Σ qty×cost snapshot. Profit = taxable − cost. Top-N via GROUP BY on bill_items.
## Backup/Restore
Backup: close/checkpoint DB (`PRAGMA wal_checkpoint(TRUNCATE)`), copy to `wholesale_backup_YYYYMMDD_HHmm.db`, share. Restore: pick file →
validate (`PRAGMA integrity_check`, expected tables, schema version ≤ app) → confirm → replace DB → restart app.
## Errors
`AppException(code, userMessage)`; global `runZonedGuarded` + `FlutterError.onError` → `error_log` table + friendly SnackBar.
## Bill number format
`${prefix}-${fy}-${seq.padLeft(4,'0')}`, FY = Apr–Mar (`date.month>=4 ? y-(y+1)%100 : (y-1)-y%100`).
## PDF
`BillPdfBuilder(bill, items, settings, paperSize)` → `Uint8List`; `Printing.sharePdf`/`share_plus` for WhatsApp; Devanagari font bundled in assets for Hindi.
