#!/bin/sh
# Disposable app-list integration, strictly on the virtual display.
set -eu
[ "${1:-}" = --headless ] && [ "$#" = 3 ] || { echo "usage: android-catalog-test.sh --headless FIXTURE_APK NATIVE_INPUT" >&2; exit 1; }
SCRIPT_DIR=$(CDPATH= cd "$(dirname "$0")" && pwd)
. "$SCRIPT_DIR/android-common.sh"
. "$SCRIPT_DIR/android-reader-common.sh"
cd "$A"
[ "$(./android-reader.sh status)" = stopped ]
FIXTURE=$2
INPUT=$3
for file in "$FIXTURE" "$INPUT"; do
    case "$file" in "$A"/*) ;; *) exit 1 ;; esac
    [ -f "$file" ]
done
OUT=$(mktemp -d "$A/catalog-test.XXXXXX")
chmod 0700 "$OUT"
printf '%s\n' "$OUT" >"$A/catalog-test.latest"
printf '%s %s\n' "$$" "$(process_start_time "$$")" >"$OUT/driver.owner"
READER_STATE_ROOT=$OUT/state
export READER_STATE_ROOT
mkdir -p "$READER_STATE_ROOT"
READER=
fixture_owned=0
budget() {
    reader_lease_alive "$READER"
    cmp -s "$RUN/init.identity" "$OUT/init.identity"
    busybox timeout 30 sh -c 'echo $$ >"$1/tasks"; shift; exec "$@"' sh "$CG" "$@"
}
android() { budget "$A/android-shell.sh" "$@"; }
virtual_only() {
    android /system/bin/sh -c 'test "$(getprop sys.kindle.headless)" = 1; test "$(getprop sys.kindle.frames)" = 0; test "$(getprop sys.kindle.display)" != 1; test ! -e /dev/input/event1'
}
cleanup() {
    rc=$?
    trap - EXIT
    if [ -n "$READER" ] && reader_lease_alive "$READER"; then
        if [ "$fixture_owned" = 1 ]; then
            android /system/bin/pm uninstall org.kairos.fixture >"$OUT/cleanup-uninstall.txt" 2>&1 || rc=1
        fi
        ./android-reader.sh stop || rc=1
        n=0
        while [ ! -e "$READER/done" ] && [ "$n" -lt 60 ]; do n=$((n+1)); sleep 1; done
    fi
    printf '%s\n' "$rc" >"$OUT/result"
    echo "CATALOG_TEST_ENDED rc=$rc out=$OUT"
    exit "$rc"
}
trap cleanup EXIT
trap 'exit 1' HUP INT TERM
ANDROID_READER_HEADLESS=1 ANDROID_READER_MEMORY_MB=384 ANDROID_READER_TEST_SECONDS=900 ./android-reader.sh start kairos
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
lipc-set-prop com.lab126.powerd preventScreenSaver 1
virtual_only
android /system/bin/pm list packages org.kairos.fixture >"$OUT/fixture-before.txt"
[ ! -s "$OUT/fixture-before.txt" ]
android /system/bin/sh -c 'cat >/data/local/tmp/kairos-fixture.apk' <"$FIXTURE"
android /system/bin/sh -c 'cat >/data/local/tmp/kairos-swipe; chmod 0700 /data/local/tmp/kairos-swipe' <"$INPUT"
native=/data/local/tmp/kairos-swipe
android "$native" --self-test >"$OUT/self-test.txt"
if android "$native" --tap 200 400 >"$OUT/physical-guard.txt" 2>&1; then exit 1; fi
if android "$native" --headless-swipe 0 0 1272 0 200 >"$OUT/coordinate-guard.txt" 2>&1; then exit 1; fi
logs() { android /system/bin/logcat -d -v brief -s Kairos:I '*:S' >"$OUT/catalog.private.log"; }
query_count() { logs; grep -c KAIROS_CATALOG_QUERY "$OUT/catalog.private.log" || true; }
wait_count() {
    count=$1
    for n in $(seq 1 25); do
        logs
        last=$(grep KAIROS_CATALOG_BOUND "$OUT/catalog.private.log" | tail -1)
        case "$last" in *"count=$count "*) sleep 1; return 0 ;; esac
        sleep 1
    done
    return 1
}
capture() {
    virtual_only
    sleep 1
    budget "$A/android-headless-capture.sh" "$OUT/$1.ppm"
    logs
    cp "$OUT/catalog.private.log" "$OUT/$1.catalog.private.log"
}
focus() {
    for n in $(seq 1 25); do
        android /system/bin/dumpsys window windows >"$OUT/focus.private.txt"
        grep 'mCurrentFocus=' "$OUT/focus.private.txt" | grep -Fq "$1/" && return 0
        sleep 1
    done
    return 1
}
for n in $(seq 1 25); do
    logs
    base_count=$(sed -n 's/.*KAIROS_CATALOG_BOUND count=\([0-9]*\) .*/\1/p' "$OUT/catalog.private.log" | tail -1)
    [ -z "$base_count" ] || break
    sleep 1
