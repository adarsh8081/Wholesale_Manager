---
title: 12 — Monitoring & Maintenance
status: v1
---

# 12 — Monitoring (offline-friendly)
No servers, so monitoring is built into the app and into habits.
## In-app
- **error_log** table + Settings → "Diagnostics" screen (last 50 errors, copy/share).
- **Integrity check** (weekly + on demand): stock vs movements, allocations vs paid, bill totals; shows ✔/✖ with "Fix" for cached values.
- **Backup health:** show "Last backup: N days ago"; amber after 7 days, red after 14; notification reminder every Sunday.
- **DB size & counts** on Diagnostics screen.
## Process
- Weekly: share backup to Drive; run integrity check. Monthly: compare app pending total vs manual sample; review error log.
- After each release: watch the first 3 days; collect family feedback list.
## Optional (free)
Firebase Crashlytics for crash reports (needs internet + setup; skip unless crashes are hard to reproduce).
## KPIs
Bills/day, % paid on time, overdue ₹, stock-outs/month, backup recency, crash count.
