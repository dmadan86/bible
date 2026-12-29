#!/usr/bin/env bash
# Uploads an app bundle to a testing track of Google Play:
#   PLAY_TOKEN=... bash tool/play_upload.sh app.aab internal draft
# With "check" in place of the bundle it only proves that the access works.
# It never touches production: that step stays with a person in the Play Console.
set -euo pipefail

bundle="$1"
track="${2:-internal}"
status="${3:-draft}"
package=app.waves.bible
api="https://androidpublisher.googleapis.com/androidpublisher/v3/applications/$package/edits"
upload="https://androidpublisher.googleapis.com/upload/androidpublisher/v3/applications/$package/edits"

case "$track" in
  internal | alpha) ;;
  *) echo "Only the internal and alpha tracks can be used, not: $track" >&2; exit 2 ;;
esac
case "$status" in
  draft | completed) ;;
  *) echo "Unknown status: $status" >&2; exit 2 ;;
esac

# Prints the answer. On an error it prints what Google says and stops.
call() {
  local answer code
  answer="$(mktemp)"
  code="$(curl -sS --proto '=https' --max-time 600 -o "$answer" -w '%{http_code}' \
    -H @<(printf 'Authorization: Bearer %s' "$PLAY_TOKEN") "$@")"
  if [ "$code" -ge 300 ]; then
    echo "Google Play answered $code:" >&2
    cat "$answer" >&2
    return 1
  fi
  cat "$answer"
}

edit="$(call -X POST -H 'Content-Type: application/json' -d '{}' "$api" | jq -er .id)"
if [ "$bundle" = check ]; then
  call -X DELETE "$api/$edit" >/dev/null
  echo "The access to $package works."
  exit 0
fi

version="$(call -X POST -H 'Content-Type: application/octet-stream' \
  --data-binary "@$bundle" "$upload/$edit/bundles?uploadType=media" | jq -er .versionCode)"
release="$(jq -n --arg track "$track" --arg status "$status" --arg version "$version" \
  '{track: $track, releases: [{status: $status, versionCodes: [$version]}]}')"
call -X PUT -H 'Content-Type: application/json' -d "$release" "$api/$edit/tracks/$track" >/dev/null
call -X POST -H 'Content-Length: 0' "$api/$edit:commit" >/dev/null
echo "Version $version is on the $track track as $status."
