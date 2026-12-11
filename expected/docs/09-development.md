---
title: 09 — Development
status: v1
---

# 09 — Development Guide
## Environment
Flutter stable, Android Studio SDK/emulator or a real phone (USB debugging), Git, Antigravity. Run `scripts/setup.sh` once.
## Git workflow
`main` = always working. One branch per task: `task/1.2-products-crud`. Commit small. Merge after `check.sh` + phone test. Tag releases `v1.0.0`.
Commit format: `feat(billing): create bill with FIFO payment`. Never commit `key.properties`, `*.jks`, real customer data.
## AI collaboration protocol
1. Paste ONE task prompt. 2. Let the agent plan; read the plan. 3. Approve. 4. Run on phone. 5. Run `check.sh`. 6. Commit.
7. If the agent drifts: "Stop. Revert to last commit. Only do X." 8. Ask the agent to explain any money/stock code you don't understand.
9. Never accept schema changes silently. 10. Keep the agent's context small: reference `SPEC.md` and the SKILL instead of re-pasting.
## Coding standards
See `references/flutter-conventions.md`. Lint: `flutter_lints`. Max function ~40 lines. Every public service method has a doc comment and a test.
## Debugging
`flutter run -v`, Drift DB inspector (`drift_db_viewer` in debug only) or `adb pull` the DB and open with DB Browser for SQLite.
## Seed data
Debug-only menu "Load sample data" using `assets/*.csv`. Validate CSVs: `python scripts/validate_csv.py products file.csv`.
## Definition of Done
Feature + tests + analyze clean + phone-tested + Hindi/English strings + committed.
