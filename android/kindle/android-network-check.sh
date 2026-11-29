#!/bin/sh
# Require a real Android default network and a verified HTTPS transaction.
set -eu
SCRIPT_DIR=$(CDPATH= cd "$(dirname "$0")" && pwd)
. "$SCRIPT_DIR/android-common.sh"
SESSION=$1
android() { "$SCRIPT_DIR/android-shell.sh" "$@"; }
container_running
cmp -s "$SESSION/init.identity" "$RUN/init.identity"
android /system/bin/setprop ctl.start network-probe
i=0
while [ "$i" -lt 55 ]; do
    [ "$(android /system/bin/getprop sys.kindle.network_probe)" != pass ] || break
    i=$((i+1))
    sleep 1
done
android /system/bin/dumpsys connectivity >"$SESSION/connectivity.txt"
android /system/bin/dumpsys ethernet >"$SESSION/ethernet.txt"
android /system/bin/sh -c 'ip addr show eth0; ip rule; ip route show table all' >"$SESSION/guest-network.txt"
[ "$i" -lt 55 ] || { echo 'Android DNS/verified HTTPS probe failed' >&2; exit 1; }
busybox grep -Eq 'Active default network: [1-9][0-9]*' "$SESSION/connectivity.txt"
cmp /proc/net/route "$SESSION/host-route.before"
if [ -f "$SESSION/host-iptables.before" ]; then
    iptables-save >"$SESSION/host-iptables.after"
    # iptables-save includes timestamps and live chain counters even without -c.
    for phase in before after; do
        busybox sed -E '/^#/d; s/\[[0-9]+:[0-9]+\]/[COUNTERS]/g' \
            "$SESSION/host-iptables.$phase" >"$SESSION/host-iptables.rules.$phase"
    done
    cmp "$SESSION/host-iptables.rules.before" "$SESSION/host-iptables.rules.after"
fi
echo DEFAULT_ETHERNET_DNS_AND_VERIFIED_HTTPS_PASS
