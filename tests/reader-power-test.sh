#!/bin/sh
# No device/power operations: check sleep/wake ordering and error propagation.
set -eu
SCRIPTS=$(CDPATH= cd "$(dirname "$0")/../host/kindle" && pwd)
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
READER=$T
. "$SCRIPTS/android-reader-power-common.sh"
reader_lease_alive() { return 0; }
reader_power_android() { echo "$*" >>"$T/actions"; }
wait_fail=0
wait_fail_key=
reader_power_wait() { echo "wait $*" >>"$T/actions"; [ "$wait_fail" = 0 ] && [ "$1" != "$wait_fail_key" ]; }
reader_native_activity() { echo activity >>"$T/actions"; }
reader_native_sleep() { echo native-resume >>"$T/actions"; }
reader_native_wake() { echo native-pause >>"$T/actions"; }
reader_power_sleep
[ -f "$T/exit" ] && [ "$(cat "$T/exit.reason")" = startup-sleep ]
[ ! -e "$T/asleep" ] && [ ! -e "$T/actions" ]
rm "$T/exit"
touch "$T/reading"
reader_power_sleep
[ -f "$T/asleep" ]
head -1 "$T/actions" | grep -q 'sys.kindle.display 0$'
tail -2 "$T/actions" | head -1 | grep -q 'sys.kindle.host_sleep 1$'
[ "$(tail -1 "$T/actions")" = native-resume ]
before_wake=$(wc -l <"$T/actions")
reader_power_wake
[ "$(sed -n "$((before_wake + 1))p" "$T/actions")" = native-pause ]
[ ! -e "$T/asleep" ]
[ "$(tail -1 "$T/actions")" = activity ]
grep -q 'sys.kindle.force_full 1$' "$T/actions"
before=$(wc -l <"$T/actions")
reader_power_wake
[ "$(wc -l <"$T/actions")" = "$before" ]
wait_fail=1
if reader_power_sleep; then echo 'FAIL: unacknowledged display drain accepted'; exit 1; fi
[ -e "$T/asleep" ]
echo 'PASS: startup sleep cancellation, display drain, virtual sleep, forced wake frame and idempotence'
wait_fail=0
KEEP_VIRTUAL_AWAKE=1
: >"$T/actions"
reader_power_sleep
head -1 "$T/actions" | grep -q 'sys.kindle.panel_sleep 1$'
! grep -q 'sys.kindle.host_sleep' "$T/actions"
before_wake=$(wc -l <"$T/actions")
reader_power_wake
[ "$(sed -n "$((before_wake + 1))p" "$T/actions")" = native-pause ]
! grep -q 'sys.kindle.host_sleep' "$T/actions"
frame_line=$(grep -n 'wait sys.kindle.force_full 0$' "$T/actions" | cut -d: -f1)
input_line=$(grep -n 'setprop sys.kindle.panel_sleep 0$' "$T/actions" | cut -d: -f1)
[ "$frame_line" -lt "$input_line" ] && [ ! -e "$T/asleep" ]
touch "$T/asleep"
: >"$T/actions"
wait_fail_key=sys.kindle.force_full
if reader_power_wake; then echo 'FAIL: failed forced frame enabled touch'; exit 1; fi
! grep -q 'setprop sys.kindle.panel_sleep 0$' "$T/actions"
[ -e "$T/asleep" ]
echo 'PASS: warm virtual display, physical touch gate, native pause first and failed-frame input protection'
