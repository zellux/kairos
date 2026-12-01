#!/bin/sh
# Linux, unprivileged: real signals affect only two temporary sleep binaries.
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
. "$SCRIPTS/android-common.sh"
. "$SCRIPTS/android-host-ui-common.sh"
# Discovery and executable paths are the only adapters. /proc identity and
# kernel process states/signals remain real throughout these tests.
host_ui_executable() {
    case "$1" in server) echo "$T/Xorg" ;; wm) echo "$T/awesome" ;; *) return 1 ;; esac
}
reader_active=0
pidof() {
    case "$1" in
        reader.lua) [ "$reader_active" = 1 ] && echo 999999 ;;
        Xorg) echo "$server_pid" ;;
        awesome) echo "$wm_pid" ;;
        *) return 1 ;;
    esac
}
session_number=0
new_session() {
    session_number=$((session_number+1))
    S=$T/session-$session_number
    mkdir "$S"
}
assert_running() {
    case "$(host_ui_state "$1")" in R|S) ;; *) echo 'FAIL: process not running' >&2; exit 1 ;; esac
}

new_session
host_ui_prepare "$S"
host_ui_pause "$S"
[ "$(host_ui_state "$server_pid")" = T ]
[ "$(host_ui_state "$wm_pid")" = T ]
host_ui_resume "$S"
assert_running "$server_pid"
assert_running "$wm_pid"
host_ui_resume "$S"
[ -e "$S/host-ui/restored" ]
echo 'PASS: native UI pause, ordered resume and idempotent recovery'
host_ui_repause "$S"
[ "$(host_ui_state "$server_pid")" = T ]
[ "$(host_ui_state "$wm_pid")" = T ]
[ ! -e "$S/host-ui/restored" ] && [ ! -e "$S/host-ui/server.released" ]
host_ui_resume "$S"
assert_running "$server_pid"
assert_running "$wm_pid"
echo 'PASS: sleep/wake reuses verified identities and rearms recovery markers'

new_session
host_ui_prepare "$S"
touch "$S/host-ui/wm.pause-intent"
kill -STOP "$wm_pid"
host_ui_resume "$S"
assert_running "$wm_pid"
echo 'PASS: recovery covers death between STOP and acknowledgement'

new_session
host_ui_prepare "$S"
host_ui_pause "$S"
fail_once=1
host_ui_signal() {
    if [ "$1" = -CONT ] && [ "$2" = "$server_pid" ] && [ "$fail_once" = 1 ]; then
        fail_once=0
        return 1
    fi
    kill "$1" "$2"
}
if host_ui_resume "$S"; then echo 'FAIL: suppressed resume failure' >&2; exit 1; fi
[ ! -e "$S/host-ui/restored" ]
assert_running "$wm_pid"
[ "$(host_ui_state "$server_pid")" = T ]
host_ui_resume "$S"
assert_running "$server_pid"
echo 'PASS: failed server resume still restores WM and remains retryable'

new_session
host_ui_prepare "$S"
host_ui_pause "$S"
cp "$S/host-ui/server.identity" "$T/saved.identity"
printf '%s 0\n' "$server_pid" >"$S/host-ui/server.identity"
if host_ui_resume "$S"; then echo 'FAIL: stale identity accepted' >&2; exit 1; fi
[ "$(host_ui_state "$server_pid")" = T ]
assert_running "$wm_pid"
cp "$T/saved.identity" "$S/host-ui/server.identity"
host_ui_resume "$S"
echo 'PASS: stale PID identity never receives CONT'

new_session
host_ui_prepare "$S"
printf '%s %s\n' "$wm_pid" "$(process_start_time "$wm_pid")" >"$S/host-ui/server.identity"
if host_ui_pause "$S"; then echo 'FAIL: wrong executable accepted' >&2; exit 1; fi
assert_running "$server_pid"
host_ui_resume "$S"
assert_running "$wm_pid"
echo 'PASS: wrong executable cannot be used as the display server'

new_session
reader_active=1
if host_ui_prepare "$S"; then echo 'FAIL: accepted KOReader foreground' >&2; exit 1; fi
[ ! -d "$S/host-ui" ]
reader_active=0
kill -STOP "$wm_pid"
# Wait for the kernel to report the external stop before checking preflight.
while [ "$(host_ui_state "$wm_pid")" != T ]; do sleep 1; done
if host_ui_prepare "$S"; then echo 'FAIL: accepted already stopped WM' >&2; exit 1; fi
host_ui_resume "$S"
[ "$(host_ui_state "$wm_pid")" = T ]
kill -CONT "$wm_pid"
echo 'PASS: KOReader and pre-existing stopped UI are rejected without takeover'
