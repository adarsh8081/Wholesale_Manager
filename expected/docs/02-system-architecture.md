---
title: 02 — System Architecture
status: v1
---

# 02 — System Architecture
```
┌──────────────────────── Android Phone ────────────────────────┐
│  Flutter UI (Material 3, en/hi)                               │
│        │  Riverpod providers (state)                          │
│  Domain services (pure Dart): BillingService, PaymentService, │
│  StockService, ReportService, AlertService, BackupService     │
│        │  Repositories (interfaces)                           │
│  Drift DAOs ──► SQLite file (wholesale.db, app-private storage)│
│  Platform: local notifications · WorkManager (daily check) ·  │
│            PDF/print · Share sheet · File picker (backup)     │
└───────────────────────────────────────────────────────────────┘
        Backup file ──► Google Drive / WhatsApp (manual, user-initiated)
```
**Principles:** offline-first · single source of truth (SQLite) · business logic isolated from UI · every write transactional ·
append-only ledgers (stock, payments) · no network dependency.
**Future (v2):** replace repositories' data source with a sync layer (Supabase/Firebase free tier or own Flask API) without touching UI/services.
**Security:** app-private DB; optional PIN/biometric; backups contain sensitive data → share only to trusted places.
