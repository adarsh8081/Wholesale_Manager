---
title: 05 — Schema
status: v1
---

# 05 — Schema
Authoritative DDL: `.agent/skills/wholesale-app-builder/assets/schema.sql` (implement in Drift with identical names).
## ER overview
```
customers 1─* bills 1─* bill_items *─1 products 1─* stock_movements
customers 1─* payments 1─* payment_allocations *─1 bills
suppliers 1─* purchases 1─* purchase_items *─1 products
bill_sequences(fy) · app_settings(key) · error_log
```
## Invariants (enforce in services + integrity check)
1. `products.stock_milli == Σ stock_movements.qty_delta_milli`.
2. `bills.paid_paise == Σ payment_allocations.amount (is_void=0)`; `0 ≤ paid ≤ total` for ACTIVE bills.
3. `Σ allocations of a payment ≤ payment.amount`.
4. `bill.total = subtotal − discount + tax + round_off`; `Σ bill_items.line_total` consistent with subtotal+tax.
5. `bill_no` unique and gap-free per FY (cancelled bills keep their number).
6. Customer balance = opening + Σ ACTIVE bills − Σ non-void payments.
## Migrations
`schemaVersion` starts at 1. Any change → new version + `onUpgrade` step + migration test using a v(n-1) fixture DB.
## Indexing notes
Customer ledger, overdue queries, and reports hit `bills(customer_id,bill_date)`, `bills(status,due_date)`, `bills(bill_date)`.
