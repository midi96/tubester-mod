#!/usr/bin/env bash
#
# One-time bootstrap: generates the Android platform folder around the
# hand-written Dart sources, wires up permissions, and fetches dependencies.
#
# It is safe to re-run. It backs up and restores the hand-written files that
# `flutter create` would otherwise overwrite.
#
# Requires: the Flutter SDK on your PATH (https://docs.flutter.dev/get-started).

set -euo pipefail

# Move to the project root (parent of this tool/ directory).
cd "$(dirname "$0")/.."

if ! command -v flutter >/dev/null 2>&1; then
  echo "ERROR: 'flutter' not found on PATH. Install the Flutter SDK first:" >&2
  echo "       https://docs.flutter.dev/get-started/install" >&2
  exit 1
fi

ORG="org.codeberg.pako"
PROJECT="tubester"

# Files that `flutter create` regenerates from its template and would clobber.
PROTECTED=(pubspec.yaml README.md analysis_options.yaml lib/main.dart)

echo "==> Backing up hand-written sources"
BACKUP="$(mktemp -d)"
for f in "${PROTECTED[@]}"; do
  if [ -f "$f" ]; then
    mkdir -p "$BACKUP/$(dirname "$f")"
    cp "$f" "$BACKUP/$f"
  fi
done

echo "==> Generating Android platform scaffolding"
flutter create --platforms=android --org "$ORG" --project-name "$PROJECT" .

echo "==> Restoring hand-written sources"
for f in "${PROTECTED[@]}"; do
  if [ -f "$BACKUP/$f" ]; then
    cp "$BACKUP/$f" "$f"
  fi
done
rm -rf "$BACKUP"
# The generated counter-app widget test does not match our app.
rm -f test/widget_test.dart

MANIFEST="android/app/src/main/AndroidManifest.xml"
echo "==> Adding INTERNET + CAMERA permissions to $MANIFEST"
if ! grep -q 'android.permission.CAMERA' "$MANIFEST"; then
  perl -0pi -e 's{(<manifest[^>]*>\s*\n)}{$1    <uses-permission android:name="android.permission.INTERNET"/>\n    <uses-permission android:name="android.permission.CAMERA"/>\n    <uses-feature android:name="android.hardware.camera" android:required="false"/>\n}' "$MANIFEST"
fi

echo "==> Ensuring minSdk >= 23 (required by flutter_zxing's native scanner)"
for GRADLE in android/app/build.gradle android/app/build.gradle.kts; do
  [ -f "$GRADLE" ] || continue
  perl -0pi -e 's/minSdk(Version)?\s*=?\s*flutter\.minSdkVersion/minSdk = 23/g' "$GRADLE"
done

echo "==> Fetching Dart dependencies"
flutter pub get

echo
echo "Done. Connect an Android device (USB debugging on) or start an emulator,"
echo "then run:  flutter run"
