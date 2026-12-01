#!/bin/sh
# Short display-only test: no touch grab, host process signals, or modesetting.
# Owns a new container. Requires the core container to be stopped beforehand.
set -eu
SCRIPT_DIR=$(CDPATH= cd "$(dirname "$0")" && pwd)
. "$SCRIPT_DIR/android-common.sh"
export A
[ ! -e "$RUN/display.blocked" ] || { echo 'physical display tests blocked pending host touch recovery investigation' >&2; exit 1; }
MODE=${1:---surface}
case "$MODE" in --hal|--surface) ;; *) echo 'usage: android-display-test.sh [--hal|--surface]' >&2; exit 1 ;; esac
[ "$(id -u)" = 0 ]
mkdir -p "$RUN"
mkdir "$RUN/display.lock" 2>/dev/null || { echo 'display test/recovery already active' >&2; exit 1; }
if container_process; then
    rmdir "$RUN/display.lock"
    echo 'stop the existing container first' >&2
    exit 1
fi
SESSION=$(mktemp -d /var/local/android-display.XXXXXX)
chmod 0700 "$SESSION"
echo "$SESSION" >"$RUN/display.lock/session"
cleanup() { "$SCRIPT_DIR/android-display-recover.sh" "$A" "$SESSION"; }
trap cleanup EXIT
trap 'exit 1' HUP INT TERM
# Arm before changing power state, starting Android, or copying host pixels.
setsid sh -c 'sleep 50; exec "$1/android-display-recover.sh" "$2" "$3"' \
    sh "$SCRIPT_DIR" "$A" "$SESSION" >"$SESSION/watchdog.log" 2>&1 </dev/null &
lipc-get-prop com.lab126.powerd preventScreenSaver >"$SESSION/power.original"
lipc-set-prop com.lab126.powerd preventScreenSaver 1
ANDROID_DISPLAY=1 "$SCRIPT_DIR/android-start.sh"
cp "$RUN/init.identity" "$SESSION/init.identity"
"$SCRIPT_DIR/android-shell.sh" /system/bin/kindle_graphics_test --fb-info
# Save exactly the tested visible region. Keep the user's pixels on device.
umask 077
fb_geometry
busybox dd if=/dev/fb0 of="$SESSION/original.bgra.tmp" bs="$FB_STRIDE" count="$FB_HEIGHT" 2>/dev/null
[ "$(busybox stat -c %s "$SESSION/original.bgra.tmp")" = "$FB_BYTES" ]
mv "$SESSION/original.bgra.tmp" "$SESSION/original.bgra"
"$SCRIPT_DIR/android-shell.sh" /system/bin/setprop sys.kindle.frames 0
"$SCRIPT_DIR/android-shell.sh" /system/bin/setprop sys.kindle.display 1
if [ "$MODE" = --hal ]; then
    busybox timeout 12 "$SCRIPT_DIR/android-shell.sh" /system/bin/kindle_graphics_test --post
else
    "$SCRIPT_DIR/android-shell.sh" /system/bin/setprop ctl.start surfaceflinger
    i=0
    while [ "$i" -lt 8 ]; do
        if "$SCRIPT_DIR/android-shell.sh" /system/bin/service check SurfaceFlinger | busybox grep -q ': found'; then break; fi
        i=$((i + 1))
        sleep 1
    done
    busybox timeout 8 "$SCRIPT_DIR/android-shell.sh" /system/bin/kindle_surface_test
fi
frames=$("$SCRIPT_DIR/android-shell.sh" /system/bin/getprop sys.kindle.frames)
case "$frames" in ''|*[!0-9]*) exit 1 ;; esac
[ "$frames" -gt 0 ]
echo "DISPLAY_TEST_PASS mode=$MODE completed_frames=$frames"
# EXIT trap stops Android, restores pixels and power; watchdog retries if needed.
