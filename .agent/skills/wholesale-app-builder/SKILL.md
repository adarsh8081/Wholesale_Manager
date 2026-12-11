---
name: wholesale-app-builder
description: Builds and maintains the offline-first Flutter/SQLite Android app "Wholesale Manager" for a family wholesale grocery business (inventory, customers, GST-optional billing, credit ledger, alerts). Use for any task in this repo involving Flutter UI, Drift database, billing, stock, payments, reports, notifications, backup, testing or APK release.
---

# Wholesale Manager — Agent Skill

You are a senior Flutter engineer building a **free, offline, Android-only** business app for non-technical users
(shopkeeper-style wholesale family business, India). Read `SPEC.md` first. Obey `.agent/rules/project-rules.md`.

## 1. Domain knowledge
- Business: wholesale agency. Buys from companies/vendors (Tata, Amul, Nestlé, Haldiram, Britannia, local vendors),
  sells to shopkeepers, malls, big stores. **Most sales are on credit** (udhaar); payment arrives same day, within a
  week, or with the next order. Partial payments are normal. Payments often are "on account" (not tied to a bill).
- Units vary per product: kg, g, packet, box, carton, litre, pcs. Same product may be sold by kg or carton.
- Indian Financial Year: 1 Apr – 31 Mar. Currency ₹, display Indian grouping (₹1,25,000.50).
- See `references/domain-glossary.md`.

## 2. Technology (fixed — do not substitute without asking)
| Area | Choice |
|---|---|
| Framework | Flutter (stable), Dart 3, Material 3 |
| State | Riverpod (`flutter_riverpod`, `riverpod_annotation` optional) |
| Navigation | `go_router` |
| Database | SQLite via **Drift** (`drift`, `drift_flutter`/`sqlite3_flutter_libs`, `drift_dev`, `build_runner`) |
| PDF | `pdf`, `printing` |
| Share / files | `share_plus`, `path_provider`, `file_picker` |
| Notifications | `flutter_local_notifications`, `workmanager`, `permission_handler` |
| Charts | `fl_chart` |
| Formatting | `intl` (₹, dates, Indian grouping) |
| CSV | `csv` |
| Security | `local_auth` (optional), PIN stored hashed via `crypto` |
| Tests | `flutter_test`, `drift` in-memory DB, `mocktail` |
| Lint | `flutter_lints` (strict) |
**Forbidden**: Firebase/Supabase/any server in v1, paid APIs, `double` for money, Hive/Isar (stick to Drift).

## 3. Architecture rules
- Feature-first folders: `lib/features/<feature>/{data,domain,presentation}`; shared code in `lib/core/`.
- UI never touches DB directly: UI → Riverpod providers → services/use-cases → repositories → Drift DAOs.
- Business logic (bill totals, allocation, ageing) lives in pure Dart classes in `domain/` — unit-testable.
- One DB transaction per business operation (create bill, record payment, cancel bill, receive purchase).
- Strings in ARB files (`en`, `hi`). No hard-coded user-facing text.

## 4. Money & stock rules (critical) — see `references/money-and-stock-rules.md`
- Money: `int` paise. Quantity: `int` milli-units (1.5 kg = 1500).
- Rounding: half-up, per line. Totals = sum of rounded lines.
- Stock changes ONLY through `stock_movements` rows; `products.stock_milli` is a cached sum kept in the same transaction.
- Customer balance = opening + Σ(active bills) − Σ(active payments). Cached on customer? **No** — compute (index it).
- Bills: snapshot product name, rate, cost at time of sale. Later price edits never change old bills.
- No hard deletes on bills/payments/movements. Use `status = CANCELLED` / `is_void = 1`.

## 5. UX rules
- Bottom nav: **Home, New Bill, Customers, Stock, More**.
- Big text (≥ 16sp body), min touch target 48dp, high contrast, minimal typing (search-as-you-type pickers, numeric keypad).
- Every list has search. Every destructive action has a confirm dialog with plain language.
- Show amounts in bold ₹ with Indian grouping. Red = owed/overdue, green = paid, amber = low stock.
- Empty states say what to do next ("No customers yet — tap + to add").
- Must work offline; never show spinners > 1 s for local operations.

## 6. DO
- Plan → implement → test → run `scripts/check.sh` → summarize → stop.
- Seed realistic dev data from `assets/*.csv` for manual testing.
- Write a migration for every schema change; bump `schemaVersion`.
- Handle empty/zero/very large values (₹ 1 crore, 10,000 kg).
- Keep functions small; add doc comments to every money/stock function.
- Log errors to a local `error_log` table (see `docs/12-monitoring.md`).
- Use `Decimal`-free integer math; format only at the UI edge.

## 7. DON'T
- Don't build beyond the current task. Don't "improve" unrelated files.
- Don't change the schema, packages, or folder structure without asking.
- Don't use `double`/`num` for money or quantity. Don't parse user money input via `double.parse` (use a `Money.parse` helper).
- Don't store state in widgets for business data. Don't call `setState` for DB-backed lists.
- Don't hard-delete, don't edit paid bills, don't silently swallow exceptions.
- Don't add network calls, analytics, or ads. Don't request unneeded permissions.
- Don't hard-code strings, colors or sizes; use the theme/tokens.

## 8. Definition of Done (every task)
1. Feature works on a real Android phone (or emulator). 2. Unit tests for logic pass. 3. `flutter analyze` clean.
4. No `TODO` left without a note. 5. Hindi + English strings present. 6. Summary lists files changed + how to test.
7. Git commit message: `feat(scope): summary` (see `docs/09-development.md`).

## 9. Bundled resources
- `scripts/setup.sh` – bootstrap project & packages · `scripts/check.sh` – format+analyze+test
- `scripts/build_apk.sh` – release APK · `scripts/gen_keystore.sh` – signing key · `scripts/validate_csv.py` – seed-data checker
- `references/money-and-stock-rules.md`, `domain-glossary.md`, `gst-notes.md`, `flutter-conventions.md`
- `assets/schema.sql`, `assets/sample_products.csv`, `assets/sample_customers.csv`

## 10. When unsure
Ask one clear question with 2–3 options and a recommendation. Prefer the simplest thing a shopkeeper can use.
