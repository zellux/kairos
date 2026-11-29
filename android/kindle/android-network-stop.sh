#!/bin/sh
# Never signal an unrelated host process using only a stale helper pidfile.
set -eu
. "$(dirname "$0")/android-common.sh"
N=$RUN/network
[ -d "$N" ] || exit 0
mkdir "$N/stopping" 2>/dev/null || exit 1
trap 'rmdir "$N/stopping"' EXIT
helper_running() {
    [ -r "$N/helper.identity" ] || return 1
    read -r net_pid net_started <"$N/helper.identity" || return 1
    case "$net_pid:$net_started" in *[!0-9:]*|:*|*:) return 1 ;; esac
    [ "$net_pid" -gt 1 ] || return 1
    [ "$(process_start_time "$net_pid")" = "$net_started" ] || return 1
    [ "$(readlink /proc/$net_pid/exe)" = "$A/slirp4netns" ] || return 1
    kill -0 "$net_pid" 2>/dev/null
}
if helper_running; then
    kill -TERM "$net_pid"
    i=0
    while helper_running && [ "$i" -lt 5 ]; do
        i=$((i+1))
        sleep 1
    done
    if helper_running; then kill -KILL "$net_pid"; fi
fi
if helper_running; then
    echo 'network helper did not stop; preserving state' >&2
    exit 1
fi
# Removing the saved init identity also ends the companion pipe watcher.
rm -f "$N/init.identity" "$N/helper.identity" "$N/ready"
if [ -f "$N/slirp.log" ]; then mv "$N/slirp.log" "$RUN/slirp.last.log"; fi
rmdir "$N/stopping"
trap - EXIT
rmdir "$N"
echo USERSPACE_NETWORK_STOP_PASS
