#!/usr/bin/env bash
# Puts build/content online, where installed apps look for it.
# Run `dart run tool/publish_content.dart <key file>` first. Needs wrangler,
# signed in to the Cloudflare account of the bucket.
set -euo pipefail

bucket=waves-bible/content/1
address=https://bible.openwaves.ai/content/1

put() {
  wrangler r2 object put "$bucket/$1" --file "build/content/$1" --remote \
    --content-type "$2" --cache-control "$3" </dev/null
}

[ -f build/content/content.pack ] || { echo 'Nothing to upload.' >&2; exit 1; }
for photo in build/content/photos/*.jpg; do
  [ -e "$photo" ] || continue
  put "photos/$(basename "$photo")" image/jpeg 'public, max-age=31536000, immutable'
done
# Last, as it names the photos.
put content.pack application/octet-stream 'public, max-age=300'
curl -fsS "$address/content.pack?$(date +%s)" | cmp - build/content/content.pack
echo "Online: $address/content.pack"
