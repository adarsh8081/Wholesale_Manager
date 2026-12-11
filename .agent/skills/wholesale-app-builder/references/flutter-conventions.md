---
title: Flutter Conventions
---
# Conventions
- Files `snake_case.dart`; classes `PascalCase`; providers `fooProvider`.
- Folder: `lib/{core,features/<name>/{data,domain,presentation},l10n,app.dart,main.dart}`.
- Providers: `StreamProvider` for DB lists (Drift `watch`), `FutureProvider` for one-off, `Notifier` for forms.
- Widgets small (<150 lines); extract. Use `const` constructors. Use `ListView.builder` for lists.
- Theme tokens in `core/theme/` (colors, spacing 4/8/12/16/24, radius 12, min tap 48).
- Errors: domain exceptions (`InsufficientDataException` …) → shown via `SnackBar` in plain language.
- Date: store UTC ISO8601 text or epoch ms; show local `dd MMM yyyy`.
- Commit style: `feat|fix|refactor|test|docs|chore(scope): message`.
- Never leave debug prints; use `AppLogger`.
