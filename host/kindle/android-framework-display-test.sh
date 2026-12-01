#!/bin/sh
# Briefly show the live app from a framework test; no host input or SIGSTOP.
set -eu
SCRIPT_DIR=$(CDPATH= cd "$(dirname "$0")" && pwd)
. "$SCRIPT_DIR/android-common.sh"
export A
FRAMEWORK=$1
[ ! -e "$RUN/display.blocked" ] || { echo 'physical display tests blocked pending host touch recovery investigation' >&2; exit 1; }
[ "$(id -u)" = 0 ]
case "$FRAMEWORK" in /var/local/android-framework.*) ;; *) exit 1 ;; esac
[ "$(cat "$RUN/framework.lock/session")" = "$FRAMEWORK" ]
[ ! -e "$FRAMEWORK/done" ] && [ ! -e "$FRAMEWORK/release" ]
container_running
cmp -s "$FRAMEWORK/init.identity" "$RUN/init.identity"
android() { "$SCRIPT_DIR/android-shell.sh" "$@"; }
[ "$(android /system/bin/getprop sys.kindle.headless)" = 1 ]
[ "$(android /system/bin/getprop sys.kindle.frames)" = 0 ]
[ "$(android /system/bin/getprop sys.kindle.display)" != 1 ]
android /system/bin/dumpsys activity activities >"$FRAMEWORK/display-preflight.txt"
busybox grep -q 'mResumedActivity.*com.tencent.weread.eink/' "$FRAMEWORK/display-preflight.txt"
mkdir "$RUN/display.lock"
SESSION=$(mktemp -d /var/local/android-display.XXXXXX)
chmod 0700 "$SESSION"
echo "$SESSION" >"$RUN/display.lock/session"
echo "$FRAMEWORK" >"$SESSION/framework.session"
cp "$RUN/init.identity" "$SESSION/init.identity"
trap '"$SCRIPT_DIR/android-framework-display-recover.sh" "$A" "$SESSION"' EXIT
trap 'exit 1' HUP INT TERM
# This watchdog remains outside Android's cgroup and independent of SSH.
setsid sh -c 'sleep 50; exec "$1/android-framework-display-recover.sh" "$2" "$3"' \
    sh "$SCRIPT_DIR" "$A" "$SESSION" >"$SESSION/watchdog.log" 2>&1 </dev/null &
# Both recoveries restore the same original power state, even if they overlap.
cp "$FRAMEWORK/power.original" "$SESSION/power.original"
umask 077
fb_geometry
busybox dd if=/dev/fb0 of="$SESSION/original.bgra.tmp" bs="$FB_STRIDE" count="$FB_HEIGHT" 2>/dev/null
[ "$(busybox stat -c %s "$SESSION/original.bgra.tmp")" = "$FB_BYTES" ]
mv "$SESSION/original.bgra.tmp" "$SESSION/original.bgra"
android /system/bin/setprop sys.kindle.display 1
android /system/bin/setprop sys.kindle.headless 0
android /system/bin/service call SurfaceFlinger 1004
i=0
while [ "$i" -lt 12 ]; do
    frames=$(android /system/bin/getprop sys.kindle.frames)
    case "$frames" in ''|*[!0-9]*) exit 1 ;; esac
    [ "$frames" = 0 ] || break
    sleep 1
    i=$((i+1))
done
[ "$frames" -gt 0 ]
echo "APPLICATION_DISPLAY_PASS frames=$frames session=$SESSION"
sleep 10
# Recovery stops Android before restoring the original on-device pixels.
