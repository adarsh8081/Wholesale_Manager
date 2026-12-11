---
title: 03 — Design Architecture (UX/UI)
status: v1
---

# 03 — Design Architecture
**Principles:** big, obvious, forgiving. Max 3 taps to bill. Numbers first. Hindi/English.
**Navigation:** Bottom bar — Home · New Bill · Customers · Stock · More (Reports, Purchases, Suppliers, Backup, Settings).
**Tokens:** primary deep green `#1B5E20`, accent amber `#FFB300`, danger `#C62828`, success `#2E7D32`; spacing 4/8/12/16/24; radius 12;
body 16sp, amounts 20sp bold; min tap 48dp.
## Screens
1. **Home** — cards: Today's Sales · Total Pending · Overdue · Low Stock; quick buttons: New Bill, Add Payment; top-5 overdue list.
2. **New Bill** — customer picker → item list builder (search product, qty keypad, rate) → discount → totals bar → Save / Save & Share.
3. **Bill Detail** — items, totals, paid/due, Share PDF, Record Payment, Cancel.
4. **Customers** — search, filter (Overdue, Area); tile shows name, shop, balance chip.
5. **Customer Detail** — balance, ageing bar, tabs: Bills · Payments · Items · Statement; Call / WhatsApp reminder.
6. **Add Payment** — customer, amount, mode, date, allocation preview.
7. **Stock** — search, low-stock filter, tile: name, brand, stock, price; FAB add; Adjust stock sheet.
8. **Product Form / Customer Form** — minimal required fields (name + unit/price; name + phone).
9. **Purchases** — new purchase (supplier, items, cost).
10. **Reports** — Sales, Profit, Top Products, Top Customers, Stock Value; period chips (Today/Week/Month/FY); CSV export.
11. **Alerts** — low stock + overdue list with one-tap actions.
12. **Settings/Backup** — business info, bill prefix, GST toggle, language, PIN, backup/restore, notification time.
## Patterns
Pull-friendly lists with search · bottom sheets for quick adds · confirm dialogs in plain words · snackbars with Undo where safe ·
skeleton-free (local data is instant) · empty states with next action · colour semantics: red owed, green paid, amber low.
## Accessibility
Font scale up to 1.3× without overflow · contrast ≥ 4.5:1 · icons paired with labels · numeric keyboards for qty/amount.
## Bill PDF layout
Header (business name, address, phone, GSTIN) · bill no/date · customer block · items table (#, item, qty+unit, rate, amount) ·
totals · amount in words · paid/due · footer notes. A5/A4 selectable.
