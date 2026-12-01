#!/bin/sh
# Bounded foreground trial (docs/foreground-session.md): hand the panel and
# touch from the native Kindle UI to a running framework session's Android,
# then give them back. Requires the owner to watch and confirm afterwards.
#
#   android-foreground-test.sh --owner-present FRAMEWORK_SESSION [SECONDS]
set -eu
SCRIPT_DIR=$(CDPATH= cd "$(dirname "$0")" && pwd)
. "$SCRIPT_DIR/android-common.sh"
. "$SCRIPT_DIR/android-host-ui-common.sh"
export A
MANAGED=
case "${1:-}" in
    --owner-present) FRAMEWORK=${2:-}; LIMIT=${3:-60} ;;
    --managed)
        MANAGED=${2:-}; FRAMEWORK=${3:-}; LIMIT=0
        . "$SCRIPT_DIR/android-reader-common.sh"
        . "$SCRIPT_DIR/android-native-startup-common.sh"
        reader_lease_alive "$MANAGED"
        READER=$MANAGED
        printf '%s %s\n' "$$" "$(process_start_time "$$")" >"$MANAGED/foreground.owner"
        ;;
    *) echo 'usage: android-foreground-test.sh --owner-present FRAMEWORK [SECONDS] | --managed READER FRAMEWORK' >&2; exit 1 ;;
esac
REFRESH=${ANDROID_FOREGROUND_REFRESH:-damage}
case "$REFRESH" in full|damage) ;; *) echo 'ANDROID_FOREGROUND_REFRESH must be full or damage' >&2; exit 1 ;; esac
case "$FRAMEWORK" in /var/local/android-framework.*) ;; *) echo 'invalid framework session' >&2; exit 1 ;; esac
case "$LIMIT" in ''|*[!0-9]*) exit 1 ;; esac
[ -n "$MANAGED" ] || { [ "$LIMIT" -ge 5 ] && [ "$LIMIT" -le 300 ]; }
[ "$(id -u)" = 0 ]

android() {
    if [ -n "$MANAGED" ]; then busybox timeout 8 "$SCRIPT_DIR/android-shell.sh" "$@"
    else "$SCRIPT_DIR/android-shell.sh" "$@"; fi
}
uptime_s() { read -r up rest </proc/uptime; echo "${up%%.*}"; }

# Preflight: nothing below changes state.
[ "$(cat "$RUN/framework.lock/session")" = "$FRAMEWORK" ]
[ ! -e "$FRAMEWORK/done" ] && [ ! -e "$FRAMEWORK/release" ]
container_running
cmp -s "$FRAMEWORK/init.identity" "$RUN/init.identity"
[ -f "$FRAMEWORK/power.original" ]
for lock in display.lock foreground.lock home-ui.lock app.lock; do
    [ ! -d "$RUN/$lock" ] || { echo "another session holds $lock" >&2; exit 1; }
done
[ "$(android /system/bin/getprop sys.kindle.headless)" = 1 ]
[ "$(android /system/bin/getprop sys.kindle.frames)" = 0 ]
[ "$(android /system/bin/getprop sys.kindle.display)" != 1 ]
android /system/bin/dumpsys activity activities >"$FRAMEWORK/foreground-preflight.txt"
if [ -n "$MANAGED" ]; then
    [ "$(android /system/bin/getprop sys.kindle.controls)" = ready ]
    [ "$(cat "$MANAGED/framework.session")" = "$FRAMEWORK" ]
    # Serialize partial entry with reader recovery until the first frame.
    reader_lock_control
    reader_lease_alive "$MANAGED"
else
    busybox grep -q 'mResumedActivity.*com.tencent.weread.eink/' "$FRAMEWORK/foreground-preflight.txt"
fi
android /system/bin/sh -c '[ ! -e /dev/input/event1 ]'
host_ui_check
"$A/kindle-input-test" --inspect
[ -x /usr/bin/xrefresh ] && [ -x /mnt/us/libkh/bin/fbink ]
touch_major=$(busybox stat -c %t /dev/input/event1)
touch_minor=$(busybox stat -c %T /dev/input/event1)

