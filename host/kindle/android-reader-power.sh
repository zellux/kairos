#!/bin/sh
# A persistent native event listener, outside Android's cgroup/PID namespace.
set -eu
READER=$1
SCRIPT_DIR=$(CDPATH= cd "$(dirname "$0")" && pwd)
. "$SCRIPT_DIR/android-common.sh"
. "$SCRIPT_DIR/android-reader-common.sh"
. "$SCRIPT_DIR/android-host-ui-common.sh"
. "$SCRIPT_DIR/android-reader-power-common.sh"
FRAMEWORK=$(cat "$READER/framework.session")
KEEP_VIRTUAL_AWAKE=${ANDROID_READER_KEEP_VIRTUAL_AWAKE:-1}
case "$KEEP_VIRTUAL_AWAKE" in 0|1) ;; *) exit 1 ;; esac
printf 'keep_virtual_awake=%s\n' "$KEEP_VIRTUAL_AWAKE" >"$READER/power-profile.txt"
reader_lease_alive "$READER"
mkfifo "$READER/power.events"
listener=
listener_stamp=
cleanup_power() {
    if [ -n "$listener" ] && [ "$(process_start_time "$listener")" = "$listener_stamp" ]; then
        kill -TERM "$listener" 2>/dev/null || true
    fi
    rm -f "$READER/power.events"
}
trap cleanup_power EXIT
trap 'exit 1' HUP INT TERM
lipc-wait-event -m com.lab126.powerd goingToScreenSaver,outOfScreenSaver >"$READER/power.events" &
listener=$!
listener_stamp=$(process_start_time "$listener")
exec 7<"$READER/power.events"
touch "$READER/power.ready"
while IFS= read -r event <&7; do
    reader_lease_alive "$READER" || exit 0
    rc=0
    case "$event" in
        *goingToScreenSaver*) reader_power_sleep || rc=$? ;;
        *outOfScreenSaver*) reader_power_wake || rc=$? ;;
    esac
    if [ "$rc" != 0 ]; then
        echo power-transition-failed >"$READER/exit.reason"
        touch "$READER/exit"
        exit 1
    fi
done
echo power-listener-exited >"$READER/exit.reason"
touch "$READER/exit"
exit 1
