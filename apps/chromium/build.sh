#!/bin/sh
# Mirrors Chromium Browser (sarahahzub/WebOS-Chromium, BSD-3-Clause) unchanged into <output-dir>.
# The IPK is over GitHub's 100 MB file limit for git, so it is a release asset of this
# repository (chromium-<version>) and hbrepo.json's ipkUrl points at it.
# Usage: apps/chromium/build.sh <output-dir>
set -eu

VERSION=1.1.26
SHA256=613dced7405d2719acff841bb31634a1786f222d021b51f77d2fb085089b66a7
URL="https://github.com/sarahahzub/WebOS-Chromium/releases/download/v$VERSION/io.github.sarahahzub.chromium_${VERSION}_arm.ipk"

OUT="$(mkdir -p "$1" && cd "$1" && pwd)"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

curl -sfL -o "$OUT/io.github.sarahahzub.chromium_${VERSION}_arm.ipk" "$URL"
echo "$SHA256  $OUT/io.github.sarahahzub.chromium_${VERSION}_arm.ipk" | shasum -a 256 -c -

(cd "$WORK" && ar x "$OUT/io.github.sarahahzub.chromium_${VERSION}_arm.ipk" && tar xzf data.tar.gz)
APP="$WORK/usr/palm/applications/io.github.sarahahzub.chromium"
ICON="$(python3 -I -c 'import json,sys; d=json.load(open(sys.argv[1])); print(d.get("largeIcon") or d["icon"])' "$APP/appinfo.json")"
cp "$APP/$ICON" "$OUT/icon.png"
