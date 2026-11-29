#!/bin/sh
# Preload or boot framework without panel writes or host input access.
set -eu
SCRIPT_DIR=$(CDPATH= cd "$(dirname "$0")" && pwd)
. "$SCRIPT_DIR/android-common.sh"
. "$SCRIPT_DIR/android-memory-budget.sh"
export A
MODE=${1:---preload}
APK=${ANDROID_TEST_APK:-}
NETWORK=${ANDROID_TEST_NETWORK:-0}
DIRECT_IO=${ANDROID_TEST_DIRECT_IO:-auto}
HOLD=${ANDROID_TEST_HOLD_SECONDS:-0}
OVERLAP_UI=${ANDROID_TEST_OVERLAP_UI_CHECK:-0}
case "$OVERLAP_UI" in 0|1) ;; *) exit 1 ;; esac
case "$MODE" in --preload|--framework|--boot) ;; *) echo 'usage: android-framework-test.sh [--preload|--framework|--boot]' >&2; exit 1 ;; esac
case "$DIRECT_IO" in
    auto) DIRECT_IO=0
        if [ "$MODE" != --preload ] && [ -x "$A/kindle-loop-cache" ]; then DIRECT_IO=1; fi ;;
    0|1|inspect) ;;
    *) exit 1 ;;
esac
[ "$MODE" != --preload ] || [ "$DIRECT_IO" = 0 ] || { echo 'direct I/O requires mounted Android images' >&2; exit 1; }
case "$NETWORK" in 0) ;; 1) [ "$MODE" = --boot ] && [ -x "$A/slirp4netns" ] ;; *) exit 1 ;; esac
case "$HOLD" in ''|*[!0-9]*) exit 1 ;; esac
[ "$HOLD" -le 300 ]
if [ -n "$APK" ]; then
    [ "$MODE" = --boot ] && [ -f "$APK" ]
fi
[ "$(id -u)" = 0 ]
mkdir -p "$RUN"
mkdir "$RUN/framework.lock" 2>/dev/null || { echo 'framework test/recovery already active' >&2; exit 1; }
if container_process || [ -d "$RUN/display.lock" ]; then
    rmdir "$RUN/framework.lock"
    echo 'stop existing tests/containers first' >&2
    exit 1
fi
SESSION=$(mktemp -d /var/local/android-framework.XXXXXX)
chmod 0700 "$SESSION"
echo "$SESSION" >"$RUN/framework.lock/session"
trap '"$SCRIPT_DIR/android-framework-recover.sh" "$A" "$SESSION"' EXIT
trap 'exit 1' HUP INT TERM
android_phase "$SESSION" framework.begin
if [ "$NETWORK" = 1 ]; then
    touch "$SESSION/network.enabled"
    cat /proc/net/route >"$SESSION/host-route.before"
    if command -v iptables-save >/dev/null 2>&1; then iptables-save >"$SESSION/host-iptables.before"; fi
fi
# Arming the watchdog precedes all power/cgroup changes. Only Android's init
# is moved into the cgroup; this shell and its recovery stay outside it.
# Allow the explicitly requested diagnostic hold in addition to the boot
# budget, so a slow first draw does not consume the phone-scanning window.
# Both remain bounded: 300 seconds for boot plus at most 300 for diagnostics.
watchdog_periods=$((10 + (HOLD + 29) / 30))
setsid sh -c 'n=0; while [ "$n" -lt "$4" ]; do sleep 30; [ ! -e "$3/done" ] || exit 0; n=$((n + 1)); done; exec "$1/android-framework-recover.sh" "$2" "$3"' \
    sh "$SCRIPT_DIR" "$A" "$SESSION" "$watchdog_periods" >"$SESSION/watchdog.log" 2>&1 </dev/null &
