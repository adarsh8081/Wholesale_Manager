---
trigger: always_on
---
# Project Rules (always apply)
1. Read `SPEC.md` and `.agent/skills/wholesale-app-builder/SKILL.md` before starting any task.
2. Work on **one task at a time**. Do not build features outside the current task.
3. Money = integer paise. Quantity = integer milli-units. Never use `double` for either.
4. All multi-table writes happen inside a single DB transaction.
5. Never hard-delete bills, payments, or stock movements. Use cancel/void flags.
6. No paid services, no API keys, no network calls required for core features.
7. After each task: run `scripts/check.sh`, report results, list files changed, and stop.
8. Ask before changing the schema. Schema changes need a Drift migration.
9. Keep UI simple: large touch targets (min 48dp), minimal typing, Hindi/English strings via l10n.
10. Write tests for every money/stock calculation.
