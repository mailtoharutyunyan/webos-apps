#!/bin/sh
# Makes a rooted TV install new versions of this repository's apps by itself, once a day, without
# asking. Only apps already on the TV are updated, and never the one on the screen. Safe to run again.
# Usage: tools/tv-auto-update.sh <tv-ip> [--remove | --log]
set -eu

TV="${1:?usage: tools/tv-auto-update.sh <tv-ip> [--remove | --log]}"
ACTION="${2:-}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SCRIPT=/var/lib/webosbrew/webos-apps-update.js
STATE=/var/lib/webosbrew/webos-apps-update.json
LOG=/var/lib/webosbrew/webos-apps-update.log
BOOT=/var/lib/webosbrew/init.d/60-webos-apps-update
PID=/tmp/webos-apps-update.pid

ssh_tv() { ssh -i "$HOME/.ssh/id_ed25519" -o IdentitiesOnly=yes -o BatchMode=yes -o ConnectTimeout=8 "root@$TV" "$@"; }

case "$ACTION" in
    --log) ssh_tv "tail -n 50 $LOG"; exit ;;
    --remove)
        ssh_tv "[ -f $PID ] && kill \$(cat $PID) 2>/dev/null; rm -f $BOOT $SCRIPT $STATE $LOG $PID"
        echo "Automatic updates are off"; exit ;;
    "") ;;
    *) echo "unknown option $ACTION" >&2; exit 1 ;;
esac

ssh_tv "cat > $SCRIPT" <"$ROOT/tools/tv-auto-update.js"
ssh_tv "mkdir -p /var/lib/webosbrew/init.d && cat > $BOOT && chmod +x $BOOT" <<EOF
#!/bin/sh
# Installs new versions of the webos-apps apps once a day: tools/tv-auto-update.sh in that repository.
[ -f $PID ] && kill \$(cat $PID) 2>/dev/null
[ -f $LOG ] && tail -n 200 $LOG > $LOG.new && mv $LOG.new $LOG
nohup node $SCRIPT >>$LOG 2>&1 </dev/null &
echo \$! > $PID
EOF
echo "Checking for updates now..."
ssh_tv "node $SCRIPT --now 2>&1 | tee -a $LOG; $BOOT; sleep 1; kill -0 \$(cat $PID)"
echo "Automatic updates are on"
