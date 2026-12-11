---
title: Money & Stock Rules
---
# Money & Stock Rules

## Units of storage
- Money: integer **paise** (₹1 = 100). `Money` value class wraps `int`.
- Quantity: integer **milli-units** (1 kg = 1000, 0.25 kg = 250, 3 cartons = 3000).
- Rates: paise **per 1 unit** of the sale unit.
- Tax rate: **basis points** (18% = 1800).

## Bill line calculation
```
gross      = round_half_up(qty_milli * rate_paise / 1000)
taxable    = gross - line_discount_paise
tax        = round_half_up(taxable * tax_bp / 10000)      // 0 when GST disabled
line_total = taxable + tax
cost_total = round_half_up(qty_milli * cost_paise_snapshot / 1000)
profit     = taxable - cost_total
```
Bill: `subtotal = Σ taxable`, `tax = Σ tax`, `bill_discount` applied on subtotal (paise, not %), `round_off` optional to nearest ₹1 (setting),
`total = subtotal - bill_discount + tax + round_off`.

## Payment allocation (FIFO)
1. Payment saved with `amount`. 2. If a bill is chosen: allocate `min(amount, bill_due)` there; leftover → FIFO.
3. FIFO: oldest `bill_date` (then id) with `due > 0`, ACTIVE bills only. 4. Leftover with no open bills = **advance credit** (negative balance).
5. Each allocation = row in `payment_allocations`. `bills.paid_paise` = Σ allocations (cache, updated in same txn).
6. Bill status: `PAID` if due = 0, `PARTIAL` if 0 < paid < total, else `UNPAID`.

## Cancel bill
Set `status=CANCELLED`; add reversing stock movements (`type=SALE_CANCEL`); delete nothing; reverse allocations
(allocation rows marked void → money becomes unallocated and is re-allocated FIFO to other open bills).

## Customer balance
`balance = opening_balance + Σ bills.total (ACTIVE) − Σ payments.amount (is_void=0)`. Positive = customer owes us.

## Ageing buckets (by bill due_date, else bill_date)
Current/not due · 1–7 · 8–15 · 16–30 · 31–60 · 60+ days overdue.

## Stock
`stock_movements.qty_delta_milli`: SALE −, SALE_CANCEL +, PURCHASE +, PURCHASE_CANCEL −, ADJUST ±, OPENING +.
`products.stock_milli = Σ movements` (updated in same txn; a nightly integrity check recomputes).
Negative stock is allowed with a warning when `allow_negative_stock=1` (default).

## Rounding & display
Half-up (away from zero for .5). Display with Indian grouping: `₹1,25,000.50`. Never display raw paise.

## Test vectors
| qty_milli | rate | disc | tax_bp | expected line_total |
|---|---|---|---|---|
| 1500 | 25000 (₹250/kg) | 0 | 0 | 37500 |
| 3000 | 99900 | 5000 | 1200 | round((299700−5000)*0.12)+294700 = 330064 |
| 333 | 10000 | 0 | 0 | 3330 |
