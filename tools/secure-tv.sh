#!/bin/sh
# Locks down a rooted TV: SSH as root with your key only, telnet off, LG firmware updates blocked.
# Run it after rooting and the reboot. Safe to run again.
# Usage: tools/secure-tv.sh <tv-ip> [<public-key-file>]     (default key: ~/.ssh/id_ed25519.pub)
set -eu

TV="${1:?usage: tools/secure-tv.sh <tv-ip> [<public-key-file>]}"
PUB="${2:-$HOME/.ssh/id_ed25519.pub}"
KEY="${PUB%.pub}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
HB=/media/developer/apps/usr/palm/services/org.webosbrew.hbchannel.service
PREFS=/var/luna/preferences

ssh_tv() {
    ssh -i "$KEY" -o IdentitiesOnly=yes -o BatchMode=yes -o ConnectTimeout=8 \
        -o StrictHostKeyChecking=accept-new "root@$TV" "$@"
}

if ! ssh_tv true 2>/dev/null; then
    LINE="$(cat "$PUB")"
    case "$LINE" in
        ssh-ed25519\ *|ssh-rsa\ *|ecdsa-sha2-*) ;;
        *) echo "$PUB does not look like an SSH public key" >&2; exit 1 ;;
    esac
    case "$LINE" in *\'*) echo "$PUB contains a quote" >&2; exit 1 ;; esac

    echo "Putting $PUB on the TV over telnet and starting SSH..."
    python3 -I "$ROOT/tools/tv-telnet.py" "$TV" "mkdir -p /home/root/.ssh && chmod 700 /home/root/.ssh \
&& echo '$LINE' >> /home/root/.ssh/authorized_keys && chmod 600 /home/root/.ssh/authorized_keys \
&& touch $PREFS/webosbrew_sshd_enabled && mkdir -p /var/lib/webosbrew/sshd \
&& (pidof dropbear >/dev/null || $HB/bin/dropbear -R)" 4 >/dev/null
    sleep 1
    ssh_tv true || { echo "SSH with $KEY still fails; telnet is left on" >&2; exit 1; }
fi

echo "Turning telnet off, blocking LG updates, dropping the default password..."
ssh_tv "touch $PREFS/webosbrew_sshd_enabled $PREFS/webosbrew_telnet_disabled $PREFS/webosbrew_block_updates \
; grep -q ' /etc/shadow ' /proc/mounts && umount /etc/shadow; killall telnetd 2>/dev/null; sync; true"
ssh_tv 'id; ls /var/luna/preferences | grep webosbrew_'
echo "Done: ssh -i $KEY root@$TV"
