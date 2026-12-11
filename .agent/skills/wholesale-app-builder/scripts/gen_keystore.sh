#!/usr/bin/env bash
# One-time: create a signing key. BACK IT UP (Drive + pen-drive). Losing it = cannot update the app in place.
set -euo pipefail
mkdir -p ~/keys
keytool -genkey -v -keystore ~/keys/wholesale-release.jks -keyalg RSA -keysize 2048 -validity 10000 -alias wholesale
cat <<'TXT'
Now create android/key.properties (DO NOT commit):
storePassword=<your password>
keyPassword=<your password>
keyAlias=wholesale
storeFile=/home/<you>/keys/wholesale-release.jks
Then ask the agent: "Wire android/app/build.gradle to sign release builds from key.properties."
TXT
