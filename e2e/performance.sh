#!/usr/bin/env bash
# Measures the app on the running Android emulator or phone:
#   bash e2e/performance.sh path/to/app-release.apk path/to/app-profile.apk
# The release build gives start time and memory. The profile build, made from
# integration_test/performance_test.dart, gives frame times.
set -euo pipefail

release="$1"
profile="$2"
root="$(cd "$(dirname "$0")/.." && pwd)"
report="$root/e2e-report"
app_id=app.waves.bible
# The target is 2 seconds on a mid-range phone, which only a phone can prove. An
# emulator on GitHub draws without a graphics chip. One and the same version of the
# app took 2.8 seconds there on one day and 3.6 on another, going by the middle of
# five starts. A busy machine only adds time, so the fastest start is judged: nearly
# always 1.8 to 2.9 seconds in the 50 runs up to 2 January 2027. This limit is there
# to notice a start that becomes much slower.
start_limit_ms=3500
mkdir -p "$report"

start_ms() {
  adb shell am start -S -W -n "$app_id/.MainActivity" | tr -d '\r' > "$report/last-start.txt"
  sed -n 's/^TotalTime: //p' "$report/last-start.txt"
}

adb uninstall "$app_id" >/dev/null 2>&1 || true
adb install "$release" >/dev/null
first="$(start_ms)"
sleep 15 # The first start also unpacks the Bibles.

starts=()
for _ in 1 2 3 4 5; do
  starts+=("$(start_ms)")
  sleep 4
done
typical="$(printf '%s\n' "${starts[@]}" | sort -n | sed -n 3p)"
fastest="$(printf '%s\n' "${starts[@]}" | sort -n | sed -n 1p)"
# On a new emulator Google Play services may start again and take the app along.
for _ in 1 2 3; do
  adb shell dumpsys meminfo "$app_id" | tr -d '\r' > "$report/last-memory.txt"
  memory_kb="$(sed -n 's/.*TOTAL PSS: *\([0-9]*\).*/\1/p' "$report/last-memory.txt" | head -1)"
  [ -n "$memory_kb" ] && break
  head -3 "$report/last-memory.txt" >&2
  start_ms >/dev/null
  sleep 8
done
if [ -z "$first" ] || [ -z "$fastest" ] || [ -z "$memory_kb" ]; then
  echo "The start time or the memory could not be read." >&2
  echo "first: $first, fastest: $fastest, memory: $memory_kb. The last start said:" >&2
  cat "$report/last-start.txt" >&2
  exit 1
fi

{
  echo "| Release build | Result |"
  echo "| --- | --- |"
  echo "| First start after installing | $first ms |"
  echo "| Cold start, middle of five | $typical ms (${starts[*]}) |"
  echo "| Cold start, fastest of five | $fastest ms |"
  echo "| Target on a mid-range phone | 2000 ms |"
  echo "| Memory on Home | $((memory_kb / 1024)) MB |"
  echo
} | tee "$report/performance.md"

# Another build of the same app may be signed with another key.
adb uninstall "$app_id" >/dev/null
status=0
(cd "$root" && FLUTTER_TEST_OUTPUTS_DIR="$report" flutter drive --profile --no-dds --no-pub \
  --use-application-binary="$profile" \
  --driver=test_driver/performance_driver.dart \
  --target=integration_test/performance_test.dart) || status=$?
if [ -f "$report/frames.md" ]; then cat "$report/frames.md" >> "$report/performance.md"; fi

if [ "$fastest" -gt "$start_limit_ms" ]; then
  echo "Even the fastest cold start takes $fastest ms. The limit is $start_limit_ms ms." >&2
  status=1
fi
exit "$status"
