#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "$0")"

if ! command -v flutter >/dev/null 2>&1; then
  echo "[ERROR] Add Flutter to PATH." >&2
  exit 1
fi
for file in android/settings.gradle android/app/build.gradle android/gradlew; do
  if [[ ! -f "$file" ]]; then
    echo "[ERROR] Missing $file. Check local changes before restoring this file." >&2
    exit 1
  fi
done

flutter pub get --enforce-lockfile
flutter analyze --no-pub --fatal-warnings --no-fatal-infos
flutter build apk --debug --no-pub
