#!/usr/bin/env bash
# Quality gate: format, analyze, test. Run after EVERY task.
set -euo pipefail
dart run build_runner build --delete-conflicting-outputs || true
dart format --set-exit-if-changed lib test
flutter analyze
flutter test
echo "ALL CHECKS PASSED"
