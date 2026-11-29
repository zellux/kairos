#!/bin/sh
# Bounded virtual-only catalog/window-memory cohort; never exposes host touch.
set -eu
[ "${1:-}" = --headless ] || { echo 'usage: android-ui-profile.sh --headless COHORT' >&2; exit 1; }
tag=${2:?missing cohort}
case "$tag" in ''|*[!A-Za-z0-9_-]*) exit 1 ;; esac
[ "${#tag}" -le 32 ]
SCRIPT_DIR=$(CDPATH= cd "$(dirname "$0")" && pwd)
. "$SCRIPT_DIR/android-common.sh"
. "$SCRIPT_DIR/android-reader-common.sh"
cd "$A"
[ "$(./android-reader.sh status)" = stopped ]
OUT=$(mktemp -d "$A/ui-profile-$tag.XXXXXX")
chmod 0700 "$OUT"
printf '%s %s\n' "$$" "$(process_start_time "$$")" >"$OUT/driver.owner"
printf '%s\n' "$OUT" >"$A/ui-profile.latest"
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
    echo "UI_PROFILE_ENDED cohort=$tag rc=$rc out=$OUT"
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
    android /system/bin/sh -c 'test "$(getprop sys.kindle.headless)" = 1; test "$(getprop sys.kindle.frames)" = 0; test ! -e /dev/input/event1'
}
focus() {
    wanted=$1
    for n in $(seq 1 25); do
        android /system/bin/dumpsys window windows >"$OUT/focus.private.txt"
        if grep 'mCurrentFocus=' "$OUT/focus.private.txt" | grep -Fq "$wanted/"; then return 0; fi
        sleep 1
    done
    return 1
}
snapshot() {
    stage=$1
    virtual_only
    android_phase "$READER" "ui.$stage.snapshot"
    android /system/bin/ps >"$OUT/$stage.ps.private.txt"
    app_pid=$(awk '$NF=="org.kairos.launcher" {print $2}' "$OUT/$stage.ps.private.txt")
    sf_pid=$(awk '$NF=="surfaceflinger" || $NF=="/system/bin/surfaceflinger" {print $2}' "$OUT/$stage.ps.private.txt")
    controls_pid=$(android /system/bin/sh -c '
        for p in /proc/[0-9]*; do
            case "$(readlink "$p/exe" 2>/dev/null)" in
                */app_process*)
                    case "$(tr "\\000" " " <"$p/cmdline" 2>/dev/null)" in
                        *" org.wereader.kindle.ReaderControls "*) echo "${p##*/}" ;;
                    esac ;;
            esac
        done')
    for role in app controls sf; do
        case "$role" in app) p=$app_pid ;; controls) p=$controls_pid ;; sf) p=$sf_pid ;; esac
        case "$p" in ''|*[!0-9]*) echo "missing or ambiguous process: $role" >&2; return 1 ;; esac
        printf '%s\n' "$p" >"$OUT/$stage.$role.pid"
        container_running
        # The guest's older stat lacks -L. Use the host BusyBox against the
        # owned namespace's proc mount; read metadata only, never pixel data.
        for fd in /proc/"$pid"/root/proc/"$p"/fd/*; do
            case "$(readlink "$fd" 2>/dev/null)" in
                *kindle-gralloc*) busybox stat -L -c '%D %i %s' "$fd" ;;
            esac
        done >"$OUT/$stage.$role.gralloc-fds.private.txt"
        android /system/bin/cat "/proc/$p/smaps" >"$OUT/$stage.$role.smaps.private.txt"
        android /system/bin/dumpsys meminfo "$p" >"$OUT/$stage.$role.meminfo.private.txt"
    done
    android /system/bin/dumpsys SurfaceFlinger >"$OUT/$stage.sf.private.txt"
    budget "$A/android-headless-capture.sh" "$OUT/$stage.ppm"
}
virtual_only
focus org.kairos.launcher
for n in $(seq 1 20); do
    android /system/bin/logcat -d -v brief -s Kairos:I '*:S' >"$OUT/catalog-ready.private.log"
    grep -q KAIROS_CATALOG_BOUND "$OUT/catalog-ready.private.log" && break
    sleep 1
done
grep -q KAIROS_CATALOG_BOUND "$OUT/catalog-ready.private.log"
snapshot initial
for round in 1 2 3; do
    android_phase "$READER" "ui.round$round.away"
    android /system/bin/am start -n com.android.settings/.Settings >"$OUT/round$round.away.private.txt"
    focus com.android.settings
    android_phase "$READER" "ui.round$round.return"
    android /system/bin/am start -n org.kairos.launcher/.LauncherActivity >"$OUT/round$round.return.private.txt"
    focus org.kairos.launcher
    sleep 1
done
snapshot returned
android /system/bin/setprop sys.kindle.reader_menu 1
sleep 2
snapshot menu
android /system/bin/setprop sys.kindle.reader_menu 0
sleep 1
snapshot closed
android /system/bin/logcat -d -v brief -s Kairos:I KindleReaderControls:I AndroidRuntime:E '*:S' >"$OUT/catalog.private.log"
virtual_only
./android-reader.sh stop
for n in $(seq 1 60); do [ ! -e "$READER/done" ] || break; sleep 1; done
[ -e "$READER/done" ]
cp "$READER/startup-phases.tsv" "$OUT/phases.tsv"
cp "$FRAMEWORK/memory.peak" "$FRAMEWORK/memory.failcnt" "$FRAMEWORK/memory.oom_control" "$OUT/"
grep -q '^oom_kill 0$' "$OUT/memory.oom_control"
for lock in reader framework foreground; do [ ! -d "$RUN/$lock.lock" ]; done
echo "UI_PROFILE_PASS cohort=$tag session=$READER out=$OUT"
