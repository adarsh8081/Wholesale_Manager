---
title: SPEC — Wholesale Manager
status: approved-v1
owner: Adarsh
---

# SPEC.md

## 1. Overview
Android app for a family wholesale/agency business (dry fruits, spices, grains, oil, branded FMCG: Tata, Amul,
Nestlé, Haldiram, Britannia, etc.). Customers: shopkeepers, malls, big stores. Most sales are on **credit**.
Replaces paper billing pads, carbon copies and memory.

## 2. Problems → Solutions
| # | Problem | Solution |
|---|---|---|
| 1 | No inventory/sales/profit tracking | Products + stock ledger + sales/profit reports |
| 2 | Incomplete customer records | Customer master + purchase history + monthly totals |
| 3 | Paper billing | In-app bill → PDF → share on WhatsApp / print |
| 4 | Credit/cash flow untracked | Customer ledger, payments, ageing, "money in market" |
| 5 | No alerts | Local notifications: low stock, payments due/overdue |

## 3. Hard constraints
- **Zero cost**: free tools, no paid APIs, no Play Store fee, no server.
- **Offline-first**, single main device, data in local SQLite.
- Android only (min SDK 24). Flutter/Dart.
- Users are non-technical: ≤ 3 taps to start a bill; big buttons; Hindi + English.
- Money stored as **integer paise**; quantities as **integer milli-units**. No floats for money. Ever.

## 4. Functional requirements
**Products (FR-P)**
- P1 Add/edit/deactivate product: name, brand, category, unit (kg/g/pkt/box/carton/litre/pcs), purchase price, selling price, MRP, reorder level, opening stock.
- P2 Search by name/brand; filter by category/low stock.
- P3 Stock adjustment with reason (damage, correction, opening).
**Customers (FR-C)**
- C1 Add/edit customer: name, shop name, phone, address, area, GSTIN (optional), credit limit, opening balance, notes.
- C2 Customer detail: balance, ageing, bills, payments, top items, monthly purchase.
- C3 One-tap call, WhatsApp reminder.
**Billing (FR-B)**
- B1 New bill: pick customer → add items (qty, rate editable) → discount → save.
- B2 Auto bill number per financial year (e.g. `INV-2026-27-0001`).
- B3 Stock auto-deducts; warn (not block) if stock goes negative.
- B4 Pay now (full/partial/none), due date.
- B5 PDF bill, share via Android share sheet.
- B6 Cancel bill (soft): restores stock, reverses allocations. No hard delete.
**Payments (FR-M)**
- M1 Record payment against customer (cash/UPI/cheque/bank), optional reference.
- M2 Auto-allocate to oldest unpaid bills (FIFO) or choose specific bill.
- M3 Customer ledger (statement) view + PDF share.
- M4 Dashboard: total pending, overdue, ageing buckets.
**Purchases (FR-S)**
- S1 Record purchase from supplier: items, cost; increases stock; updates last purchase price.
- S2 Supplier master and amount payable (v1.1).
**Reports (FR-R)**
- R1 Sales by day/month/year. R2 Gross profit (selling − cost snapshot). R3 Top products / customers.
- R4 Stock valuation. R5 Export CSV.
**Alerts (FR-N)**
- N1 Daily summary notification (9 AM): low-stock count, overdue count/amount.
- N2 In-app alert center.
**System (FR-X)**
- X1 Backup (export DB file) / Restore. X2 PIN lock. X3 Language toggle. X4 Settings (business name, address, GST, bill prefix).

## 4b. Non-functional
Cold start < 3 s; bill creation < 60 s for 10 items; handles 5k products, 2k customers, 100k bills smoothly;
no crashes on rotate/back; all writes in DB transactions; data survives app update.

## 5. Out of scope (v1)
Multi-phone sync, online payments, e-invoice/e-way bill, barcode (v1.1), staff roles (v1.1), iOS, web.

## 6. Success metrics
Family uses app for all bills for 30 days; "pending amount" matches manual check; zero missed follow-ups;
monthly sales/profit viewable in < 3 taps.

## 7. Open questions (answer before Sprint 3)
1. GST billing needed from day 1? (default: OFF, columns ready) 2. Who is allowed to edit prices?
3. Bill layout needs (logo, bank details, T&C)? 4. Do you use cheque/UPI/cash — need modes list?
