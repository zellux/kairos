#!/bin/sh
# Snapshot-backed candidates: review actual before/after pages before reporting.
# Usage: android-refresh-bench.sh [PAIRS=1] [full|damage|swaprect]
set -eu
SCRIPT_DIR=$(CDPATH= cd "$(dirname "$0")" && pwd)
. "$SCRIPT_DIR/android-common.sh"
PAIRS=${1:-1}
CONFIG=${2:-full}
case "$PAIRS" in ''|*[!0-9]*) exit 1 ;; esac
[ "$PAIRS" -ge 1 ] && [ "$PAIRS" -le 3 ]
case "$CONFIG" in full) refresh=full; swaprect=0 ;; damage) refresh=damage; swaprect=0 ;; swaprect) refresh=damage; swaprect=1 ;; *) exit 1 ;; esac
SESSION=$(cat "$RUN/foreground.lock/session")
grep -qx display-on "$SESSION/journal"
container_running
cmp -s "$SESSION/init.identity" "$RUN/init.identity"
android() { "$SCRIPT_DIR/android-shell.sh" "$@"; }
umask 077
mkdir -p "$SESSION/bench"
framework=$(cat "$SESSION/framework.session")
cg=$(cat "$framework/cgroup")
case "$cg" in /sys/fs/cgroup/memory/wereader-android-*) ;; *) exit 1 ;; esac
memory_mb=$(($(cat "$cg/memory.limit_in_bytes") / 1048576))
reader_ready() {
    [ ! -e "$SESSION/done" ] && cmp -s "$SESSION/init.identity" "$RUN/init.identity" || return 1
    busybox timeout 5 "$SCRIPT_DIR/android-shell.sh" /system/bin/dumpsys activity activities >"$1" || return 1
    grep -q 'mResumedActivity.*com.tencent.weread.eink/com.tencent.weread.ReaderFragmentActivity' "$1"
}
original_refresh=$(android /system/bin/getprop sys.kindle.refresh)
original_swap=$(android /system/bin/getprop debug.sf.kindle_swaprect)
original_timing=$(android /system/bin/getprop debug.sf.kindle_timing)
restore() {
    android /system/bin/setprop sys.kindle.refresh "$original_refresh" 2>/dev/null || true
    android /system/bin/setprop debug.sf.kindle_swaprect "$original_swap" 2>/dev/null || true
    android /system/bin/setprop debug.sf.kindle_timing "$original_timing" 2>/dev/null || true
}
trap restore EXIT
android /system/bin/setprop debug.sf.kindle_timing 1
android /system/bin/setprop sys.kindle.refresh "$refresh"
android /system/bin/setprop debug.sf.kindle_swaprect "$swaprect"
android /system/bin/log -t KindleBench "config refresh=$refresh swaprect=$swaprect memory_mb=$memory_mb"
i=0
while [ "$i" -lt "$PAIRS" ]; do
    i=$((i+1))
    for direction in forward back; do
        id=$CONFIG-$memory_mb-$$-$i-$direction
        sample=$SESSION/bench/$id
        reader_ready "$sample.before.activities" || { echo 'Reader page not foreground; no tap sent' >&2; exit 1; }
        "$SCRIPT_DIR/android-app-capture.sh" "$sample.before.ppm" >/dev/null
        gzip "$sample.before.ppm"
        before=$(android /system/bin/getprop sys.kindle.frames)
        cp "$cg/memory.stat" "$sample.memory.before"
        cat "$cg/memory.failcnt" >"$sample.limit.before"
        # Text (including underlined paragraph notes) extends to x=1208.
        # Use the verified blank outer margins, not the text hit targets.
        case "$direction" in forward) x=1250 ;; back) x=20 ;; esac
        android /system/bin/log -t KindleBench "tap $x 850 sample=$id"
        if ! android /system/bin/kindle_tap_test --tap "$x" 850 >"$sample.inject.txt"; then
            android /system/bin/log -t KindleBench 'reject native injection failed'
            exit 1
        fi
        wait_count=0
        after=$before
        while [ "$wait_count" -lt 30 ] && [ "$after" = "$before" ]; do
            [ ! -e "$SESSION/done" ]
            sleep 1
            after=$(android /system/bin/getprop sys.kindle.frames)
            wait_count=$((wait_count+1))
        done
        if [ "$after" = "$before" ]; then
            android /system/bin/log -t KindleBench 'reject no natural frame within 30s'
            exit 1
        fi
        sleep 1
        if ! reader_ready "$sample.after.activities"; then
            android /system/bin/log -t KindleBench 'reject activity changed'
            exit 1
        fi
        # Save each response promptly: logd's per-UID chatty pruning can
        # expire earlier SurfaceFlinger frames before session recovery.
        busybox timeout 5 "$SCRIPT_DIR/android-shell.sh" /system/bin/logcat -d -v threadtime \
            -s KindleBench:I KindleNativeInput:I gralloc.kindle:I SurfaceFlinger:I \
            ActivityManager:E InputDispatcher:W '*:S' >"$sample.logcat.txt"
        # End timing before the diagnostic repaint.
        "$SCRIPT_DIR/android-app-capture.sh" "$sample.after.ppm" >/dev/null
        gzip "$sample.after.ppm"
        cp "$cg/memory.stat" "$sample.memory.after"
        cat "$cg/memory.failcnt" >"$sample.limit.after"
        printf '%s\t%s\t%s\tPENDING_REVIEW\n' "$id" "$before" "$after" >>"$SESSION/bench/manifest.tsv"
    done
done
android /system/bin/log -t KindleBench done
echo "REFRESH_BENCH_CAPTURED review_required=true session=$SESSION"