done
case "$base_count" in ''|*[!0-9]*) exit 1 ;; esac
wait_count "$base_count"
before=$(query_count)
# Mark ownership before install: partial PackageManager success also needs cleanup.
fixture_owned=1
android /system/bin/pm install -r /data/local/tmp/kairos-fixture.apk >"$OUT/install.txt"
grep -q '^Success' "$OUT/install.txt"
wait_count "$((base_count+14))"
capture installed
android /system/bin/pm install -r /data/local/tmp/kairos-fixture.apk >"$OUT/update.txt"
grep -q '^Success' "$OUT/update.txt"
for n in $(seq 1 25); do
    queries=$(query_count)
    [ "$queries" -ge $((before+2)) ] && break
    sleep 1
done
[ "$queries" -ge $((before+2)) ]
wait_count "$((base_count+14))"
capture updated
android /system/bin/pm disable org.kairos.fixture/.Fixture01 >"$OUT/disabled.txt"
wait_count "$((base_count+13))"
capture disabled
android /system/bin/pm enable org.kairos.fixture/.Fixture01 >"$OUT/enabled.txt"
wait_count "$((base_count+14))"
capture enabled
# All input coordinates are in the virtual 1272x1696 display.
android "$native" --headless-swipe 650 1420 650 450 800 >"$OUT/scroll1.txt"
sleep 2
android "$native" --headless-swipe 650 1420 650 450 800 >"$OUT/scroll2.txt"
sleep 2
capture scrolled
# Review the private composite before selecting a recycled row. A bounded file
# handoff avoids guessing a label's actual bounds and has no physical UI effect.
touch "$OUT/selection.ready"
for n in $(seq 1 180); do
    reader_lease_alive "$READER"
    [ ! -e "$OUT/selection.coords" ] || break
    sleep 1
done
read -r x y alias <"$OUT/selection.coords"
case "$alias" in Fixture[0-9][0-9]) ;; *) exit 1 ;; esac
android "$native" --headless-tap "$x" "$y" >"$OUT/selection.txt"
focus org.kairos.fixture
android /system/bin/dumpsys activity activities >"$OUT/selected.private.txt"
grep -q "mResumedActivity.*org.kairos.fixture/.$alias " "$OUT/selected.private.txt"
capture selected
android /system/bin/am start -n org.kairos.launcher/.LauncherActivity >"$OUT/return.txt"
focus org.kairos.launcher
wait_count "$((base_count+14))"
capture returned
# ActivityManager may decline a trim for the foreground home. Capture that
# result separately; it does not prove the Activity received the callback.
android /system/bin/am send-trim-memory org.kairos.launcher COMPLETE >"$OUT/visible-trim.txt" 2>&1
capture visible-trim
android /system/bin/am start -n com.android.settings/.Settings >"$OUT/away.txt"
focus com.android.settings
android /system/bin/am send-trim-memory org.kairos.launcher MODERATE >"$OUT/background-trim.txt"
sleep 1
logs
grep -q 'KAIROS_CATALOG_TRIM level=60' "$OUT/catalog.private.log"
android /system/bin/am start -n org.kairos.launcher/.LauncherActivity >"$OUT/trim-return.txt"
focus org.kairos.launcher
wait_count "$((base_count+14))"
capture trim-return
android /system/bin/pm uninstall org.kairos.fixture >"$OUT/uninstall.txt"
grep -q '^Success' "$OUT/uninstall.txt"
fixture_owned=0
wait_count "$base_count"
capture final
android /system/bin/pm list packages org.kairos.fixture >"$OUT/fixture-after.txt"
[ ! -s "$OUT/fixture-after.txt" ]
android /system/bin/rm /data/local/tmp/kairos-fixture.apk /data/local/tmp/kairos-swipe
virtual_only
./android-reader.sh stop
for n in $(seq 1 60); do [ ! -e "$READER/done" ] || break; sleep 1; done
[ -e "$READER/done" ]
cp "$READER/startup-phases.tsv" "$OUT/phases.tsv"
cp "$FRAMEWORK/memory.peak" "$FRAMEWORK/memory.failcnt" "$FRAMEWORK/memory.oom_control" "$OUT/"
grep -q '^oom_kill 0$' "$OUT/memory.oom_control"
for lock in reader framework foreground; do [ ! -d "$RUN/$lock.lock" ]; done
echo "CATALOG_TEST_PASS out=$OUT"
