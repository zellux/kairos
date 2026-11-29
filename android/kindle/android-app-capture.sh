#!/bin/sh
# Capture the Android composite only; never read the native Kindle framebuffer.
set -eu
SCRIPT_DIR=$(CDPATH= cd "$(dirname "$0")" && pwd)
. "$SCRIPT_DIR/android-common.sh"
OUTPUT=$1
[ ! -L "$OUTPUT" ]
android() { "$SCRIPT_DIR/android-shell.sh" "$@"; }
container_running
if [ "$(android /system/bin/getprop sys.kindle.headless)" = 1 ]; then
    exec "$SCRIPT_DIR/android-headless-capture.sh" "$OUTPUT"
fi
SESSION=$(cat "$RUN/foreground.lock/session")
[ ! -e "$SESSION/done" ]
cmp -s "$SESSION/init.identity" "$RUN/init.identity"
grep -qx display-on "$SESSION/journal"
[ "$(android /system/bin/getprop sys.kindle.display)" = 1 ]
android /system/bin/log -t KindleBench 'capture begin'
android /system/bin/setprop sys.kindle.capture request
android /system/bin/service call SurfaceFlinger 1004 >/dev/null
i=0
while [ "$i" -lt 15 ]; do
    result=$(android /system/bin/getprop sys.kindle.capture)
    [ "$result" != done ] || break
    [ "$result" != error ] || exit 1
    [ ! -e "$SESSION/done" ]
    sleep 1
    i=$((i+1))
done
[ "$result" = done ]
umask 077
android /system/bin/cat /data/misc/kindle-capture/frame.ppm >"$OUTPUT"
chmod 0600 "$OUTPUT"
android /system/bin/rm -f /data/misc/kindle-capture/frame.ppm
echo ANDROID_COMPOSITE_CAPTURE_PASS
