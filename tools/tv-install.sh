#!/bin/sh
# Installs an IPK on a rooted TV over root SSH.
# Usage: tools/tv-install.sh <tv-ip> <file.ipk> [<private-key>]     (default key: ~/.ssh/id_ed25519)
set -eu

TV="${1:?usage: tools/tv-install.sh <tv-ip> <file.ipk> [<private-key>]}"
IPK="${2:?usage: tools/tv-install.sh <tv-ip> <file.ipk> [<private-key>]}"
KEY="${3:-$HOME/.ssh/id_ed25519}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"

APP_ID="$(python3 -I -c 'import importlib.util,sys
spec = importlib.util.spec_from_file_location("p", sys.argv[1]); p = importlib.util.module_from_spec(spec); spec.loader.exec_module(p)
print(p.appinfo_from_ipk(open(sys.argv[2], "rb").read())["id"])' "$ROOT/tools/publish-hbrepo.py" "$IPK")"

ssh_tv() { ssh -i "$KEY" -o IdentitiesOnly=yes -o BatchMode=yes -o ConnectTimeout=8 "root@$TV" "$@"; }

echo "uploading $APP_ID"
ssh_tv "cat > /tmp/$APP_ID.ipk" <"$IPK"
echo "installing"
ssh_tv "luna-send -w 120000 -i luna://com.webos.appInstallService/dev/install \
'{\"id\":\"$APP_ID\",\"ipkUrl\":\"/tmp/$APP_ID.ipk\",\"subscribe\":true}' >/tmp/install.log 2>&1 &
for i in \$(seq 1 120); do grep -q -E '\"state\":\"installed\"|FAILED|\"returnValue\":false' /tmp/install.log && break; sleep 1; done
kill \$! 2>/dev/null; rm -f /tmp/$APP_ID.ipk
grep -q '\"state\":\"installed\"' /tmp/install.log" || { echo "install failed, see /tmp/install.log on the TV" >&2; exit 1; }
echo "installed $APP_ID"
