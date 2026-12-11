---
title: 06 — High-Level Design
status: v1
---

# 06 — HLD
## Components
| Component | Responsibility |
|---|---|
| UI layer | Screens, forms, navigation, theming, l10n |
| State layer (Riverpod) | Expose DB streams, hold form state, call services |
| Services (domain) | BillingService, PaymentService, StockService, PurchaseService, ReportService, AlertService, BackupService, SettingsService |
| Repositories | Abstract data access; Drift implementation |
| Database | SQLite via Drift; migrations; integrity check |
| Platform adapters | Notifications, WorkManager, PDF/print, share, file picker, auth/PIN |
## Technology decisions
Flutter (one codebase, fast UI, AI-friendly) · Drift (typed SQL, streams, migrations) · Riverpod (testable DI/state) ·
integer money (exactness) · local-only (zero cost, offline) · sideloaded APK (no store fee).
## Data flow (bill)
Form → `BillDraft` (domain) → `BillingService.create(draft)` → repository txn → DB → streams refresh Home/Customer/Stock UIs automatically.
## Non-functional approach
Performance: indexes, paginated lists, aggregate SQL for reports. Reliability: transactions, append-only ledgers, integrity check, backups.
Usability: simple UI, bilingual. Security: app-private DB, optional PIN. Maintainability: feature-first folders, tests, lint.
## Risks & mitigations
See PRD §Risks. Key: backup discipline, money tests, parallel paper run for a month.
## Future extension points
Sync adapter, barcode, roles, supplier payables, e-invoice.
