#!/usr/bin/env bash
# Build a release APK (needs android/key.properties from gen_keystore.sh for a signed build).
set -euo pipefail
bash "$(dirname "$0")/check.sh"
flutter build apk --release --split-per-abi
echo "APKs in build/app/outputs/flutter-apk/ (use app-arm64-v8a-release.apk for most phones)"
