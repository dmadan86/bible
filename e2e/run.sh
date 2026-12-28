#!/usr/bin/env bash
# Installs the app on the running emulator or simulator and runs every flow.
#   bash e2e/run.sh android path/to/app-release.apk
#   bash e2e/run.sh ios path/to/Runner.app
set -euo pipefail

platform="$1"
app="$2"
root="$(cd "$(dirname "$0")/.." && pwd)"
report="$root/e2e-report"
mkdir -p "$report"

if ! command -v maestro >/dev/null; then
  version=2.14.0
  sha256=8ec4d45b57d8fe1cabac5063fba93fe8badd1b0768a01918be2c192b28b96500
  tools="$(mktemp -d)"
  curl -fLsS --retry 3 --proto '=https' --proto-redir '=https' -o "$tools/maestro.zip" \
    "https://github.com/mobile-dev-inc/Maestro/releases/download/cli-$version/maestro.zip"
  echo "$sha256  $tools/maestro.zip" | shasum -a 256 -c -
  unzip -q "$tools/maestro.zip" -d "$tools"
  export PATH="$tools/maestro/bin:$PATH"
fi

case "$platform" in
  android)
    app_id=com.example.bible_app
    adb shell settings put global hide_error_dialogs 1
    adb install -r "$app"
    # A freshly started emulator can already show "Pixel Launcher isn't responding",
    # which would cover the app in every flow. Stop whatever is stuck.
    for _ in $(seq 1 10); do
      stuck="$(adb shell dumpsys window windows | tr -d '\r' |
        sed -n 's/.*Application Not Responding: \([A-Za-z0-9._]*\).*/\1/p' | sort -u)"
      [ -z "$stuck" ] && break
      echo "Not responding: $stuck"
      for package in $stuck; do adb shell am force-stop "$package"; done
      sleep 3
    done
    # On a new emulator the first app with ads makes Google Play services fetch
    # parts of itself and start again, and Android stops the app along with it.
    # Let that happen before the flows.
    services() { adb shell pidof com.google.android.gms.persistent | tr -d '\r' || true; }
    before="$(services)"
    adb shell am start -W -n "$app_id/.MainActivity"
    for _ in $(seq 1 12); do
      sleep 5
      [ "$(services)" != "$before" ] && break
    done
    sleep 5
    adb shell am force-stop "$app_id"
    ;;
  ios)
    app_id=com.example.bibleApp
    xcrun simctl install booted "$app"
    export MAESTRO_DRIVER_STARTUP_TIMEOUT=300000
    ;;
  *)
    echo "Unknown platform: $platform" >&2
    exit 2
    ;;
esac

export MAESTRO_CLI_NO_ANALYTICS=1
maestro test -e APP_ID="$app_id" \
  --format junit --output "$report/results.xml" --debug-output "$report" --flatten-debug-output \
  "$root/e2e/flows"