lipc-get-prop com.lab126.powerd preventScreenSaver >"$SESSION/power.original"
lipc-set-prop com.lab126.powerd preventScreenSaver 1
available=$(busybox awk '/^MemAvailable:/ {print $2}' /proc/meminfo)
android_memory_budget "$MODE" "$available" "${ANDROID_TEST_MEMORY_MB:-auto}"
printf 'memory_mb=%s host_available_kib=%s reserve_kib=65536\n' "$budget_mb" "$available" >"$SESSION/memory-budget.txt"
echo "ANDROID_MEMORY_BUDGET memory_mb=$budget_mb host_available_kib=$available"
CG=/sys/fs/cgroup/memory/wereader-android-$$
mkdir "$CG"
echo "$CG" >"$SESSION/cgroup"
# memory.failcnt counts limit hits, including successful reclaim. Reject OOM
# kills instead; keep the raw limit-hit count visible in results and logs.
check_memory() {
    kills=$(busybox awk '$1 == "oom_kill" {print $2}' "$CG/memory.oom_control")
    [ "$kills" = 0 ] || { echo "Android cgroup OOM kills: ${kills:-unavailable}" >&2; return 1; }
}
echo "$memory_limit" >"$CG/memory.limit_in_bytes"
if [ -e "$CG/memory.memsw.limit_in_bytes" ]; then
    echo "$memsw_limit" >"$CG/memory.memsw.limit_in_bytes"
fi
if [ "$MODE" != --preload ]; then
    ANDROID_DIRECT_IO="$DIRECT_IO" ANDROID_DISPLAY=1 ANDROID_PRIVATE_NETWORK=1 ANDROID_STORAGE=1 ANDROID_MEMORY_CGROUP="$CG" ANDROID_APK="$APK" "$SCRIPT_DIR/android-start.sh"
else
    "$SCRIPT_DIR/android-start.sh"
fi
cp "$RUN/init.identity" "$SESSION/init.identity"
container_running
echo "$pid" >"$CG/tasks"
android_phase "$SESSION" container.ready
if [ "$NETWORK" = 1 ]; then "$SCRIPT_DIR/android-network-start.sh"; fi
if [ "$MODE" != --preload ]; then
    [ "$(readlink "/proc/$pid/ns/net")" != "$(readlink /proc/1/ns/net)" ]
    for prop in networktime bluetooth location cameraservice otadexopt; do
        "$SCRIPT_DIR/android-shell.sh" /system/bin/setprop "config.disable_$prop" true
    done
    # Initial validation need not spend minutes AOT-compiling every stock app.
    "$SCRIPT_DIR/android-shell.sh" /system/bin/setprop pm.dexopt.first-boot interpret-only
    "$SCRIPT_DIR/android-shell.sh" /system/bin/setprop pm.dexopt.boot interpret-only
    "$SCRIPT_DIR/android-shell.sh" /system/bin/setprop sys.kindle.headless 1
    "$SCRIPT_DIR/android-shell.sh" /system/bin/setprop sys.kindle.frames 0
    "$SCRIPT_DIR/android-shell.sh" /system/bin/setprop ctl.start surfaceflinger
    "$SCRIPT_DIR/android-shell.sh" /system/bin/setprop ctl.start installd
    "$SCRIPT_DIR/android-shell.sh" /system/bin/setprop ctl.start healthd
    "$SCRIPT_DIR/android-shell.sh" /system/bin/setprop ctl.start audioserver
    "$SCRIPT_DIR/android-shell.sh" /system/bin/setprop ctl.start lmkd
    "$SCRIPT_DIR/android-shell.sh" /system/bin/setprop ctl.start netd
    "$SCRIPT_DIR/android-shell.sh" /system/bin/setprop ctl.start vold
    "$SCRIPT_DIR/android-shell.sh" /system/bin/setprop ctl.start keystore
    "$SCRIPT_DIR/android-shell.sh" /system/bin/setprop ctl.start gatekeeperd
    service=zygote
else
    service=zygote-preload
fi
"$SCRIPT_DIR/android-shell.sh" /system/bin/setprop ctl.start "$service"
i=0
while [ "$i" -lt 20 ]; do
    if "$SCRIPT_DIR/android-shell.sh" /system/bin/kindle_zygote_test; then
        echo "ZYGOTE_TEST_PASS memory_peak=$(cat "$CG/memory.max_usage_in_bytes") memory_failcnt=$(cat "$CG/memory.failcnt")"
        break
    fi
    state=$("$SCRIPT_DIR/android-shell.sh" /system/bin/getprop "init.svc.$service")
    [ "$state" != stopped ] || { echo 'zygote exited; see saved logcat' >&2; exit 1; }
    i=$((i + 1))
    sleep 1
