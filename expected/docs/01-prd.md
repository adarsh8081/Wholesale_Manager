---
title: 01 — PRD
status: v1
---

# 01 — Product Requirements Document
## Users
| Persona | Skills | Needs |
|---|---|---|
| Owner (father/uncle) | Android only, low typing | Pending money, today's sales, who to call |
| Counter/billing person (brother) | Android | Fast billing, stock check |
| Developer/admin (you) | Technical | Backup, updates, reports |
## Priorities (MoSCoW)
- **Must:** products, customers, billing+PDF, payments/ledger, pending dashboard, backup/restore.
- **Should:** low-stock + overdue notifications, reports, purchases, PIN lock, Hindi.
- **Could:** CSV import/export, barcode, supplier payables, charts.
- **Won't (v1):** sync, e-invoice, iOS, online payments.
## User stories & acceptance
1. *As a biller, I create a bill in under a minute.* AC: pick customer, add ≥3 items, save, share PDF; stock deducted; bill no unique.
2. *As an owner, I see total pending and overdue.* AC: Home shows ₹ pending; tap → customers sorted by overdue.
3. *As owner, I record a part payment.* AC: pending reduces; oldest bill clears first; ledger shows entry.
4. *As owner, I'm told when stock is low.* AC: item at/below reorder level appears in alerts + daily notification.
5. *As owner, I see monthly sales & profit.* AC: Reports → Month shows sales, cost, gross profit.
6. *As admin, I back up and restore.* AC: export file; restore on a fresh install reproduces all data.
## Metrics
30-day full adoption; balance mismatch vs manual = 0; bill time < 60 s; crash-free sessions > 99%.
## Risks
Data loss (→ backups, reminders) · Wrong money math (→ tests, parallel paper run) · Family adoption (→ simple UI, training) ·
Phone background restrictions kill notifications (→ in-app alert center) · AI-introduced bugs (→ small tasks, tests, git).
