#!/bin/sh
# Public standalone entry; a second tap cancels startup or returns to Kindle.
set -eu
SCRIPT_DIR=$(CDPATH= cd "$(dirname "$0")" && pwd)
. "$SCRIPT_DIR/android-common.sh"
. "$SCRIPT_DIR/android-reader-common.sh"
. "$SCRIPT_DIR/android-native-startup-common.sh"
export A
ACTION=${1:-toggle}
PROFILE=${2:-weread}
case "$ACTION" in start|toggle|stop|status|recover) ;; *) exit 1 ;; esac
case "$PROFILE" in weread|kairos) ;; *) echo 'Unknown application profile' >&2; exit 1 ;; esac
[ "$#" -le 2 ] || exit 1
[ "$(id -u)" = 0 ]
if [ -n "${KAIROS_NATIVE_PID:-}" ]; then
    [ "$ACTION" = start ] && [ "$PROFILE" = kairos ] &&
        [ "${ANDROID_READER_HEADLESS:-0}" = 0 ] && native_context_valid "$PPID" || exit 1
fi
mkdir -p "$RUN"
exec 8>"$RUN/reader.request.lock"
busybox flock -n 8 || { echo 'Another reader request is in progress'; exit 1; }
# No manager can have started before its pointer is written. This recovers
# an empty request directory left by a launcher dying at that point.
if [ -d "$RUN/reader.lock" ] && [ ! -e "$RUN/reader.lock/session" ]; then
    rmdir "$RUN/reader.lock"
fi
if [ -f "$RUN/reader.lock/session" ]; then
    READER=$(cat "$RUN/reader.lock/session")
    reader_owns_lock "$READER"
    if [ "$ACTION" != status ]; then android_phase "$READER" "request.$ACTION"; fi
    if [ "$ACTION" = status ]; then
        if reader_lease_alive "$READER"; then cat "$READER/state"; else echo recovery-needed; fi
        exit 0
    fi
    if [ "$ACTION" = recover ]; then
        touch "$READER/exit"
        "$SCRIPT_DIR/android-reader-recover.sh" "$A" "$READER"
        exit 0
    fi
    if { [ "$ACTION" = stop ] || [ "$ACTION" = toggle ]; } &&
            reader_same_boot "$READER" && reader_process_matches "$READER/owner"; then
        touch "$READER/exit"
        echo 'Returning to Kindle'
        exit 0
    fi
    if reader_lease_alive "$READER"; then echo 'Android is already starting or running'; exit 0; fi
    "$SCRIPT_DIR/android-reader-recover.sh" "$A" "$READER"
fi
case "$ACTION" in status) echo stopped; exit 0 ;; stop|recover) exit 0 ;; esac
mkdir "$RUN/reader.lock" 2>/dev/null || { echo 'Another reader request is in progress'; exit 1; }
READER=$(mktemp -d "$READER_STATE_ROOT/wereader-session.XXXXXX") || { rmdir "$RUN/reader.lock"; exit 1; }
chmod 0700 "$READER"
cat /proc/sys/kernel/random/boot_id >"$READER/boot.id"
printf '%s\n' "$PROFILE" >"$READER/profile"
echo "$READER" >"$RUN/reader.lock/session"
printf '%s %s\n' "$$" "$(process_start_time "$$")" >"$READER/owner"
reader_state "$READER" requested
if [ -n "${KAIROS_NATIVE_PID:-}" ]; then native_register "$READER"; fi
unset KAIROS_NATIVE_PID KAIROS_NATIVE_START KAIROS_NATIVE_SHELL KAIROS_NATIVE_SHELL_START
setsid "$SCRIPT_DIR/android-reader-session.sh" "$READER" 8>&- >"$READER/session.log" 2>&1 </dev/null &
# Stopping the native UI before admission can take tens of seconds.
for n in $(seq 1 90); do
    if [ -e "$READER/manager.ready" ]; then echo "Starting $PROFILE"; exit 0; fi
    if [ -e "$READER/done" ]; then
        if [ -s "$READER/startup.error" ]; then cat "$READER/startup.error";
        else echo 'Android could not start'; fi
        exit 1
    fi
    sleep 1
done
touch "$READER/exit"
"$SCRIPT_DIR/android-reader-recover.sh" "$A" "$READER"
exit 1
