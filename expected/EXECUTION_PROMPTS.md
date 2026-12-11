---
title: Execution Prompts — Wholesale Manager
usage: Paste ONE prompt at a time into Antigravity, in order. Finish, test, commit, then continue.
---

# Execution Prompts

**Preamble (paste once at the start of every NEW chat/session):**
```
Read SPEC.md, .agent/rules/project-rules.md and .agent/skills/wholesale-app-builder/SKILL.md fully.
Follow them strictly. Work only on the task I give. First show a short plan (files to create/change), wait for my "go",
then implement, write tests, run scripts/check.sh, and finish with: files changed, how to test on phone, known gaps. Do not continue to the next task.
```

**After every task:** run on phone → `git add . && git commit -m "feat(...): ..."` → tick the box.

---
## PHASE 0 — Foundation (Sprint 0)
- [ ] **0.1 Project bootstrap**
```
Run/verify scripts/setup.sh steps: create the Flutter Android project (package com.family.wholesale_manager) and add the packages listed in SKILL §2.
Set up analysis_options.yaml with flutter_lints (strict), folder structure from docs/04-blueprint.md (empty feature folders with .gitkeep),
and a MaterialApp.router with go_router showing a placeholder bottom nav: Home, New Bill, Customers, Stock, More. Material 3 theme with tokens from docs/03-design-architecture.md.
Add .gitignore entries for key.properties and *.jks. Acceptance: app runs on a device, nav switches tabs, check.sh passes.
```
- [ ] **0.2 Localization**
```
Configure Flutter l10n with app_en.arb and app_hi.arb. Add a language setting provider (en/hi) persisted later in app_settings.
Move all current visible strings to ARB. Acceptance: switching language in a temporary toggle changes nav labels.
```
- [ ] **0.3 Money & Qty core (TDD)**
```
Implement core/utils: Money, Qty, mulRound, pct, Indian-grouping formatter, Money.parse/Qty.parse (strict, reject bad input), FY helper and bill-number formatter
exactly as in docs/07-lld.md and references/money-and-stock-rules.md. Write unit tests including every test vector in that file, rounding edge cases, large values (₹1 crore), and FY boundary dates (31 Mar / 1 Apr). No double for money.
```
- [ ] **0.4 Database base**
```
Using assets/schema.sql as the authoritative design, implement ALL tables in Drift with identical names/columns, indexes, schemaVersion=1, a DatabaseProvider (Riverpod),
DAOs skeleton, in-memory DB factory for tests, and default app_settings seeding. Show me the table definitions before writing DAO code and wait for approval.
Acceptance: db opens, tables exist, a test inserts and reads a product and customer.
```
- [ ] **0.5 Error handling & logging**
```
Add AppException, AppLogger writing to error_log, runZonedGuarded + FlutterError.onError hook, and a reusable SnackBar helper that shows plain-language messages. Unit test logging.
```

## PHASE 1 — Products & Customers (Sprint 1)
- [ ] **1.1 Settings & business profile**
```
Build Settings screen (under More): business name, address, phone, GSTIN, bill prefix, GST enabled toggle, allow negative stock, default due days, round-off toggle, language. Persist via app_settings with a SettingsService + provider. Tests for service.
```
- [ ] **1.2 Products CRUD**
```
Build Stock tab: searchable product list (name/brand), tile with name, brand, stock (formatted by unit), selling price, low-stock amber badge. Product form (name, brand, category, unit dropdown, pack size, purchase price, selling price, MRP, reorder level, opening stock, HSN/GST rate hidden unless GST enabled).
Opening stock creates an OPENING stock_movement in one transaction. Edit never changes stock directly. Deactivate instead of delete. Tests for repository + stock invariant.
```
- [ ] **1.3 Stock adjustment**
```
Add "Adjust stock" bottom sheet (± quantity, reason: Damage/Correction/Return/Other). Creates ADJUST movement + updates cache in a txn. Add product detail screen with movement history. Tests: invariant stock == Σ movements.
```
- [ ] **1.4 Customers CRUD**
```
Build Customers tab: searchable list (name/shop/phone/area), tile shows name, shop, balance chip (compute from SQL in docs/07-lld.md; red if >0). Customer form: name*, shop name, phone (10 digits validation), address, area, GSTIN, credit limit, opening balance, notes. Call button (tel:) and WhatsApp button. Deactivate, no delete. Tests.
```
- [ ] **1.5 CSV import/export**
```
Add Import products/customers from CSV (file_picker) using formats in assets/sample_*.csv with a preview + error report screen (row numbers) before committing in one transaction. Add Export products/customers to CSV via share. Add debug-only "Load sample data". Tests for parser.
```

