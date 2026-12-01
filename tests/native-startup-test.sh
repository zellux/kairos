#!/bin/sh
# Linux, unprivileged: native caller identity and redraw/foreground handoff.
set -eu
S=$(CDPATH= cd "$(dirname "$0")/../host/kindle" && pwd)
T=$(mktemp -d)
sleep 120 & launcher=$!
sleep 120 & child=$!
trap 'kill "$launcher" "$child" 2>/dev/null || true; rm -rf "$T"' EXIT
. "$S/android-common.sh"
. "$S/android-reader-common.sh"
. "$S/android-native-startup-common.sh"
native_launcher_pid() { [ "$1" = "$launcher" ]; }
KAIROS_NATIVE_PID=$launcher
KAIROS_NATIVE_START=$(process_start_time "$launcher")
KAIROS_NATIVE_SHELL=$child
KAIROS_NATIVE_SHELL_START=$(process_start_time "$child")
native_context_valid "$child"
if native_context_valid "$launcher"; then echo 'FAIL: unrelated caller'; exit 1; fi
saved=$KAIROS_NATIVE_START
KAIROS_NATIVE_START=1
if native_context_valid "$child"; then echo 'FAIL: stale caller accepted'; exit 1; fi
KAIROS_NATIVE_START=$saved
native_register "$T"
native_launcher_alive "$T"
if native_handoff_ready "$T"; then echo 'FAIL: missing release accepted'; exit 1; fi
touch "$T/native.handoff"
if native_handoff_ready "$T"; then echo 'FAIL: native redraw can still run'; exit 1; fi
kill "$launcher"
wait "$launcher" 2>/dev/null || true
if native_handoff_ready "$T"; then echo 'FAIL: live Scriptlet still accepted'; exit 1; fi
kill "$child"
wait "$child" 2>/dev/null || true
native_handoff_ready "$T"
printf 'bad identity\n' >"$T/native.shell"
if native_handoff_ready "$T"; then echo 'FAIL: malformed identity accepted'; exit 1; fi
rm "$T/native.launcher"
if native_handoff_ready "$T"; then echo 'FAIL: partial journal accepted'; exit 1; fi
rm "$T/native.shell" "$T/native.handoff"
native_handoff_ready "$T"
echo NATIVE_STARTUP_IDENTITY_AND_HANDOFF_PASS
