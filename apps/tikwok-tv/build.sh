#!/bin/sh
# Rebuilds TikWok TV (EZQ-ER/TikWok-TV, MIT) with Armenia added to the For You regions
# and chosen by default instead of "Auto (all countries)", which mixes random countries.
# Nothing else in the app is changed.
# Usage: apps/tikwok-tv/build.sh <output-dir>
set -eu

VERSION=8.0.2
SHA256=e9d0e4fb350e6ef3da383ba89473f015e7ace052a92f33a103f692eced8361af
URL="https://github.com/EZQ-ER/TikWok-TV/releases/download/Stable/TikWok_TV_$VERSION.ipk"

OUT="$(mkdir -p "$1" && cd "$1" && pwd)"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

curl -sfL -o "$WORK/upstream.ipk" "$URL"
echo "$SHA256  $WORK/upstream.ipk" | shasum -a 256 -c -
(cd "$WORK" && ar x upstream.ipk && tar xzf data.tar.gz)
APP="$WORK/usr/palm/applications/com.tikwok.tv.ezq"

python3 -I - "$APP/app.js" <<'EOF'
import sys
path = sys.argv[1]
js = open(path, encoding='utf-8').read()
for old, new in [
    # the region list (app.js is minified in the release)
    ('o={AU:"Australia",', 'o={AM:"Armenia",AU:"Australia",'),
    # the default region
    ('toUpperCase();v="AUTO"}', 'toUpperCase();v="AM"}'),
    # settings version: a region saved before this build is reset once, so Armenia applies
    ('"2"!==l("regv","")&&(v="",f("regv","2"))', '"3"!==l("regv","")&&(v="",f("regv","3"))'),
]:
    if js.count(old) != 1:
        sys.exit(f'app.js: expected exactly one {old!r}')
    js = js.replace(old, new)
open(path, 'w', encoding='utf-8').write(js)
EOF

# Repack with upstream's own control part instead of ares-package, which minifies the JS again
# and so would change more than the lines above.
# macOS ar writes its own archive flavour, so the plain ar archive an IPK is is written here.
(cd "$WORK" && COPYFILE_DISABLE=1 tar --no-xattrs --uid 0 --gid 0 -czf data.tar.gz usr)
python3 -I - "$WORK" "$OUT/com.tikwok.tv.ezq_${VERSION}_all.ipk" <<'EOF'
import sys, time
work, out = sys.argv[1], sys.argv[2]
with open(out, 'wb') as ipk:
    ipk.write(b'!<arch>\n')
    for name in ('debian-binary', 'control.tar.gz', 'data.tar.gz'):
        data = open(f'{work}/{name}', 'rb').read()
        header = f'{name:<16}{int(time.time()):<12}{0:<6}{0:<6}{100644:<8}{len(data):<10}`\n'
        ipk.write(header.encode() + data + (b'\n' if len(data) % 2 else b''))
EOF
cp "$APP/largeIcon.png" "$OUT/icon.png"
