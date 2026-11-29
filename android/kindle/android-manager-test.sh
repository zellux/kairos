#!/bin/sh
# Disposable app-manager integration on the virtual display only.
set -eu
[ "${1:-}" = --headless ] && { [ "$#" = 2 ] || [ "$#" = 3 ]; } || { echo 'usage: android-manager-test.sh --headless FIXTURE_KIT [--preview|--history|--alarms]' >&2; exit 1; }
MODE=full
case "${3:-}" in '') ;; --preview) MODE=preview ;; --history) MODE=history ;; --alarms) MODE=alarms ;; *) exit 1 ;; esac
SCRIPT_DIR=$(CDPATH= cd "$(dirname "$0")" && pwd)
. "$SCRIPT_DIR/android-common.sh"
. "$SCRIPT_DIR/android-reader-common.sh"
cd "$A"
[ "$(./android-reader.sh status)" = stopped ]
KIT=$2
case "$KIT" in "$A"/*) ;; *) exit 1 ;; esac
[ "$(CDPATH= cd "$KIT" && pwd -P)" = "$KIT" ]
(cd "$KIT"; busybox sha256sum -c MANAGER_SHA256SUMS)
OUT=$(mktemp -d "$A/manager-test.XXXXXX")
chmod 0700 "$OUT"
printf '%s\n' "$OUT" >"$A/manager-test.latest"
printf '%s %s\n' "$$" "$(process_start_time "$$")" >"$OUT/driver.owner"
READER_STATE_ROOT=$OUT/state
export READER_STATE_ROOT
mkdir "$READER_STATE_ROOT"
READER=
SETTINGS_SAVED=0
TEST_OWNED=0
INBOX_OWNED=0
INBOX=/mnt/base-us/kairos/apks
budget() {
    reader_lease_alive "$READER"
    cmp -s "$RUN/init.identity" "$OUT/init.identity"
    busybox timeout 30 sh -c 'echo $$ >"$1/tasks"; shift; exec "$@"' sh "$CG" "$@"
}
android() { budget "$A/android-shell.sh" "$@"; }
virtual_only() {
    android /system/bin/sh -c 'test "$(getprop sys.kindle.headless)" = 1; test "$(getprop sys.kindle.frames)" = 0; test "$(getprop sys.kindle.display)" != 1; test ! -e /dev/input/event1'
}
restore_settings() {
    [ "$SETTINGS_SAVED" = 1 ] || return 0
    if [ "$OLD_SOURCES" = null ]; then android /system/bin/settings delete secure install_non_market_apps >"$OUT/restore-setting.txt" || return 1
    else android /system/bin/settings put secure install_non_market_apps "$OLD_SOURCES" || return 1; fi
    SETTINGS_SAVED=0
}
remove_tests() {
    [ "$TEST_OWNED" = 1 ] || return 0
    # The runner verifies its private ownership metadata before permitting
    # cleanup of a fixture left by a failed UI step.
    android /system/bin/am instrument -w -e mode cleanup org.kairos.managertest/.ManagerTest >"$OUT/cleanup.private.txt" || return 1
    if grep -q 'fixture_owned=yes' "$OUT/cleanup.private.txt"; then
        android /system/bin/pm uninstall org.kairos.managerfixture >"$OUT/cleanup-fixture.txt" || return 1
        grep -q '^Success' "$OUT/cleanup-fixture.txt" || return 1
    fi
    android /system/bin/pm list packages org.kairos.managerfixture >"$OUT/fixture-after.txt" || return 1
    [ ! -s "$OUT/fixture-after.txt" ] || return 1
    android /system/bin/pm uninstall org.kairos.managertest >"$OUT/cleanup-runner.txt" || return 1
    grep -q '^Success' "$OUT/cleanup-runner.txt" || return 1
    TEST_OWNED=0
}
cleanup() {
    rc=$?
    trap - EXIT
    if [ -n "$READER" ] && reader_lease_alive "$READER"; then
        remove_tests || rc=1
        restore_settings || rc=1
        ./android-reader.sh stop || rc=1
        n=0
        while [ ! -e "$READER/done" ] && [ "$n" -lt 60 ]; do n=$((n+1)); sleep 1; done
    fi
    if [ "$INBOX_OWNED" = 1 ]; then
        rm -f "$INBOX/kairos-manager-fixture-1.apk" "$INBOX/kairos-manager-fixture-2.apk" "$INBOX/kairos-manager-write-probe"
    fi
    printf '%s\n' "$rc" >"$OUT/result"
    echo "MANAGER_TEST_ENDED rc=$rc out=$OUT"
    exit "$rc"
}
trap cleanup EXIT
trap 'exit 1' HUP INT TERM
mkdir -p "$INBOX"
[ "$(CDPATH= cd "$INBOX" && pwd -P)" = "$INBOX" ]
for name in kairos-manager-fixture-1.apk kairos-manager-fixture-2.apk kairos-manager-write-probe; do [ ! -e "$INBOX/$name" ] && [ ! -L "$INBOX/$name" ]; done
INBOX_OWNED=1
cp "$KIT/kairos-manager-fixture-1.apk" "$KIT/kairos-manager-fixture-2.apk" "$INBOX/"
ANDROID_READER_HEADLESS=1 ANDROID_READER_MEMORY_MB=384 ANDROID_READER_TEST_SECONDS=900 ./kairos-home.sh
READER=$(cat "$RUN/reader.lock/session")
printf '%s\n' "$READER" >"$OUT/reader.session"
for n in $(seq 1 180); do
    [ ! -e "$READER/done" ]
    [ ! -e "$READER/reading" ] || break
    sleep 1
done
[ -e "$READER/reading" ]
[ ! -e "$READER/native.launcher" ]
FRAMEWORK=$(cat "$READER/framework.session")
CG=$(cat "$FRAMEWORK/cgroup")
cp "$RUN/init.identity" "$OUT/init.identity"
lipc-set-prop com.lab126.powerd preventScreenSaver 1
virtual_only
android /system/bin/cat /proc/mounts >"$OUT/mounts.private.txt"
grep -q ' /kairos-apks .*ro,' "$OUT/mounts.private.txt"
if android /system/bin/sh -c 'echo forbidden >/kairos-apks/kairos-manager-write-probe' >"$OUT/write-guard.txt" 2>&1; then exit 1; fi
for package in org.kairos.managerfixture org.kairos.managertest; do
    android /system/bin/pm list packages "$package" >"$OUT/$package.before.txt"
    [ ! -s "$OUT/$package.before.txt" ]
done
android /system/bin/sh -c 'cat >/data/local/tmp/kairos-manager-instrumentation.apk' <"$KIT/kairos-manager-instrumentation.apk"
android /system/bin/pm install -r /data/local/tmp/kairos-manager-instrumentation.apk >"$OUT/install-runner.txt"
grep -q '^Success' "$OUT/install-runner.txt"
TEST_OWNED=1
OLD_SOURCES=$(android /system/bin/settings get secure install_non_market_apps)
case "$OLD_SOURCES" in 0|1|null) ;; *) exit 1 ;; esac
printf '%s\n' "$OLD_SOURCES" >"$OUT/original-unknown-sources.txt"
SETTINGS_SAVED=1
# Allow only this disposable virtual trial; restore the exact prior value.
if [ "$MODE" = full ]; then
    android /system/bin/settings put secure install_non_market_apps 1
else SETTINGS_SAVED=0; fi
if [ "$MODE" = alarms ]; then
    busybox timeout 60 sh -c 'echo $$ >"$1/tasks"; shift; exec "$@"' sh "$CG" "$A/android-shell.sh" /system/bin/am instrument -w -e mode alarms org.kairos.managertest/.ManagerTest >"$OUT/alarms.private.txt" 2>&1
    grep -q DIRECT_PENDING_FUTURE_CANCEL_ALARMS_PASS "$OUT/alarms.private.txt"
    for n in $(seq 1 10); do
        android /system/bin/dumpsys alarm >"$OUT/alarms-after.private.txt"
        grep -q 'Broadcast ref count: 0' "$OUT/alarms-after.private.txt" && break
        sleep 1
    done
    grep -q 'Broadcast ref count: 0' "$OUT/alarms-after.private.txt"
elif [ "$MODE" = history ]; then
    # This is an isolated history contract, not another installer-UI trial.
    android /system/bin/pm install /kairos-apks/kairos-manager-fixture-1.apk >"$OUT/history-fixture.txt"
    grep -q '^Success' "$OUT/history-fixture.txt"
    for stage in prepare check; do
        android /system/bin/am instrument -w -e mode "history-$stage" org.kairos.managertest/.ManagerTest >"$OUT/history-$stage.private.txt"
        if [ "$stage" = prepare ]; then
            grep -q HOME_HISTORY_PREPARED "$OUT/history-$stage.private.txt"
            android /system/bin/am force-stop org.kairos.launcher
        else grep -q HOME_HISTORY_PROCESS_PERSISTENCE_PASS "$OUT/history-$stage.private.txt"; fi
    done
elif [ "$MODE" = preview ]; then
    container_running
    APP_FILES=/proc/$pid/root/data/data/org.kairos.launcher/files
    (
        if busybox timeout 600 sh -c 'echo $$ >"$1/tasks"; shift; exec "$@"' sh "$CG" "$A/android-shell.sh" /system/bin/am instrument -w -e mode preview org.kairos.managertest/.ManagerTest >"$OUT/instrumentation.private.txt" 2>&1; then
            echo 0 >"$OUT/instrument.exit"
        else echo "$?" >"$OUT/instrument.exit"; fi
    ) &
    instrument_pid=$!
    last_capture=
    for n in $(seq 1 240); do
        reader_lease_alive "$READER"
        [ ! -e "$OUT/instrument.exit" ] || break
        name=$(cat "$APP_FILES/manager-preview.request" 2>/dev/null || true)
        case "$name" in
            home|apps|details|launcher)
                if [ "$name" != "$last_capture" ]; then
                    virtual_only
                    budget "$A/android-headless-capture.sh" "$OUT/$name.ppm" >>"$OUT/captures.log" 2>&1
                    android /system/bin/sh -c 'printf "%s\n" "$1" >"/data/data/org.kairos.launcher/files/manager-preview.ack"' sh "$name"
                    last_capture=$name
                fi
                ;;
            '') ;;
            *) echo 'Unexpected preview capture name' >&2; exit 1 ;;
        esac
        sleep 1
    done
    [ -e "$OUT/instrument.exit" ] && [ "$(cat "$OUT/instrument.exit")" = 0 ]
    wait "$instrument_pid"
    grep -q MANAGER_LAYOUT_PREVIEW_PASS "$OUT/instrumentation.private.txt"
    for name in home apps details launcher; do [ -s "$OUT/$name.ppm" ]; done
else
    busybox timeout 600 sh -c 'echo $$ >"$1/tasks"; shift; exec "$@"' sh "$CG" "$A/android-shell.sh" /system/bin/am instrument -w -e mode full org.kairos.managertest/.ManagerTest >"$OUT/instrumentation.private.txt" 2>&1
    grep -q MANAGER_INSTALL_CANCEL_UPDATE_DATA_UNINSTALL_PASS "$OUT/instrumentation.private.txt"
fi
remove_tests
restore_settings
android /system/bin/rm /data/local/tmp/kairos-manager-instrumentation.apk
virtual_only
./android-reader.sh stop
for n in $(seq 1 60); do [ ! -e "$READER/done" ] || break; sleep 1; done
[ -e "$READER/done" ]
cp "$READER/startup-phases.tsv" "$OUT/phases.tsv"
cp "$FRAMEWORK/memory.peak" "$FRAMEWORK/memory.failcnt" "$FRAMEWORK/memory.oom_control" "$OUT/"
grep -q '^oom_kill 0$' "$OUT/memory.oom_control"
for lock in reader framework foreground; do [ ! -d "$RUN/$lock.lock" ]; done
case "$MODE" in
    full) echo "MANAGER_INSTALL_UI_RECOVERY_PASS out=$OUT" ;;
    preview) echo "MANAGER_COMPOSITE_PREVIEW_RECOVERY_PASS out=$OUT" ;;
    history) echo "MANAGER_HISTORY_RECOVERY_PASS out=$OUT" ;;
    alarms) echo "MANAGER_ALARM_CONTRACT_RECOVERY_PASS out=$OUT" ;;
esac