## PHASE 2 — Billing (Sprint 2)
- [ ] **2.1 Bill calculator (pure)**
```
Implement BillCalculator exactly per references/money-and-stock-rules.md (line gross, discount, tax when GST enabled, bill discount, round-off). Pure Dart, 100% unit-tested with all vectors, GST on/off, tax-inclusive off. No UI yet.
```
- [ ] **2.2 BillingService.createBill**
```
Implement BillingService.createBill and BillSequence (gap-free per FY) per docs/07-lld.md inside ONE db transaction: bill, items (with snapshots), SALE movements, product stock update, status. Return warnings for negative stock. Integration tests with in-memory DB: success, rollback on injected failure, negative stock warning/blocking by setting, FY rollover.
```
- [ ] **2.3 New Bill screen**
```
Build New Bill UX (docs/03): customer picker (search + quick-add), product search-as-you-type adding lines, qty keypad (supports decimals by unit), editable rate, per-line discount, running totals bar, bill discount, due date (default from settings), "Paid now" amount field (0 = credit). Save and Save & Share. Show stock-negative warning dialog. Credit limit warning (non-blocking) if customer balance + this bill exceeds limit. Widget tests for totals.
```
- [ ] **2.4 Bill detail & PDF**
```
Build Bill Detail screen and BillPdfBuilder (A4/A5 per setting) per docs/03 layout with business header, items table, totals, amount in words (Indian numbering), paid/due. Bundle a Devanagari-capable font. Share via share_plus/printing (WhatsApp friendly). Bills list with filters (date, customer, status).
```

## PHASE 3 — Payments & Ledger (Sprint 3)
- [ ] **3.1 PaymentService + FIFO**
```
Implement PaymentService.record, planAllocation (pure), voidPayment, reallocateFreedPayments, per money rules. Transactional. Tests: the 3-bill/₹120k scenario, preferred bill, advance credit, void payment, over-payment.
```
- [ ] **3.2 Add Payment UI**
```
Add Payment screen reachable from Home, Customer Detail, Bill Detail: customer, amount, mode (Cash/UPI/Cheque/Bank), date, optional reference, optional "apply to specific bill", live allocation preview before saving. Payments list per customer with void (confirm + reason).
```
- [ ] **3.3 Cancel bill**
```
Implement BillingService.cancelBill (restore stock, void allocations, re-allocate freed payments) + UI with confirm & reason. Tests including payments already made.
```
- [ ] **3.4 Customer detail & statement**
```
Build Customer Detail: balance, credit limit usage, ageing bar (buckets in rules), tabs Bills / Payments / Top items / Monthly purchase. Statement (ledger: opening, bills, payments, running balance) with date range, share as PDF, and a "Send WhatsApp reminder" with prefilled message (amount, oldest due). Tests for ledger running balance.
```

