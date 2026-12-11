---
title: 10 — Testing
status: v1
---

# 10 — Testing Strategy
## Pyramid
**Unit (most):** Money/Qty parsing & formatting · BillCalculator (use vectors in `money-and-stock-rules.md`) · planAllocation · FY & bill number ·
ageing buckets · stock deltas. **Repository/integration (Drift in-memory):** createBill atomicity (force failure mid-txn → nothing persisted),
cancelBill restores stock, payment FIFO, void payment, migration v1→v2, integrity check. **Widget:** bill form totals update, validations, empty states.
**Manual/UAT:** checklist below on a real phone.
## Critical test cases
1. 1.5 kg × ₹250 = ₹375.00 · 2. 333 g × ₹100/kg = ₹33.30 · 3. discount > line amount rejected · 4. 3 bills (₹100k, ₹50k, ₹20k) + ₹120k payment →
bills 1 PAID, 2 PARTIAL (₹30k paid), 3 UNPAID · 5. cancel bill 1 → payment re-allocates · 6. negative stock warning · 7. bill numbers gap-free across FY boundary (31 Mar → 1 Apr) ·
8. rounding of 0.5 paise cases · 9. restore backup then totals identical · 10. app kill mid-save leaves no partial bill.
## UAT checklist (family)
☐ Make 5 real bills from yesterday's pad; totals match ☐ Customer pending equals manual register for 10 customers ☐ Record part payment ☐ Share bill via WhatsApp
☐ Low-stock alert appears ☐ Backup → restore on second phone ☐ Airplane mode works ☐ Hindi screens readable ☐ Rotate/back button don't lose data.
## Performance
Seed 5k products/2k customers/100k bills (script) → list scroll smooth; dashboard < 500 ms.
## Exit criteria
All critical tests green; 2-week parallel run with 0 money mismatches; no P1 bugs.
