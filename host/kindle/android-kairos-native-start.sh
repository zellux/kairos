#!/bin/sh
# Keep the actual native Scriptlet visible during the pre-Android UI wait.
set -eu
SCRIPT_DIR=$(CDPATH= cd "$(dirname "$0")" && pwd)
. "$SCRIPT_DIR/android-common.sh"
. "$SCRIPT_DIR/android-reader-common.sh"
. "$SCRIPT_DIR/android-native-startup-common.sh"
# SSH/headless and old/nonstandard native integrations retain the existing path.
if [ "${ANDROID_READER_HEADLESS:-0}" != 0 ] || ! native_find_launcher ||
        [ ! -r "$A/kairos-startup.png" ]; then
    exec "$SCRIPT_DIR/android-reader.sh" start kairos
fi
export KAIROS_NATIVE_PID=$native_pid KAIROS_NATIVE_START=$native_stamp
export KAIROS_NATIVE_SHELL=$$ KAIROS_NATIVE_SHELL_START=$(process_start_time "$$")
"$SCRIPT_DIR/android-reader.sh" start kairos
[ -f "$RUN/reader.lock/session" ] || exit 1
READER=$(cat "$RUN/reader.lock/session")
reader_lease_alive "$READER"
# A duplicate native delivery may join the same startup, but must not overwrite
# its registration or draw on top of a pre-existing Android reading session.
[ -f "$READER/native.launcher" ] || exit 0
[ "$(cat "$READER/native.launcher")" = "$KAIROS_NATIVE_PID $KAIROS_NATIVE_START" ] || exit 0
cleanup() {
    result=$?
    trap - EXIT
    if [ ! -e "$READER/native.handoff" ] && reader_lease_alive "$READER"; then
        touch "$READER/exit"
    fi
    exit "$result"
}
trap cleanup EXIT
trap 'exit 1' HUP INT TERM
native_primary=0
if [ "$(cat "$READER/native.shell")" = "$KAIROS_NATIVE_SHELL $KAIROS_NATIVE_SHELL_START" ]; then
    native_primary=1
    native_launcher_alive "$READER"
    [ ! -d "$RUN/foreground.lock" ] && [ ! -e "$READER/native.handoff" ]
    [ "$(lipc-get-prop com.lab126.powerd state)" = active ]
    native_draw_waiting "$READER"
    native_shown_step=0
    android_phase "$READER" native.startup.visible
fi
for native_wait in $(seq 1 300); do
    reader_lease_alive "$READER"
    native_launcher_alive "$READER"
    if [ "$native_primary" = 1 ]; then native_update_waiting "$READER"; fi
    if [ -e "$READER/controls.ready" ] && [ -e "$READER/native.foreground.ready" ]; then
        if [ "$native_primary" = 0 ]; then
            [ ! -e "$READER/native.handoff" ] || exit 0
            sleep 1
            continue
        fi
        touch "$READER/native.retained"
        touch "$READER/native.handoff"
        android_phase "$READER" native.startup.retained
        native_wait_for_restore "$READER"
        exit 0
    fi
    sleep 1
done
exit 1
