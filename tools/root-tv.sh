#!/bin/sh
# Roots an LG webOS TV with SlopBro (throwaway96/slopbro, AGPL-3.0), pinned to the commit that
# rooted an OLED55C1RLA (webOS 6.5.3, firmware 03.53.45) on 2026-12-12. See ROOTING.md first.
# Usage: tools/root-tv.sh <tv-ip> [<webos-major-version>]     e.g. tools/root-tv.sh 192.168.10.220 6
set -eu

SLOPBRO_COMMIT=f76b717c7e7b537158bca9969a2675f847019c51
TV="${1:?usage: tools/root-tv.sh <tv-ip> [<webos-major-version>]}"
WEBOS="${2:-6}"
WORK="${TMPDIR:-/tmp}/slopbro"

if [ ! -d "$WORK/.git" ]; then
    git clone -q https://github.com/throwaway96/slopbro "$WORK"
fi
git -C "$WORK" fetch -q origin
git -C "$WORK" -c advice.detachedHead=false checkout -q "$SLOPBRO_COMMIT"

# The address the TV can reach this computer on (SlopBro serves the exploit page from it).
if command -v ip >/dev/null 2>&1; then
    LOCAL_IP="$(ip route get "$TV" | sed -n 's/.* src \([0-9.]*\).*/\1/p')"
else
    IFACE="$(route -n get "$TV" | awk '/interface:/{print $2}')"
    LOCAL_IP="$(/sbin/ifconfig "$IFACE" | awk '/inet /{print $2; exit}')"
fi
[ -n "$LOCAL_IP" ] || { echo "Cannot find this computer's address towards $TV" >&2; exit 1; }

echo "Accept the pairing prompt on the TV."
cd "$WORK"
python3 -I slopbro.py --debug --webos-version "$WEBOS" --local-ip "$LOCAL_IP" "$TV"
