#!/bin/sh
# Device acceptance of startup/cancellation/watchdog, without physical display or input.
set -eu
SCRIPT_DIR=$(CDPATH= cd "$(dirname "$0")" && pwd)
cd "$SCRIPT_DIR"
. ./android-common.sh
. ./android-reader-common.sh
[ "${1:-}" = --headless ] || { echo "usage: android-reader-smoke-test.sh --headless [boot|cancel|owner-death] [weread|kairos]" >&2; exit 1; }
kind=${2:-boot}
profile=${3:-weread}
case "$kind" in boot|cancel|owner-death) ;; *) exit 1 ;; esac
case "$profile" in weread|kairos) ;; *) exit 1 ;; esac
! container_process
[ ! -d "$RUN/reader.lock" ]
original_power=$(lipc-get-prop com.lab126.powerd preventScreenSaver)
ANDROID_READER_HEADLESS=1 ANDROID_READER_TEST_SECONDS=20 ./android-reader.sh start "$profile"
READER=$(cat "$RUN/reader.lock/session")
reader_valid_session "$READER"
echo "MANAGED_SMOKE_BEGIN case=$kind profile=$profile session=$READER"
cleanup() {
    if [ ! -e "$READER/done" ] && reader_owns_lock "$READER"; then
        ./android-reader.sh stop || true
        ./android-reader.sh recover || true
    fi
}
trap cleanup EXIT
trap 'exit 1' HUP INT TERM
./android-reader.sh start "$profile"
[ "$(cat "$RUN/reader.lock/session")" = "$READER" ]
if [ "$kind" = cancel ]; then
    ./android-reader.sh stop
else
    for n in $(seq 1 180); do
        [ ! -e "$READER/done" ] || { cat "$READER/boot.log"; exit 1; }
        [ ! -e "$READER/boot.done" ] || [ "$(cat "$READER/boot.done")" = 0 ]
        [ ! -e "$READER/reading" ] || break
        sleep 1
    done
    [ -e "$READER/reading" ]
    ./android-shell.sh /system/bin/sh -c 'test "$(getprop sys.kindle.frames)" = 0; test ! -e /dev/input/event1; test "$(getprop sys.kindle.controls)" = ready'
    [ "$(./android-shell.sh /system/bin/getprop sys.kindle.profile)" = "$profile" ]
    if [ "$kind" = owner-death ]; then
        reader_process_matches "$READER/owner"
        kill -KILL "$reader_pid"
    fi
fi
for n in $(seq 1 90); do
    [ ! -e "$READER/done" ] || break
    sleep 1
done
[ -e "$READER/done" ]
[ ! -d "$RUN/reader.lock" ]
[ ! -d "$RUN/framework.lock" ]
[ ! -d "$RUN/foreground.lock" ]
! container_process
[ "$(lipc-get-prop com.lab126.powerd preventScreenSaver)" = "$original_power" ]
if [ "$kind" = cancel ]; then
    sleep 5
    ! container_process
else
    fw=$(cat "$READER/framework.session")
    grep -q '^oom_kill 0$' "$fw/memory.oom_control"
fi
cat "$READER/startup-phases.tsv"
echo "MANAGED_SMOKE_PASS case=$kind profile=$profile session=$READER"
