#!/bin/sh
# Host-side userspace NAT. Only slirp's setup child enters Android's netns.
set -eu
SCRIPT_DIR=$(CDPATH= cd "$(dirname "$0")" && pwd)
. "$SCRIPT_DIR/android-common.sh"
export A
container_running || { echo 'Android is not running' >&2; exit 1; }
[ "$(readlink /proc/$pid/ns/net)" != "$(readlink /proc/1/ns/net)" ] || {
    echo 'refusing to attach slirp to the host network namespace' >&2; exit 1;
}
[ -x "$A/slirp4netns" ]
target_pid=$pid
N=$RUN/network
umask 077
mkdir "$N" || { echo 'network state already exists; inspect/stop it first' >&2; exit 1; }
trap '"$SCRIPT_DIR/android-network-stop.sh"' EXIT
trap 'exit 1' HUP INT TERM
cp "$RUN/init.identity" "$N/init.identity"
set -- --mtu=1500 --disable-host-loopback --exit-fd=0 --ready-fd=3
case "${ANDROID_NETWORK_CONFIGURE:-0}" in
0) ;; # Android EthernetService and DHCP own the guest IP configuration.
1) set -- "$@" --configure ;; # Core-only diagnostics, without system_server.
*) exit 1 ;;
esac
# EOF on the pipe stops slirp even if SSH disappears and recovery kills init.
# The watcher checks both saved identity and actual namespace identity.
{
    trap - EXIT HUP INT TERM
    while cmp -s "$N/init.identity" "$RUN/init.identity" && container_running; do
        sleep 2
    done
} | "$A/slirp4netns" "$@" "$target_pid" eth0 \
    3>"$N/ready" >"$N/slirp.log" 2>&1 &
net_pid=$!
net_started=$(process_start_time "$net_pid")
printf '%s %s\n' "$net_pid" "$net_started" >"$N/helper.identity"
i=0
while [ ! -s "$N/ready" ] && kill -0 "$net_pid" 2>/dev/null && [ "$i" -lt 10 ]; do
    i=$((i+1))
    sleep 1
done
[ -s "$N/ready" ] || { cat "$N/slirp.log" >&2; exit 1; }
container_running
cmp -s "$N/init.identity" "$RUN/init.identity"
trap - EXIT
echo "USERSPACE_NETWORK_READY helper_pid=$net_pid interface=eth0 private_netns=true"
