#!/bin/sh
# Bounded startup View previews and Cancel, without physical panel/input ownership.
set -eu
[ "${1:-}" = --headless ] && [ "$#" = 1 ] || { echo "usage: android-startup-ui-test.sh --headless" >&2; exit 1; }
tag=startup
SCRIPT_DIR=$(CDPATH= cd "$(dirname "$0")" && pwd)
. "$SCRIPT_DIR/android-common.sh"
. "$SCRIPT_DIR/android-reader-common.sh"
cd "$A"
[ "$(./android-reader.sh status)" = stopped ]
OUT=$(mktemp -d "$A/startup-ui-test.XXXXXX")
chmod 0700 "$OUT"
printf '%s %s\n' "$$" "$(process_start_time "$$")" >"$OUT/driver.owner"
printf '%s\n' "$OUT" >"$A/startup-ui-test.latest"
READER_STATE_ROOT=$OUT/state
export READER_STATE_ROOT
mkdir -p "$READER_STATE_ROOT"
READER=
cleanup() {
    rc=$?
    trap - EXIT
    if [ -n "$READER" ] && reader_lease_alive "$READER"; then
        ./android-reader.sh stop || true
        n=0
        while [ ! -e "$READER/done" ] && [ "$n" -lt 60 ]; do n=$((n+1)); sleep 1; done
    fi
    printf '%s\n' "$rc" >"$OUT/result"
    echo "STARTUP_UI_TEST_ENDED rc=$rc out=$OUT"
    exit "$rc"
}
trap cleanup EXIT
trap 'exit 1' HUP INT TERM
ANDROID_READER_HEADLESS=1 ANDROID_READER_MEMORY_MB=384 ANDROID_READER_TEST_SECONDS=180 ./android-reader.sh start kairos
READER=$(cat "$RUN/reader.lock/session")
printf '%s\n' "$READER" >"$OUT/reader.session"
for n in $(seq 1 180); do
    [ ! -e "$READER/done" ]
    [ ! -e "$READER/reading" ] || break
    sleep 1
done
[ -e "$READER/reading" ]
FRAMEWORK=$(cat "$READER/framework.session")
CG=$(cat "$FRAMEWORK/cgroup")
cp "$RUN/init.identity" "$OUT/init.identity"
cp "$READER/memory-budget.txt" "$OUT/memory-budget.txt"
# The reader captured the original power setting before this bounded hold.
# Its independent expiry/recovery therefore restores power even if we die.
lipc-set-prop com.lab126.powerd preventScreenSaver 1
budget() {
    reader_lease_alive "$READER"
    cmp -s "$RUN/init.identity" "$OUT/init.identity"
    busybox timeout 25 sh -c 'echo $$ >"$1/tasks"; shift; exec "$@"' sh "$CG" "$@"
}
android() { budget "$A/android-shell.sh" "$@"; }
virtual_only() {
    android /system/bin/sh -c 'test "$(getprop sys.kindle.headless)" = 1; test "$(getprop sys.kindle.frames)" = 0; test "$(getprop sys.kindle.display)" != 1; test ! -e /dev/input/event1'
}
wait_prop() {
    for n in $(seq 1 30); do
        value=$(android /system/bin/getprop "$1")
        [ "$value" != "$2" ] || return 0
        sleep 1
    done
    return 1
}
restart_controls() {
    virtual_only
    android /system/bin/setprop ctl.stop reader-controls
    wait_prop init.svc.reader-controls stopped
    android /system/bin/setprop sys.kindle.controls pending
    android /system/bin/setprop sys.kindle.reader_state preparing
    android /system/bin/setprop sys.kindle.reader_stage 'Starting Android'
    android /system/bin/setprop ctl.start reader-controls
    wait_prop sys.kindle.controls ready
}
capture() {
    virtual_only
    sleep 1
    budget "$A/android-headless-capture.sh" "$OUT/$1.ppm"
    android /system/bin/getprop sys.kindle.reader_stage >"$OUT/$1.stage.txt"
    android /system/bin/getprop sys.kindle.profile >"$OUT/$1.profile.txt"
}
virtual_only
# Natural boot above is complete. The following are explicit diagnostic stage
# previews on fresh controls instances, not samples of startup stage duration.
for n in $(seq 1 10); do [ ! -e "$READER/boot.done" ] || break; sleep 1; done
[ "$(cat "$READER/boot.done")" = 0 ]
restart_controls
capture starting
android /system/bin/setprop sys.kindle.reader_stage 'Preparing applications'
capture preparing
android /system/bin/setprop sys.kindle.reader_stage 'Opening applications'
capture opening
android /system/bin/setprop sys.kindle.reader_state reading
capture home
android /system/bin/setprop sys.kindle.reader_menu 1
capture menu
android /system/bin/kindle_tap_test --headless-tap 640 1020 >"$OUT/continue.txt"
wait_prop sys.kindle.reader_menu 0
capture continued
# Render the preserved legacy profile on the same isolated virtual framework;
# this is a controls-view regression, not a second WeRead app boot benchmark.
android /system/bin/setprop sys.kindle.profile weread
restart_controls
capture legacy
android /system/bin/setprop sys.kindle.profile kairos
restart_controls
capture cancel
android /system/bin/kindle_tap_test --headless-tap 640 1174 >"$OUT/cancel.txt"
for n in $(seq 1 60); do [ ! -e "$READER/done" ] || break; sleep 1; done
[ -e "$READER/done" ]
[ "$(cat "$READER/exit.reason")" = user-request ]
cp "$READER/startup-phases.tsv" "$OUT/phases.tsv"
cp "$FRAMEWORK/memory.peak" "$FRAMEWORK/memory.failcnt" "$FRAMEWORK/memory.oom_control" "$OUT/"
grep -q '^oom_kill 0$' "$OUT/memory.oom_control"
for lock in reader framework foreground; do [ ! -d "$RUN/$lock.lock" ]; done
! container_process
[ "$(lipc-get-prop com.lab126.powerd preventScreenSaver)" = "$(cat "$READER/power.original")" ]
echo "STARTUP_VIEW_PREVIEWS_AND_CANCEL_PASS out=$OUT"