done
[ "$i" -lt 20 ] || { echo 'zygote query timed out; see saved logcat' >&2; exit 1; }
android_phase "$SESSION" zygote.ready
[ "$MODE" != --preload ] || exit 0
i=0
while [ "$i" -lt 180 ]; do
    ready=true
    for name in activity package power display window; do
        if ! "$SCRIPT_DIR/android-shell.sh" /system/bin/service check "$name" | busybox grep -q ': found'; then ready=false; break; fi
    done
    if [ "$ready" = true ]; then
        "$SCRIPT_DIR/android-shell.sh" /system/bin/service list
        "$SCRIPT_DIR/android-shell.sh" /system/bin/setprop ctl.start framework-probe
        j=0
        while [ "$j" -lt 10 ]; do
            result=$("$SCRIPT_DIR/android-shell.sh" /system/bin/getprop sys.kindle.java_probe)
            [ "$result" != pass ] || break
            j=$((j + 1))
            sleep 1
        done
        [ "$result" = pass ] || { echo 'Java/Skia probe failed; see saved logcat' >&2; exit 1; }
        echo JAVA_PACKAGE_RPC_AND_SOFTWARE_CANVAS_PASS
        android_phase "$SESSION" java.core.ready
        early_ui=
        early_home=
        if [ "$MODE" = --boot ] && [ "$OVERLAP_UI" = 1 ]; then
            early_ui=$("$SCRIPT_DIR/android-shell.sh" /system/bin/pidof com.android.systemui || true)
            early_home=$("$SCRIPT_DIR/android-shell.sh" /system/bin/pidof com.android.launcher || true)
            if [ -n "$early_ui" ] && [ -n "$early_home" ]; then
                read -r ui_observation_up unused </proc/uptime
                # Round the deadline upwards so integer-second arithmetic
                # never shortens the existing 15-second observation window.
                ui_deadline=$(( ${ui_observation_up%%.*} + 16 ))
                android_phase "$SESSION" desktop.observation.started
            fi
        fi
        # Registration alone can precede a later system_server startup crash.
        sleep 10
        "$SCRIPT_DIR/android-shell.sh" /system/bin/kindle_zygote_test
        for name in activity package power display window; do
            "$SCRIPT_DIR/android-shell.sh" /system/bin/service check "$name" | busybox grep -q ': found'
        done
        [ "$("$SCRIPT_DIR/android-shell.sh" /system/bin/getprop sys.kindle.frames)" = 0 ]
        headless=$("$SCRIPT_DIR/android-shell.sh" /system/bin/getprop sys.kindle.headless_frames)
        case "$headless" in ''|*[!0-9]*) exit 1 ;; esac
        [ "$headless" -gt 0 ]
        check_memory
        boot=$("$SCRIPT_DIR/android-shell.sh" /system/bin/getprop sys.boot_completed)
        echo "FRAMEWORK_CORE_SERVICES_PASS memory_peak=$(cat "$CG/memory.max_usage_in_bytes") memory_limit_hits=$(cat "$CG/memory.failcnt") oom_kills=0 headless_frames=$headless boot_completed=${boot:-0} screen_drawn=false"
        android_phase "$SESSION" framework.core.checked
        if [ "$MODE" = --boot ]; then
            k=0
            while [ "$boot" != 1 ] && [ "$k" -lt 60 ]; do
                state=$("$SCRIPT_DIR/android-shell.sh" /system/bin/getprop init.svc.zygote)
                [ "$state" = running ] || { echo 'zygote stopped during boot' >&2; exit 1; }
                sleep 1
                k=$((k + 1))
                boot=$("$SCRIPT_DIR/android-shell.sh" /system/bin/getprop sys.boot_completed)
            done
            [ "$boot" = 1 ] || { echo 'boot completion timed out' >&2; exit 1; }
            check_memory
            echo "ANDROID_BOOT_COMPLETED_PASS memory_peak=$(cat "$CG/memory.max_usage_in_bytes") memory_limit_hits=$(cat "$CG/memory.failcnt") oom_kills=0 screen_drawn=false"
            android_phase "$SESSION" boot.completed
            "$SCRIPT_DIR/android-shell.sh" /system/bin/setprop ctl.start boot-probe
            j=0
            while [ "$j" -lt 15 ]; do
                storage_result=$("$SCRIPT_DIR/android-shell.sh" /system/bin/getprop sys.kindle.storage_probe)
                [ "$storage_result" != pass ] || break
                j=$((j + 1))
                sleep 1
            done
            [ "$storage_result" = pass ] || {
                echo "user unlock/FUSE probe failed: state=$("$SCRIPT_DIR/android-shell.sh" /system/bin/getprop init.svc.boot-probe)" >&2
                exit 1
            }
            echo USER_UNLOCK_AND_PRIVATE_FUSE_IO_PASS
            android_phase "$SESSION" storage.checked
            "$SCRIPT_DIR/android-shell.sh" /system/bin/sh -c '
                p=$(/system/bin/pidof system_server)
                test "$(cat /proc/$p/oom_score_adj)" = -900
                test ! -w /dev/memcg/memory.limit_in_bytes
            '
            ui=$("$SCRIPT_DIR/android-shell.sh" /system/bin/pidof com.android.systemui)
            home=$("$SCRIPT_DIR/android-shell.sh" /system/bin/pidof com.android.launcher)
            ui_wait=15
            ui_observation=late
            if [ -n "$early_ui" ] && [ -n "$early_home" ] &&
                    [ "$ui" = "$early_ui" ] && [ "$home" = "$early_home" ]; then
                read -r ui_now unused </proc/uptime
                ui_wait=$(( ui_deadline - ${ui_now%%.*} ))
                [ "$ui_wait" -ge 0 ] || ui_wait=0
                ui_observation=early
            fi
            printf 'overlap=%s observation=%s remaining_wait_s=%s\n' \
                "$OVERLAP_UI" "$ui_observation" "$ui_wait" >"$SESSION/desktop-observation.txt"
            sleep "$ui_wait"
            [ "$ui" = "$("$SCRIPT_DIR/android-shell.sh" /system/bin/pidof com.android.systemui)" ]
            [ "$home" = "$("$SCRIPT_DIR/android-shell.sh" /system/bin/pidof com.android.launcher)" ]
            "$SCRIPT_DIR/android-shell.sh" /system/bin/dumpsys activity activities >"$SESSION/activities.txt"
            "$SCRIPT_DIR/android-shell.sh" /system/bin/dumpsys power >"$SESSION/power.txt"
            "$SCRIPT_DIR/android-shell.sh" /system/bin/sh -c 'cat /proc/net/dev; cat /proc/net/route; ls -l /dev/input' >"$SESSION/isolation.txt"
            busybox grep 'mResumedActivity.*com.android.launcher' "$SESSION/activities.txt" || {
                tail -20 "$SESSION/activities.txt" >&2
                exit 1
            }
            check_memory
            [ "$("$SCRIPT_DIR/android-shell.sh" /system/bin/getprop sys.kindle.frames)" = 0 ]
            echo "ANDROID_DESKTOP_STABLE_PASS memory_peak=$(cat "$CG/memory.max_usage_in_bytes") memory_limit_hits=$(cat "$CG/memory.failcnt") oom_kills=0 screen_drawn=false"
            android_phase "$SESSION" desktop.checked
            if [ "$NETWORK" = 1 ]; then
                "$SCRIPT_DIR/android-network-check.sh" "$SESSION"
                check_memory
                android_phase "$SESSION" network.checked
            fi
            if [ -n "$APK" ]; then
                "$SCRIPT_DIR/android-weread-test.sh" "$SESSION" "$CG"
                check_memory
                android_phase "$SESSION" app.test.done
            fi
            if [ "$HOLD" -gt 0 ]; then
                echo "DIAGNOSTIC_HOLD session=$SESSION seconds=$HOLD"
                hold_elapsed=0
                while [ "$hold_elapsed" -lt "$HOLD" ] && [ ! -e "$SESSION/release" ] && [ ! -e "$SESSION/done" ]; do
                    sleep 1
                    hold_elapsed=$((hold_elapsed+1))
                done
                [ ! -e "$SESSION/done" ]
            fi
        fi
        exit 0
    fi
    state=$("$SCRIPT_DIR/android-shell.sh" /system/bin/getprop init.svc.zygote)
    [ "$state" != stopped ] || { echo 'system_server/zygote exited; see saved logcat' >&2; exit 1; }
    i=$((i + 1))
    sleep 1
done
echo 'framework services timed out; see saved logcat' >&2
exit 1
