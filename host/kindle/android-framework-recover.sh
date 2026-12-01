#!/bin/sh
# Runs outside the test cgroup; also used by the detached watchdog.
set -eu
A=$1
SESSION=$2
SCRIPT_DIR=$(CDPATH= cd "$(dirname "$0")" && pwd)
export A
. "$SCRIPT_DIR/android-common.sh"
. "$SCRIPT_DIR/android-memory-budget.sh"
. "$SCRIPT_DIR/android-host-memory.sh"
[ ! -e "$SESSION/done" ] || exit 0
[ -r "$RUN/framework.lock/session" ] && [ "$(cat "$RUN/framework.lock/session")" = "$SESSION" ] || exit 1
mkdir "$SESSION/recovering" 2>/dev/null || exit 0
trap 'rmdir "$SESSION/recovering"' EXIT
if container_process; then
    if [ -f "$SESSION/init.identity" ] && ! cmp -s "$SESSION/init.identity" "$RUN/init.identity"; then
        echo 'framework recovery refused: container identity changed' >&2
        exit 1
    fi
    busybox timeout 5 "$SCRIPT_DIR/android-shell.sh" /system/bin/logcat -d -v threadtime \
        >"$SESSION/logcat.txt" 2>&1 || true
    busybox timeout 3 "$SCRIPT_DIR/android-shell.sh" /system/bin/df -h /data \
        >"$SESSION/data-space.txt" 2>&1 || true
    if [ -f "$SESSION/network.enabled" ]; then
        busybox timeout 5 "$SCRIPT_DIR/android-shell.sh" /system/bin/dumpsys ethernet >"$SESSION/ethernet-final.txt" 2>&1 || true
        busybox timeout 5 "$SCRIPT_DIR/android-shell.sh" /system/bin/dumpsys connectivity >"$SESSION/connectivity-final.txt" 2>&1 || true
        cp "$RUN/network/slirp.log" "$SESSION/slirp.log" 2>/dev/null || true
    fi
    if [ -f "$SESSION/cgroup" ]; then
        cg=$(cat "$SESSION/cgroup")
        case "$cg" in /sys/fs/cgroup/memory/wereader-android-*) ;; *) exit 1 ;; esac
        cat "$cg/memory.oom_control" >"$SESSION/memory.oom_control"
    fi
    "$SCRIPT_DIR/android-stop.sh"
fi
cp "$RUN/console.log" "$SESSION/console.log" 2>/dev/null || true
if [ -f "$SESSION/cgroup" ]; then
    cg=$(cat "$SESSION/cgroup")
    case "$cg" in /sys/fs/cgroup/memory/wereader-android-*) ;; *) exit 1 ;; esac
    if [ -d "$cg" ]; then
        cat "$cg/memory.oom_control" >"$SESSION/memory.oom_control"
        cat "$cg/memory.max_usage_in_bytes" >"$SESSION/memory.peak"
        cat "$cg/memory.failcnt" >"$SESSION/memory.failcnt"
        rmdir "$cg"
    fi
fi
# Restore host-wide state only after the container's memory is released.
# The foreground layer has already resumed Xorg/awesome before this runs.
host_kindle_ui_restore "$SESSION"
host_swappiness_restore "$SESSION"
host_overcommit_restore "$SESSION"
if [ -f "$SESSION/power.original" ]; then
    lipc-set-prop com.lab126.powerd preventScreenSaver "$(cat "$SESSION/power.original")"
fi
touch "$SESSION/done"
rm "$RUN/framework.lock/session"
rmdir "$RUN/framework.lock"
echo "FRAMEWORK_RECOVERY_PASS logs=$SESSION"
