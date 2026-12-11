---
title: 08 — Sprint Planning
status: v1
---

# 08 — Sprint Planning
Solo developer + AI agent. 1-week sprints (adjust). Each sprint ends with a working APK on a real phone + demo to family.
| Sprint | Goal | Stories | Exit criteria |
|---|---|---|---|
| 0 | Setup | Env, repo, skeleton, theme, l10n, DB base, Money tests | App runs on phone; check.sh green |
| 1 | Products & Customers | CRUD, search, CSV import, opening stock | 100 products/50 customers imported |
| 2 | Billing | Bill builder, totals, numbering, stock deduct, PDF/share | Real bill replicated vs paper matches to the paisa |
| 3 | Payments & Ledger | Record payment, FIFO, statement, cancel bill | Balance = manual calc on 10 customers |
| 4 | Dashboard & Alerts | Home cards, ageing, notifications, alert center | Daily notification fires on family phone |
| 5 | Purchases & Reports | Purchases, sales/profit/top reports, CSV export | Month report matches books |
| 6 | Backup, Security, Polish | Backup/restore, PIN, Hindi, empty states, perf | Restore on 2nd phone works |
| 7 | UAT & Release | 2-week parallel run with paper, bug fixes, signed APK | Family sign-off |
## Backlog (post v1)
Barcode · supplier payables · staff roles · sync · expiry/batch · reorder suggestions · e-invoice.
## Ceremonies (lightweight)
Monday plan (pick tasks from EXECUTION_PROMPTS) · daily 10-min test on phone · Friday demo + retro (what confused the family?).
## Definition of Ready / Done
Ready: task prompt chosen, schema impact known. Done: see SKILL §8.
