#!/bin/sh
# A software composite snapshot, with no FBO or real framebuffer access.
set -eu
SCRIPT_DIR=$(CDPATH= cd "$(dirname "$0")" && pwd)
. "$SCRIPT_DIR/android-common.sh"
OUTPUT=$1
android() { "$SCRIPT_DIR/android-shell.sh" "$@"; }
container_running
[ "$(android /system/bin/getprop sys.kindle.headless)" = 1 ]
[ "$(android /system/bin/getprop sys.kindle.frames)" = 0 ]
# A Colorsoft P6 is 6,471,953 bytes. Keep 16 MiB free for recovery logs,
# lock cleanup, and other native users of this filesystem. Check before
# requesting a frame or truncating any existing destination.
capture_parent=$(dirname "$OUTPUT")
[ ! -d "$OUTPUT" ]
space_table=$(busybox df -Pk "$capture_parent")
available_kib=$(printf '%s\n' "$space_table" | busybox awk 'END {print $4}')
case "$available_kib" in ''|*[!0-9]*) echo 'cannot determine capture storage headroom' >&2; exit 1 ;; esac
[ "$available_kib" -ge 22705 ] || {
    echo "insufficient capture storage: available_kib=$available_kib required_kib=22705 reserve_kib=16384" >&2
    exit 1
}
umask 077
CAPTURE_TMP=$(mktemp "$OUTPUT.tmp.XXXXXX")
trap 'rm -f "$CAPTURE_TMP"' EXIT
trap 'exit 1' HUP INT TERM
android /system/bin/rm -f /data/misc/kindle-capture/frame.ppm.tmp
android /system/bin/setprop sys.kindle.capture request
# AOSP N's privileged debug transaction 1004 only requests a full repaint.
android /system/bin/service call SurfaceFlinger 1004
i=0
while [ "$i" -lt 10 ]; do
    result=$(android /system/bin/getprop sys.kindle.capture)
    [ "$result" != done ] || break
    [ "$result" != error ] || exit 1
    i=$((i+1))
    sleep 1
done
[ "$i" -lt 10 ]
android /system/bin/cat /data/misc/kindle-capture/frame.ppm >"$CAPTURE_TMP"
[ "$(wc -c <"$CAPTURE_TMP")" -eq 6471953 ]
# Do not retain a second 6.2 MiB copy in the guest's page cache after export.
android /system/bin/rm -f /data/misc/kindle-capture/frame.ppm
[ "$(android /system/bin/getprop sys.kindle.frames)" = 0 ]
mv -f "$CAPTURE_TMP" "$OUTPUT"
echo HEADLESS_COMPOSITE_CAPTURE_PASS
