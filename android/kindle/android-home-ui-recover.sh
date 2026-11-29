#!/bin/sh
set -eu
A=$1
SESSION=$2
SCRIPT_DIR=$(CDPATH= cd "$(dirname "$0")" && pwd)
export A
. "$SCRIPT_DIR/android-common.sh"
. "$SCRIPT_DIR/android-host-ui-common.sh"
[ ! -e "$SESSION/done" ] || exit 0
[ "$(cat "$RUN/home-ui.lock/session")" = "$SESSION" ] || exit 1
mkdir "$SESSION/recovering" 2>/dev/null || exit 0
trap 'rmdir "$SESSION/recovering"' EXIT
host_ui_resume "$SESSION"
if [ -e "$SESSION/host-ui/pause-attempted" ]; then
    host_ui_refresh "$SESSION"
fi
if [ -f "$SESSION/power.original" ]; then
    lipc-set-prop com.lab126.powerd preventScreenSaver "$(cat "$SESSION/power.original")"
fi
touch "$SESSION/done"
rm "$RUN/home-ui.lock/session"
rmdir "$RUN/home-ui.lock"
echo HOME_UI_RECOVERY_PASS