mkdir "$RUN/foreground.lock"
SESSION=$(mktemp -d /var/local/android-foreground.XXXXXX)
chmod 0700 "$SESSION"
echo "$SESSION" >"$RUN/foreground.lock/session"
echo "$FRAMEWORK" >"$SESSION/framework.session"
if [ -n "$MANAGED" ]; then
    echo "$MANAGED" >"$SESSION/reader.session"
    echo "$SESSION" >"$MANAGED/foreground.session"
fi
cp "$RUN/init.identity" "$SESSION/init.identity"
cp "$FRAMEWORK/power.original" "$SESSION/power.original"
fg_exit_recover() {
    if [ -n "$MANAGED" ]; then
        touch "$MANAGED/exit"
        reader_stop_worker "$MANAGED/power.owner"
    fi
    # Reader/watchdog cancellation may signal this worker group repeatedly.
    # Once rollback starts, give it an independent group so another TERM
    # cannot interrupt the very cleanup that releases native panel ownership.
    setsid "$SCRIPT_DIR/android-foreground-recover.sh" "$A" "$SESSION" 9>&- \
        >>"$SESSION/recovery.log" 2>&1 </dev/null &
    wait "$!"
}
trap fg_exit_recover EXIT
trap 'exit 1' HUP INT TERM

# Watchdog before any change. Outside Android's cgroup and independent of SSH:
# it recovers at the deadline or as soon as this shell disappears, retrying a
# failed recovery every 10 seconds, at most 6 times.
deadline=$(( $(uptime_s) + LIMIT + 90 ))
setsid sh -c '
    tries=0
    if [ -n "$6" ]; then
        A=$2
        . "$1/android-common.sh"
        . "$1/android-reader-common.sh"
    fi
    while [ ! -e "$3/done" ]; do
        read -r up rest </proc/uptime
        recover=0
        if [ -n "$6" ]; then
            reader_lease_alive "$6" || recover=1
            if [ ! -e "$6/foreground.active" ] && [ "${up%%.*}" -ge "$4" ]; then recover=1; fi
        elif [ "${up%%.*}" -ge "$4" ]; then recover=1
        fi
        if [ "$recover" = 1 ] || ! kill -0 "$5" 2>/dev/null; then
            "$1/android-foreground-recover.sh" "$2" "$3" && exit 0
            tries=$((tries + 1))
            [ "$tries" -lt 6 ] || exit 1
        fi
        sleep 10
    done' sh "$SCRIPT_DIR" "$A" "$SESSION" "$deadline" "$$" "$MANAGED" 9>&- >"$SESSION/watchdog.log" 2>&1 </dev/null &

log() { printf '%s\n' "$1" >>"$SESSION/journal"; }

host_ui_prepare "$SESSION"
log ui-prepared

# Android takes touch first: from here the native UI stops receiving taps, so
# none queue up in its evdev buffer while it is paused.
# EventHub opens the node on inotify IN_CREATE and never retries, so it must
# be root:input 0660 at creation: a setgid input directory plus umask 0.
# Only the container's private /dev tmpfs changes.
android /system/bin/sh -c "chown 0:1004 /dev/input && chmod 2755 /dev/input && umask 000 &&
    mknod -m 0660 /dev/input/event1 c $((0x$touch_major)) $((0x$touch_minor))"
touch "$SESSION/input.exposed"
[ "$(android /system/bin/stat -c %u:%g:%a /dev/input/event1)" = 0:1004:660 ]
log input-exposed
i=0
until "$A/kindle-input-test" --expect-held; do
    i=$((i + 1))
    [ "$i" -lt 10 ] || { echo 'Android did not take exclusive touch' >&2; exit 1; }
    sleep 1
done
log input-held

if [ -n "$MANAGED" ]; then
    android_phase "$MANAGED" native.foreground.prepared
    native_request_handoff "$MANAGED"
    android_phase "$MANAGED" native.foreground.accepted
fi
host_ui_pause "$SESSION"
log ui-paused

