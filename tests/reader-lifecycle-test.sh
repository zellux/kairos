#!/bin/sh
# Linux, unprivileged: leases, stale ownership and layered/retryable recovery.
set -eu
SCRIPT_DIR=$(CDPATH= cd "$(dirname "$0")/../host/kindle" && pwd)
T=$(mktemp -d)
sleep 120 & victim=$!
trap 'kill "$victim" 2>/dev/null || true; rm -rf "$T"' EXIT
export A=$T/android READER_STATE_ROOT=$T/state
mkdir -p "$A/run" "$READER_STATE_ROOT"
. "$SCRIPT_DIR/android-common.sh"
. "$SCRIPT_DIR/android-reader-common.sh"
reader_flock() { flock "$@"; }
READER=$(mktemp -d "$READER_STATE_ROOT/wereader-session.XXXXXX")
mkdir "$RUN/reader.lock"
cat /proc/sys/kernel/random/boot_id >"$READER/boot.id"
echo "$READER" >"$RUN/reader.lock/session"
printf '%s %s\n' "$victim" "$(process_start_time "$victim")" >"$READER/owner"
reader_lease_alive "$READER"
# A namespace may expose host procfs while signal lookup uses guest PIDs.
# Reading the exact host process identity must not require signal visibility.
( kill() { return 1; }; reader_lease_alive "$READER" )
touch "$READER/exit"
if reader_lease_alive "$READER"; then echo 'FAIL: cancelled lease accepted'; exit 1; fi
rm "$READER/exit"
cp "$READER/owner" "$READER/owner.saved"
echo "$victim 0" >"$READER/owner"
if reader_lease_alive "$READER"; then echo 'FAIL: stale owner accepted'; exit 1; fi
mv "$READER/owner.saved" "$READER/owner"
reader_lease_alive "$READER"
if reader_valid_session "$READER/../$(basename "$READER")"; then exit 1; fi
echo '/var/local/android-foreground.ABC123' >"$READER/foreground.session"
echo '/var/local/android-framework.DEF456' >"$READER/framework.session"
echo 0 >"$READER/power.original"
reader_stop_worker() { echo worker >>"$T/actions"; }
reader_start_busy() { return 1; }
layer_ready=1
reader_layer_done() { [ "$layer_ready" = 1 ]; }
fail_fg=1
reader_recover_foreground() {
    echo foreground >>"$T/actions"
    [ "$fail_fg" = 0 ]
}
reader_recover_framework() { echo framework >>"$T/actions"; }
reader_restore_power() { echo power >>"$T/actions"; }
reader_return_home() { echo home >>"$T/actions"; }
if reader_recover; then echo 'FAIL: incomplete foreground accepted'; exit 1; fi
[ ! -e "$READER/done" ] && [ -d "$RUN/reader.lock" ]
! grep -q framework "$T/actions"
if reader_lease_alive "$READER"; then echo 'FAIL: recovering lease accepted'; exit 1; fi
fail_fg=0
layer_ready=0
if reader_recover; then echo 'FAIL: layer without done marker accepted'; exit 1; fi
[ ! -e "$READER/done" ] && [ -d "$RUN/reader.lock" ]
layer_ready=1
: >"$T/actions"
reader_recover
[ "$(tr '\n' ' ' <"$T/actions")" = 'worker worker foreground framework power home ' ]
[ -e "$READER/done" ] && [ ! -d "$RUN/reader.lock" ]
reader_recover
kill -0 "$victim"
# A stale session cannot release a replacement lock or signal its owner.
rm "$READER/done"
mkdir "$RUN/reader.lock"
echo replacement >"$RUN/reader.lock/session"
if reader_recover; then echo 'FAIL: stale recovery accepted'; exit 1; fi
kill -0 "$victim"
# The old boot must not signal a live process with a coincidentally matching PID.
echo "$READER" >"$RUN/reader.lock/session"
echo previous-boot >"$READER/boot.id"
: >"$T/actions"
reader_recover
[ ! -s "$T/actions" ] && [ -f "$READER/recovered_after_reboot" ]
kill -0 "$victim"
echo 'PASS: reader leases, cancellation, stale ownership, reboot identity and ordered retry recovery'
