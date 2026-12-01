#!/bin/sh
# Linux, unprivileged. Real STOP/CONT and /proc identities on two temporary
# sleep binaries standing in for Xorg/awesome; Android, panel and power are
# replaced by adapters that record what recovery asked them to do.
set -eu
SCRIPTS=$(CDPATH= cd "$(dirname "$0")/../host/kindle" && pwd)
T=$(mktemp -d)
server_pid=
wm_pid=
cleanup() {
    for test_pid in "$server_pid" "$wm_pid"; do
        [ -n "$test_pid" ] || continue
        kill -CONT "$test_pid" 2>/dev/null || true
        kill -TERM "$test_pid" 2>/dev/null || true
        wait "$test_pid" 2>/dev/null || true
    done
    rm -rf "$T"
}
trap cleanup EXIT
cp "$(command -v sleep)" "$T/Xorg"
cp "$(command -v sleep)" "$T/awesome"
"$T/Xorg" 300 & server_pid=$!
"$T/awesome" 300 & wm_pid=$!
export A=$T/android
SCRIPT_DIR=$SCRIPTS
. "$SCRIPTS/android-common.sh"
. "$SCRIPTS/android-host-ui-common.sh"
. "$SCRIPTS/android-foreground-common.sh"
mkdir -p "$RUN"

host_ui_executable() {
    case "$1" in server) echo "$T/Xorg" ;; wm) echo "$T/awesome" ;; *) return 1 ;; esac
}
pidof() {
    case "$1" in
        reader.lua) return 1 ;;
        Xorg) echo "$server_pid" ;;
        awesome) echo "$wm_pid" ;;
        *) return 1 ;;
    esac
}
# A fake container: alive while $T/container.alive exists.
container_process() {
    [ -e "$T/container.alive" ] || return 1
    pid=4242
}
stop_fail=0
fg_stop_android() {
    if [ "$stop_fail" = 1 ]; then stop_fail=0; return 1; fi
    rm -f "$T/container.alive"
}
pixel_fail=0
fg_restore_pixels() {
    if [ "$pixel_fail" = 1 ]; then pixel_fail=0; return 1; fi
    echo pixels >>"$T/actions"
}
fg_android() { echo "android $*" >>"$T/actions"; }
fg_capture_diagnostics() { echo diagnostics >>"$T/actions"; }
fg_power_restore() { echo "power $(cat "$SESSION/power.original")" >>"$T/actions"; }
host_ui_refresh() { [ -e "$1/host-ui/restored" ] && echo xrefresh >>"$T/actions"; }

journal() { tr '\n' ' ' <"$SESSION/journal" 2>/dev/null | sed 's/ $//'; }
expect_journal() {
    [ "$(journal)" = "$1" ] || { echo "FAIL: journal '$(journal)' != '$1'" >&2; exit 1; }
}
state() { host_ui_state "$1"; }
expect_running() {
    for p in "$server_pid" "$wm_pid"; do
        case "$(state "$p")" in R|S) ;; *) echo 'FAIL: native UI left stopped' >&2; exit 1 ;; esac
    done
}
expect_paused() {
    [ "$(state "$server_pid")" = T ] && [ "$(state "$wm_pid")" = T ] ||
        { echo 'FAIL: native UI resumed too early' >&2; exit 1; }
}

n=0
# Set up a session that completed the given entry steps.
enter() {
    n=$((n + 1))
    SESSION=$T/session-$n
    FW=$T/framework-$n
    mkdir -p "$SESSION" "$FW" "$RUN/foreground.lock" "$RUN/framework.lock"
    : >"$T/actions"
    echo "$SESSION" >"$RUN/foreground.lock/session"
    echo "$FW" >"$RUN/framework.lock/session"
    echo "$FW" >"$SESSION/framework.session"
    echo '4242 77' >"$RUN/init.identity"
    cp "$RUN/init.identity" "$SESSION/init.identity"
    echo 0 >"$SESSION/power.original"
    touch "$T/container.alive"
    host_ui_prepare "$SESSION"
    case "$1" in
        full)
            host_ui_pause "$SESSION"
            echo pixels >"$SESSION/original.bgra"
            touch "$SESSION/display.enabled"
            ;;
        prepared) ;;
    esac
}

enter full
foreground_recover
expect_journal 'display-off android-stopped pixels-restored ui-resumed ui-refreshed power-restored framework-released'
expect_running
[ -e "$SESSION/done" ] && [ -e "$FW/release" ] && [ ! -d "$RUN/foreground.lock" ] && [ ! -e "$SESSION/original.bgra" ]
grep -qx 'android /system/bin/setprop sys.kindle.display 0' "$T/actions"
[ "$(head -1 "$T/actions")" = diagnostics ]
: >"$T/actions"
foreground_recover
expect_journal 'display-off android-stopped pixels-restored ui-resumed ui-refreshed power-restored framework-released'
[ ! -s "$T/actions" ]
echo 'PASS: full recovery order, framework release and idempotent rerun'

enter full
echo /var/local/wereader-session.ABC123 >"$SESSION/reader.session"
host_ui_resume "$SESSION"
foreground_recover
expect_running
expect_journal 'display-off android-stopped pixels-native-owned ui-resumed ui-refreshed power-restored framework-released'
! grep -qx pixels "$T/actions"
[ ! -e "$SESSION/original.bgra" ]
echo 'PASS: managed sleep exit never writes the old snapshot over native output'

enter full
stop_fail=1
if foreground_recover; then echo 'FAIL: recovery ignored a running Android' >&2; exit 1; fi
expect_journal 'display-off'
expect_paused
[ -e "$SESSION/original.bgra" ] && [ -d "$RUN/foreground.lock" ] && [ ! -e "$FW/release" ]
! grep -q '^pixels\|^power\|^xrefresh' "$T/actions"
foreground_recover
expect_running
[ -e "$SESSION/done" ] && [ -e "$FW/release" ]
echo 'PASS: Android stop failure leaves panel and native UI untouched until retry'

enter full
pixel_fail=1
if foreground_recover; then echo 'FAIL: pixel failure reported success' >&2; exit 1; fi
expect_running
expect_journal 'display-off android-stopped ui-resumed ui-refreshed power-restored'
[ -e "$SESSION/original.bgra" ] && [ ! -e "$SESSION/done" ] && [ -d "$RUN/foreground.lock" ] && [ ! -e "$FW/release" ]
foreground_recover
[ -e "$SESSION/done" ] && [ -e "$FW/release" ] && [ ! -e "$SESSION/original.bgra" ]
grep -q 'pixels-restored' "$SESSION/journal"
echo 'PASS: pixel failure still returns the native UI and stays retryable'

enter prepared
foreground_recover
expect_journal 'android-stopped power-restored framework-released'
expect_running
! grep -q '^pixels\|^xrefresh\|setprop sys.kindle.display' "$T/actions"
echo 'PASS: partial entry undoes only journaled steps'

enter full
echo "$T/other-session" >"$RUN/foreground.lock/session"
if foreground_recover; then echo 'FAIL: stale session recovered' >&2; exit 1; fi
[ ! -e "$SESSION/journal" ]
expect_paused
[ -e "$T/container.alive" ]
echo "$SESSION" >"$RUN/foreground.lock/session"
echo '4242 99' >"$RUN/init.identity"
if foreground_recover; then echo 'FAIL: replaced container was stopped' >&2; exit 1; fi
[ ! -e "$SESSION/journal" ] && [ -e "$T/container.alive" ]
expect_paused
cp "$SESSION/init.identity" "$RUN/init.identity"
foreground_recover
expect_running
echo 'PASS: changed lock owner or container identity is refused without signals'
