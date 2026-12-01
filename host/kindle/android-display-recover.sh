#!/bin/sh
# Independent of SSH. Stop our display container before restoring host pixels.
set -eu
A=$1
SESSION=$2
SCRIPT_DIR=$(CDPATH= cd "$(dirname "$0")" && pwd)
export A
. "$SCRIPT_DIR/android-common.sh"
[ ! -e "$SESSION/done" ] || exit 0
[ -r "$RUN/display.lock/session" ] && [ "$(cat "$RUN/display.lock/session")" = "$SESSION" ] || {
    echo 'display recovery refused: session no longer owns the display lock' >&2
    exit 1
}
mkdir "$SESSION/recovering" 2>/dev/null || exit 0
trap 'rmdir "$SESSION/recovering"' EXIT
# A failed start can leave an identity before android-start.sh returns. The
# session owns any such init because the test required a stopped container.
if container_process; then
    if [ -f "$SESSION/init.identity" ] && ! cmp -s "$SESSION/init.identity" "$RUN/init.identity"; then
        echo 'display recovery refused: another container replaced the test' >&2
        exit 1
    fi
    "$SCRIPT_DIR/android-stop.sh"
fi
if [ -f "$SESSION/original.bgra" ]; then
    fb_geometry
    [ "$(busybox stat -c %s "$SESSION/original.bgra")" = "$FB_BYTES" ]
    busybox dd if="$SESSION/original.bgra" of=/dev/fb0 bs="$FB_STRIDE" count="$FB_HEIGHT" conv=notrunc 2>/dev/null
    busybox timeout 6 /mnt/us/libkh/bin/fbink -q -w -W GC16 -s
    rm "$SESSION/original.bgra"
fi
rm -f "$SESSION/original.bgra.tmp"
if [ -f "$SESSION/power.original" ]; then
    lipc-set-prop com.lab126.powerd preventScreenSaver "$(cat "$SESSION/power.original")"
fi
touch "$SESSION/done"
rm -f "$RUN/display.lock/session"
rmdir "$RUN/display.lock"
echo DISPLAY_RECOVERY_PASS
