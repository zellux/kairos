#!/bin/sh
# Detached owner of one normal reading session. No SSH or trial-timer dependency.
set -eu
READER=$1
SCRIPT_DIR=$(CDPATH= cd "$(dirname "$0")" && pwd)
. "$SCRIPT_DIR/android-common.sh"
. "$SCRIPT_DIR/android-reader-common.sh"
. "$SCRIPT_DIR/android-native-startup-common.sh"
. "$SCRIPT_DIR/android-memory-budget.sh"
. "$SCRIPT_DIR/android-host-ui-common.sh"
. "$SCRIPT_DIR/android-host-memory.sh"
export A
PROFILE=$(cat "$READER/profile")
case "$PROFILE" in weread|kairos) ;; *) exit 1 ;; esac
export PROFILE
HEADLESS=${ANDROID_READER_HEADLESS:-0}
LIMIT=${ANDROID_READER_TEST_SECONDS:-0}
case "$HEADLESS" in 0|1) ;; *) exit 1 ;; esac
case "$LIMIT" in ''|*[!0-9]*) exit 1 ;; esac
[ "$LIMIT" -le 900 ]
reader_owns_lock "$READER"
reader_lock_control
[ ! -e "$READER/recovery.requested" ] && [ ! -e "$READER/done" ]
printf '%s %s\n' "$$" "$(process_start_time "$$")" >"$READER/owner.tmp"
mv "$READER/owner.tmp" "$READER/owner"
reader_state "$READER" preparing
reader_owner_state=preparing
reader_unlock_control
read -r now rest </proc/uptime
deadline=$(( ${now%%.*} + 300 ))
setsid "$SCRIPT_DIR/android-reader-watchdog.sh" "$A" "$READER" "$deadline" \
    >"$READER/watchdog.log" 2>&1 </dev/null &
trap '"$SCRIPT_DIR/android-reader-recover.sh" "$A" "$READER"' EXIT
trap 'exit 1' HUP INT TERM
reader_lease_alive "$READER"
! container_process
for name in framework foreground display home-ui app; do [ ! -d "$RUN/$name.lock" ]; done
host_ui_check
busybox flock --help >/dev/null 2>&1
APK=
if [ "$PROFILE" = weread ]; then
    APK=$A/apks/04d86bcdc1bbd77cab4ecc4d1c04e869d76dbabc79c60c52a707c64fc3e4b75f/weread-eink.apk
    [ -f "$APK" ]
fi
[ -x "$A/kindle-loop-cache" ] && [ -x "$A/kindle-input-test" ]
export APK
lipc-get-prop com.lab126.powerd preventScreenSaver >"$READER/power.original"
memory_refused() {
    echo 'Not enough memory to start. Close other applications and try again.' >"$READER/startup.error"
    echo insufficient-memory >"$READER/exit.reason"
    exit 1
}
ui_mode=$(host_kindle_ui_mode)
ui_stop_now=0
# With the native UI kept, refuse before touching any host state. In fallback
# mode (standard 1 GiB devices under KINDLE_UI=auto), keep the native UI when
# MemAvailable already meets admission, and stop it only when headroom is short.
if [ "$ui_mode" = stop ]; then
    ui_stop_now=1
else
    available=$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)
    if android_reader_memory_budget "$available" "${ANDROID_READER_MEMORY_MB:-auto}"; then
        touch "$READER/manager.ready"
    elif [ "$ui_mode" = fallback ]; then
        ui_stop_now=1
    else
        memory_refused
    fi
fi
mkdir "$RUN/framework.lock"
FRAMEWORK=$(mktemp -d /var/local/android-framework.XXXXXX) || { rmdir "$RUN/framework.lock"; exit 1; }
chmod 0700 "$FRAMEWORK"
echo "$FRAMEWORK" >"$RUN/framework.lock/session"
echo "$FRAMEWORK" >"$READER/framework.session"
cp "$READER/power.original" "$FRAMEWORK/power.original"
lipc-set-prop com.lab126.powerd preventScreenSaver 1
# Host-wide settings are journaled in the framework layer, whose recovery
# restores them even if this owner dies.
host_overcommit_apply "$FRAMEWORK"
host_swappiness_apply "$FRAMEWORK"
if [ "$ui_stop_now" = 1 ]; then
    # A Library launch keeps sh_integration_launcher inside appmgrd's process
    # group (and KPPMainApp is already paused), so leave appmgrd running there.
    if [ -f "$READER/native.launcher" ]; then
        host_kindle_ui_stop "$FRAMEWORK" force keep-appmgrd
    else
        host_kindle_ui_stop "$FRAMEWORK" force
    fi
    if android_memory_is_lowram; then
        # Count the memory the native UI released plus two thirds of free zram.
        # The host reserve is unchanged.
        available=$(android_memory_lowram_headroom)
    else
        available=$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)
    fi
    android_reader_memory_budget "$available" "${ANDROID_READER_MEMORY_MB:-auto}" || memory_refused
    touch "$READER/manager.ready"
fi
printf 'memory_mb=%s host_available_kib=%s reserve_kib=%s overcommit_original=%s swappiness_original=%s kindle_ui_stopped=%s\n' \
    "$budget_mb" "$available" "$((reserve_mb * 1024))" \
    "$(cat "$FRAMEWORK/overcommit.original" 2>/dev/null || echo unchanged)" \
    "$(cat "$FRAMEWORK/swappiness.original" 2>/dev/null || echo unchanged)" \
    "$(tr '\n' ',' <"$FRAMEWORK/kindle-ui.stopped" 2>/dev/null || true)" >"$READER/memory-budget.txt"
