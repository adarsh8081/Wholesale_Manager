#!/usr/bin/env bash
# Bootstrap the Flutter project. Run once from the project root.
set -euo pipefail
command -v flutter >/dev/null || { echo "Install Flutter first: https://docs.flutter.dev/get-started/install"; exit 1; }
[ -f pubspec.yaml ] || flutter create --org com.family --project-name wholesale_manager --platforms android .
flutter pub add flutter_riverpod go_router drift drift_flutter sqlite3_flutter_libs path_provider \
  pdf printing share_plus file_picker flutter_local_notifications workmanager permission_handler \
  fl_chart intl csv crypto local_auth
flutter pub add --dev drift_dev build_runner mocktail flutter_lints
git init 2>/dev/null || true
echo "Done. Next: flutter doctor, then run EXECUTION_PROMPTS.md task 0.2"