## PHASE 4 — Dashboard & Alerts (Sprint 4)
- [ ] **4.1 Home dashboard**
```
Build Home: cards Today's Sales, This Month Sales, Total Pending (money in market), Overdue amount, Low-stock count; quick actions New Bill / Add Payment; Top 5 overdue customers with call buttons. Use Drift watch streams so numbers update live. Tests for queries.
```
- [ ] **4.2 AlertService + Alert Center**
```
Implement AlertService.compute (low stock, overdue by customer with days, due-today) and an Alerts screen with actions (call, remind on WhatsApp, add purchase). Unit tests with seeded data.
```
- [ ] **4.3 Notifications**
```
Add flutter_local_notifications + workmanager daily task at settings.notify_time that posts ONE summary notification (low stock count, overdue count/amount) and deep-links to Alerts. Handle Android 13+ POST_NOTIFICATIONS permission, re-schedule on app start, and a "Test notification" button. Document battery-optimization steps in an in-app help card.
```

## PHASE 5 — Purchases & Reports (Sprint 5)
- [ ] **5.1 Suppliers & Purchases**
```
Add Suppliers CRUD and Purchases: new purchase (supplier, invoice no, items with qty & cost, paid amount). Creates PURCHASE movements, increases stock, updates product.purchase_price. Cancel purchase reverses. Tests.
```
- [ ] **5.2 Reports**
```
Build Reports: Sales (day/week/month/FY chart via fl_chart), Gross profit, Top products, Top customers, Stock valuation (qty × purchase price), Brand-wise sales. Period chips, aggregate SQL only (no loading all rows), CSV export. Tests for aggregates against seeded data with hand-computed numbers.
```

## PHASE 6 — Backup, Security, Polish (Sprint 6)
- [ ] **6.1 Backup & restore**
```
Implement BackupService per docs/07-lld.md: export DB (checkpoint first) with timestamped filename via share sheet; restore from picked file with integrity validation, schema-version check, confirm dialog, and restart. Show "last backup" on Home and Settings with amber/red thresholds + weekly reminder notification. Test round-trip on a seeded DB.
```
- [ ] **6.2 PIN lock**
```
Add optional 4-digit PIN (hashed with salt via crypto) and optional biometric via local_auth; lock on app resume after 1 minute. Forgot-PIN flow requires restoring from backup warning text. Tests for hashing/verification.
```
- [ ] **6.3 Integrity check & diagnostics**
```
Implement IntegrityService (invariants from docs/05-schema.md) with a Diagnostics screen: counts, last errors, run check, "Fix cached values" action (recompute stock/paid). Weekly auto-run. Tests that deliberately corrupt cache and detect it.
```
- [ ] **6.4 UX polish & performance**
```
Audit every screen against docs/03: tap sizes, font scale 1.3×, empty states, confirm dialogs, Hindi strings complete, no overflow in rotation. Add pagination/indexed queries where lists exceed 500 rows. Provide a script (Dart test or debug button) to seed 5k products/2k customers/100k bills and report timings.
```

## PHASE 7 — Release (Sprint 7)
- [ ] **7.1 Release build**
```
Set app name/icon (simple green cart icon), applicationId, version 1.0.0+1, wire Gradle signing from android/key.properties, minify/shrink safely, remove debug-only menus from release. Run scripts/build_apk.sh and tell me how to install. Do not commit secrets.
```
- [ ] **7.2 UAT bug-fix loop** (repeat as needed)
```
Here is a bug found in UAT: <describe, steps, expected vs actual, screenshot>. First write a failing test that reproduces it, then fix with the smallest change, run check.sh, explain root cause.
```

---
## Reusable prompts
**Explain code:** `Explain <file> as if I'm a Python developer new to Dart; focus on money and stock logic. No changes.`
**Review:** `Review the last commit against SKILL §6-7 and SPEC. List violations only. No edits.`
**Refactor safely:** `Refactor <x> for readability without behavior change; tests must stay green; show diff summary.`
**Schema change:** `I need to add <field>. Propose Drift migration v(n)->v(n+1), update schema.sql + docs/05, add migration test. Wait for approval.`
**Stuck agent:** `Stop. Summarize what you changed, what failed, and 2 options. Don't edit until I choose.`
**Pre-release audit:** `Run a full audit: check.sh, integrity check on seeded data, list any TODO/print/debug code, unused packages, missing Hindi strings, permissions in AndroidManifest beyond need.`
