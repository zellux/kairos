#!/bin/sh
# Native UI lifecycle only: no Android, framebuffer writes or input grabs.
set -eu
SCRIPT_DIR=$(CDPATH= cd "$(dirname "$0")" && pwd)
. "$SCRIPT_DIR/android-common.sh"
. "$SCRIPT_DIR/android-host-ui-common.sh"
export A
case "${1:---check}" in
    --check) host_ui_check; echo HOST_UI_PREFLIGHT_PASS; exit 0 ;;
    --cycle) ;;
    *) echo 'usage: android-home-ui-test.sh [--check|--cycle]' >&2; exit 1 ;;
esac
[ "$(id -u)" = 0 ]
host_ui_check
[ -x /usr/bin/xrefresh ]
! container_process
for lock in framework.lock display.lock app.lock; do [ ! -d "$RUN/$lock" ]; done
mkdir -p "$RUN"
mkdir "$RUN/home-ui.lock"
SESSION=$(mktemp -d /var/local/android-home-ui.XXXXXX)
chmod 0700 "$SESSION"
echo "$SESSION" >"$RUN/home-ui.lock/session"
trap '"$SCRIPT_DIR/android-home-ui-recover.sh" "$A" "$SESSION"' EXIT
trap 'exit 1' HUP INT TERM
setsid sh -c 'echo armed >"$3/watchdog.armed"; sleep 20; exec "$1/android-home-ui-recover.sh" "$2" "$3"' \
    sh "$SCRIPT_DIR" "$A" "$SESSION" >"$SESSION/watchdog.log" 2>&1 </dev/null &
ui_watchdog=$!
ui_wait=0
while [ ! -s "$SESSION/watchdog.armed" ] && [ "$ui_wait" -lt 3 ]; do
    sleep 1
    ui_wait=$((ui_wait+1))
done
[ -s "$SESSION/watchdog.armed" ] && kill -0 "$ui_watchdog"
lipc-get-prop com.lab126.powerd preventScreenSaver >"$SESSION/power.original"
lipc-set-prop com.lab126.powerd preventScreenSaver 1
host_ui_prepare "$SESSION"
host_ui_pause "$SESSION"
echo "HOST_UI_PAUSED session=$SESSION"
sleep 2
