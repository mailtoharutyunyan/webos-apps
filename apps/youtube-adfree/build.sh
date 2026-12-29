#!/bin/sh
# Mirrors YouTube Cobalt AdFree (RF1705/youtube-webos-cobalt-adfree) unchanged into <output-dir>.
# The web-based YouTube AdFree (webosbrew/youtube-webos) stops videos with a QR "Something went
# wrong" screen on webOS 6 since mid-2026; this Cobalt (native) build plays.
# Usage: apps/youtube-adfree/build.sh <output-dir>
set -eu

VERSION=3.0.1
SHA256=7e2c1cfcfdd58b65ce547db6c82798105e5f1847ca6ecdab70b93667e51ac99f
URL="https://github.com/RF1705/youtube-webos-cobalt-adfree/releases/download/v$VERSION/youtube.leanback.v4_${VERSION}_arm.ipk"

HERE="$(cd "$(dirname "$0")" && pwd)"
OUT="$(mkdir -p "$1" && cd "$1" && pwd)"

curl -sfL -o "$OUT/youtube.leanback.v4_${VERSION}_arm.ipk" "$URL"
echo "$SHA256  $OUT/youtube.leanback.v4_${VERSION}_arm.ipk" | shasum -a 256 -c -
rsvg-convert -w 192 -h 192 "$HERE/tile.svg" -o "$OUT/icon.png"