umask 077
fb_geometry
busybox dd if=/dev/fb0 of="$SESSION/original.bgra.tmp" bs="$FB_STRIDE" count="$FB_HEIGHT" 2>/dev/null
[ "$(busybox stat -c %s "$SESSION/original.bgra.tmp")" = "$FB_BYTES" ]
mv "$SESSION/original.bgra.tmp" "$SESSION/original.bgra"
log pixels-saved

# The native launcher redraws home as its child exits. Cover that final redraw
# only after native Xorg is paused, preserving the original pixels for rollback.
if [ -n "$MANAGED" ] && [ -f "$MANAGED/native.launcher" ] && [ ! -e "$MANAGED/native.retained" ]; then
    native_draw_waiting "$MANAGED"
    android_phase "$MANAGED" native.startup.covered
fi

# The held boot may have let Android's virtual display time out; touches on
# a sleeping display are dropped. Wake it and dismiss the keyguard first.
android /system/bin/input keyevent 224 || true
android /system/bin/wm dismiss-keyguard || true
touch "$SESSION/display.enabled"
android /system/bin/setprop sys.kindle.exit_request 0
android /system/bin/setprop sys.kindle.refresh "$REFRESH"
android /system/bin/setprop debug.sf.kindle_swaprect 0
printf 'refresh=%s swaprect=0\n' "$REFRESH" >"$SESSION/refresh-profile.txt"
android /system/bin/setprop sys.kindle.display 1
android /system/bin/setprop sys.kindle.headless 0
log display-on
android /system/bin/service call SurfaceFlinger 1004 >/dev/null
i=0
frames=0
while [ "$i" -lt 12 ]; do
    frames=$(android /system/bin/getprop sys.kindle.frames)
    case "$frames" in ''|*[!0-9]*) exit 1 ;; esac
    [ "$frames" = 0 ] || break
    sleep 1
    i=$((i + 1))
done
[ "$frames" -gt 0 ] || { echo 'no Android frame reached the panel' >&2; exit 1; }
echo "FOREGROUND_ACTIVE frames=$frames seconds=$LIMIT session=$SESSION"
if [ -n "$MANAGED" ]; then
    android_phase "$MANAGED" foreground.active
    touch "$MANAGED/foreground.active"
    reader_unlock_control
fi

end=$(( $(uptime_s) + LIMIT ))
reason=time-limit
last_tick=
was_asleep=0
tick_deadline=$(( $(uptime_s) + 25 ))
while [ -n "$MANAGED" ] || [ "$(uptime_s)" -lt "$end" ]; do
    if [ -n "$MANAGED" ]; then
        reader_lease_alive "$MANAGED" || { reason=reader-cancelled; break; }
        [ "$(android /system/bin/getprop init.svc.reader-controls)" = running ] || { reason=controls-exited; break; }
        if [ -e "$MANAGED/asleep" ]; then
            was_asleep=1
            tick_deadline=$(( $(uptime_s) + 25 ))
        else
            if [ "$was_asleep" = 1 ]; then tick_deadline=$(( $(uptime_s) + 25 )); was_asleep=0; fi
            tick=$(android /system/bin/getprop sys.kindle.controls_tick)
            if [ "$tick" != "$last_tick" ]; then last_tick=$tick; tick_deadline=$(( $(uptime_s) + 25 )); fi
            [ "$(uptime_s)" -lt "$tick_deadline" ] || { reason=controls-unresponsive; break; }
        fi
    fi
    if [ -e "$SESSION/exit" ]; then reason=host-request; break; fi
    if ! container_running || ! cmp -s "$SESSION/init.identity" "$RUN/init.identity"; then
        reason=android-exited; break
    fi
    if [ "$(android /system/bin/getprop sys.kindle.exit_request)" = 1 ]; then
        reason=android-request; break
    fi
    sleep 1
done
frames=$(android /system/bin/getprop sys.kindle.frames 2>/dev/null) || frames=unknown
echo "$reason" >"$SESSION/exit.reason"
echo "FOREGROUND_EXIT reason=$reason frames=$frames"
# EXIT trap: stop Android, restore pixels, resume and redraw the native UI.
