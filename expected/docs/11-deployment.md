---
title: 11 — Deployment
status: v1
---

# 11 — Deployment (free)
1. **Keystore (once):** `scripts/gen_keystore.sh`; back up `.jks` + passwords in 2 places.
2. **Version:** bump `version: 1.0.0+1` in `pubspec.yaml` (build number must increase every release).
3. **Build:** `scripts/build_apk.sh` → `build/app/outputs/flutter-apk/app-arm64-v8a-release.apk`.
4. **Install:** copy APK to phone (cable/Drive/WhatsApp "document") → allow "Install unknown apps" for that app → install.
5. **Updating:** install the new APK over the old one (same keystore ⇒ data preserved). **Always back up first.**
6. **Rollback:** reinstall previous APK is NOT allowed over a higher version → keep the DB backup and install old APK after uninstall, then restore.
7. **Release checklist:** check.sh green · migration tested · backup/restore tested · version bumped · tag in git · APK archived in Drive `releases/`.
8. **Phones:** disable battery optimization for the app (Settings → Apps → Battery → Unrestricted), allow notifications.
9. **Optional:** Firebase App Distribution (free) for pushing builds; Play Store only if you later accept the one-time fee.
