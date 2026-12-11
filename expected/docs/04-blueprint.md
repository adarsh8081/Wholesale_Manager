---
title: 04 — Blueprint
status: v1
---

# 04 — Blueprint
## Folder structure
```
lib/
  main.dart  app.dart
  core/ {db/ (drift tables, daos, migrations), theme/, utils/ (money.dart, qty.dart, dates.dart), widgets/, errors/, logger.dart}
  l10n/ {app_en.arb, app_hi.arb}
  features/
    products/ {data, domain, presentation}
    customers/  billing/  payments/  purchases/  suppliers/
    reports/  alerts/  backup/  settings/  home/
test/ {core/, features/<name>/}
```
## Build order (dependency-driven)
core(db, money) → settings → products → customers → billing → payments → home dashboard → alerts → purchases → reports → backup → polish → release.
## Key flows
**Create bill:** validate → compute lines (Money) → txn{ next bill_no; insert bill+items; insert SALE movements; update product stock;
optional payment+allocation; set status } → PDF → share.
**Record payment:** validate → txn{ insert payment; allocate (chosen bill, then FIFO); update bills.paid/status }.
**Cancel bill:** confirm → txn{ status=CANCELLED; reverse movements; void allocations; re-allocate freed payments FIFO }.
**Daily alert:** WorkManager → AlertService queries low stock + overdue → one summary notification + inbox rows.
## Module contracts
Each feature exposes: repository interface, service(s), providers, screens. Cross-feature calls go through services only.