CG=/sys/fs/cgroup/memory/wereader-android-$$
mkdir "$CG"
echo "$CG" >"$FRAMEWORK/cgroup"
echo "$memory_limit" >"$CG/memory.limit_in_bytes"
if [ -f "$CG/memory.memsw.limit_in_bytes" ]; then echo "$memsw_limit" >"$CG/memory.memsw.limit_in_bytes"; fi
setsid sh -c '
    rc=0
    "$1/android-reader-boot.sh" "$2" "$3" "$4" || rc=$?
    echo "$rc" >"$2/boot.done"
    exit "$rc"' sh "$SCRIPT_DIR" "$READER" "$FRAMEWORK" "$CG" \
    >"$READER/boot.log" 2>&1 </dev/null &
worker=$!
printf '%s %s\n' "$worker" "$(process_start_time "$worker")" >"$READER/boot.owner"
foreground_started=0
power_started=0
last_touch=
while reader_lease_alive "$READER"; do
    if [ -e "$READER/native.retained" ] &&
            { ! native_launcher_alive "$READER" || ! reader_process_matches "$READER/native.shell"; }; then
        echo native-session-exited >"$READER/exit.reason"
        break
    fi
    if [ -f "$READER/native.launcher" ] && [ ! -e "$READER/native.handoff" ] &&
            ! native_launcher_alive "$READER"; then
        echo native-startup-abandoned >"$READER/exit.reason"
        break
    fi
    if ! android_memory_oom_free "$CG"; then
        echo guest-memory-failure >"$READER/exit.reason"
        break
    fi
    if [ -e "$READER/boot.done" ] && [ "$(cat "$READER/boot.done")" != 0 ]; then
        echo startup-failed >"$READER/exit.reason"; exit 1
    fi
    if [ -e "$READER/controls.ready" ]; then
        request=$(reader_android 5 /system/bin/getprop sys.kindle.exit_request) || exit 1
        [ "$request" != 1 ] || { echo user-request >"$READER/exit.reason"; break; }
        if [ "$HEADLESS" = 0 ] && [ "$power_started" = 0 ]; then
            setsid "$SCRIPT_DIR/android-reader-power.sh" "$READER" >"$READER/power.log" 2>&1 </dev/null &
            power_worker=$!
            printf '%s %s\n' "$power_worker" "$(process_start_time "$power_worker")" >"$READER/power.owner"
            power_started=1
        fi
        if [ "$HEADLESS" = 0 ] && [ "$foreground_started" = 0 ] && [ -f "$READER/power.ready" ]; then
            # Run foreground preflight while the native waiting page is still
            # visible. The foreground transaction requests release only after
            # it has checked the guest and acquired input.
            setsid "$SCRIPT_DIR/android-foreground-test.sh" --managed "$READER" "$FRAMEWORK" \
                >"$READER/foreground.log" 2>&1 </dev/null &
            foreground_worker=$!
            printf '%s %s\n' "$foreground_worker" "$(process_start_time "$foreground_worker")" >"$READER/foreground.owner"
            foreground_started=1
        fi
    fi
    if [ "$power_started" = 1 ] && ! reader_process_matches "$READER/power.owner"; then
        echo power-monitor-exited >"$READER/exit.reason"
        break
    fi
    if [ "$foreground_started" = 1 ] && ! reader_process_matches "$READER/foreground.owner"; then
        echo foreground-exited >"$READER/exit.reason"
        break
    fi
    if [ -e "$READER/app.ready" ] &&
            { [ "$HEADLESS" = 1 ] || [ -e "$READER/foreground.active" ]; }; then
        if [ ! -e "$READER/reading" ]; then
            touch "$READER/reading"
            if reader_lock_control; then
                reader_lease_alive "$READER" || { reader_unlock_control; break; }
                reader_state "$READER" reading
                reader_owner_state=reading
                reader_unlock_control
            fi
            read -r now rest </proc/uptime
            test_end=$(( ${now%%.*} + LIMIT ))
            # Native power policy owns physical idle sleep. Activity is fed
            # back by the bounded EventHub touch timestamp, not fake key input.
            lipc-set-prop com.lab126.powerd touchScreenSaverTimeout 1 || true
            lipc-set-prop com.lab126.powerd preventScreenSaver "$(cat "$READER/power.original")"
        fi
        if [ "$LIMIT" -gt 0 ]; then
            read -r now rest </proc/uptime
            [ "${now%%.*}" -lt "$test_end" ] || { echo test-limit >"$READER/exit.reason"; break; }
        fi
    fi
    if [ -e "$READER/reading" ]; then
        desired_state=reading
        [ ! -e "$READER/asleep" ] || desired_state=sleeping
        # This owner writes live states; recovery revokes its lease before
        # publishing restoring/stopped. Keep the last successful write locally.
        if [ "$reader_owner_state" != "$desired_state" ] && reader_lock_control; then
            if reader_lease_alive "$READER"; then
                reader_state "$READER" "$desired_state"
                reader_owner_state=$desired_state
            fi
            reader_unlock_control
        fi
        if [ ! -e "$READER/asleep" ]; then
            touch_epoch=$(reader_android 5 /system/bin/getprop sys.kindle.touch_epoch) || exit 1
            if [ "$touch_epoch" != "$last_touch" ]; then
                last_touch=$touch_epoch
                lipc-set-prop com.lab126.powerd touchScreenSaverTimeout 1 || true
            fi
        fi
    elif [ "$(lipc-get-prop com.lab126.powerd state)" != active ]; then
        echo startup-sleep >"$READER/exit.reason"
        break
    fi
    if [ -f "$READER/foreground.session" ]; then
        fg=$(cat "$READER/foreground.session")
        [ ! -e "$fg/done" ] || break
    fi
    sleep 1
done
