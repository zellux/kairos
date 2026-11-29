#!/bin/sh
# One-second evdev ownership check. No touch event reads or screen changes.
set -eu
SCRIPT_DIR=$(CDPATH= cd "$(dirname "$0")" && pwd)
. "$SCRIPT_DIR/android-common.sh"
. "$SCRIPT_DIR/android-host-ui-common.sh"
case "${1:---inspect}" in
    --inspect) probe_mode=--inspect ;;
    --exclusive) probe_mode=--exclusive-test ;;
    *) echo 'usage: android-touch-test.sh [--inspect|--exclusive]' >&2; exit 1 ;;
esac
[ "$(id -u)" = 0 ]
host_ui_check
! container_process
for lock in framework.lock display.lock app.lock home-ui.lock; do [ ! -d "$RUN/$lock" ]; done
[ -x "$A/kindle-input-test" ]
busybox timeout 5 "$A/kindle-input-test" "$probe_mode"
host_ui_check
echo HOST_TOUCH_TEST_PASS
