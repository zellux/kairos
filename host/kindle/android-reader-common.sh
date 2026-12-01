#!/bin/sh
# Source after android-common.sh. Reader leases never identify a process by PID alone.
READER_STATE_ROOT=${READER_STATE_ROOT:-/var/local}

reader_valid_session() {
    reader_id=${1#"$READER_STATE_ROOT/wereader-session."}
    [ "$reader_id" != "$1" ] && [ "${#reader_id}" = 6 ] || return 1
    case "$reader_id" in *[!A-Za-z0-9]*) return 1 ;; esac
    [ -d "$1" ] && [ ! -L "$1" ] || return 1
    [ "$(CDPATH= cd "$1" && pwd -P)" = "$1" ]
}

reader_owns_lock() {
    reader_valid_session "$1" &&
        [ "$(cat "$RUN/reader.lock/session" 2>/dev/null)" = "$1" ]
}

reader_process_matches() {
    [ -r "$1" ] || return 1
    read -r reader_pid reader_stamp reader_extra <"$1" || return 1
    case "$reader_pid:$reader_stamp" in *[!0-9:]*|:*|*:) return 1 ;; esac
    [ -z "$reader_extra" ] && [ "$reader_pid" -gt 1 ] || return 1
    # Namespace setup still reads the inherited host procfs, but kill(0) is
    # already resolved in the new PID namespace. The exact proc identity is
    # authoritative; probing that host PID with kill would reject a live owner.
    [ "$(process_start_time "$reader_pid")" = "$reader_stamp" ]
}

reader_same_boot() {
    [ -r "$1/boot.id" ] || return 1
    IFS= read -r reader_boot <"$1/boot.id" || return 1
    IFS= read -r reader_current_boot </proc/sys/kernel/random/boot_id || return 1
    [ -n "$reader_current_boot" ] && [ "$reader_boot" = "$reader_current_boot" ]
}

reader_lease_alive() {
    reader_owns_lock "$1" && reader_same_boot "$1" && reader_process_matches "$1/owner" &&
        [ ! -e "$1/done" ] && [ ! -e "$1/exit" ] && [ ! -e "$1/recovery.requested" ]
}

# Managed guest commands keep their lease, deadline and execution-time init
# identity together. Recovery adapters and generic diagnostics do not use this.
reader_android() {
    reader_command_timeout=${1:-}
    case "$reader_command_timeout" in 5|20|120) ;; *) return 1 ;; esac
    [ "$#" -gt 1 ] || return 1
    shift
    reader_lease_alive "$READER" || return 1
    busybox timeout "$reader_command_timeout" "$SCRIPT_DIR/android-shell.sh" \
        --expect-init "$FRAMEWORK/init.identity" -- "$@"
}

reader_state() {
    printf '%s\n' "$2" >"$1/state.tmp"
    mv "$1/state.tmp" "$1/state"
    android_phase "$1" "$2"
}

reader_stop_worker() {
    reader_same_boot "$READER" || return 0
    [ -f "$1" ] || return 0
    reader_process_matches "$1" || return 0
    # Workers are launched with setsid. A process-group signal is permitted
    # only while the recorded leader/starttime and actual pgrp all match.
    reader_group=$(awk '{sub(/^.*\) /, ""); print $3}' "/proc/$reader_pid/stat")
    if [ "$reader_group" = "$reader_pid" ]; then
        kill -TERM "-$reader_pid" 2>/dev/null || true
    else
        kill -TERM "$reader_pid" 2>/dev/null || true
    fi
}

# Kernel locks disappear when their owner dies, unlike stale mkdir locks.
reader_flock() { busybox flock "$@"; }
reader_lock_control() { exec 9>"$READER/control.lock"; reader_flock -n 9; }
reader_unlock_control() { reader_flock -u 9; exec 9>&-; }

# Recovery adapters are replaced by the unprivileged Linux regression.
reader_layer_path() {
    reader_layer_id=${1#"/var/local/android-$2."}
    [ "$reader_layer_id" != "$1" ] && [ "${#reader_layer_id}" = 6 ] || return 1
    case "$reader_layer_id" in *[!A-Za-z0-9]*) return 1 ;; esac
}
reader_layer_done() { [ -e "$1/done" ]; }
reader_release_native() {
    [ -e "$READER/native.retained" ] || return 0
    [ -r "$READER/foreground.session" ] || return 1
    reader_native_fg=$(cat "$READER/foreground.session") || return 1
    reader_layer_path "$reader_native_fg" foreground || return 1
    reader_layer_done "$reader_native_fg" || return 1
    touch "$READER/native.release" || return 1
    read -r reader_native_now reader_native_rest </proc/uptime || return 1
    reader_native_end=$(( ${reader_native_now%%.*} + 10 ))
    while reader_process_matches "$READER/native.shell"; do
        read -r reader_native_now reader_native_rest </proc/uptime || return 1
        [ "${reader_native_now%%.*}" -lt "$reader_native_end" ] || return 1
        busybox usleep 50000 2>/dev/null || sleep 1
    done
}
reader_recover_foreground() { "$SCRIPT_DIR/android-foreground-recover.sh" "$A" "$1"; }
reader_recover_framework() { "$SCRIPT_DIR/android-framework-recover.sh" "$A" "$1"; }
reader_restore_power() { lipc-set-prop com.lab126.powerd preventScreenSaver "$(cat "$1/power.original")"; }
reader_return_home() {
    # A restarted native UI does not draw home by itself (observed on PW5), and
    # appmgrd returns 0 while dropping start requests until frameworkStarted=1.
    # This applies even if Android never reached the foreground.
    reader_home_restarted=0
    if [ -r "$READER/framework.session" ] &&
            [ -s "$(cat "$READER/framework.session")/kindle-ui.stopped" ]; then
        reader_home_restarted=1
    else
        [ -e "$READER/foreground.active" ] || return 0
    fi
    # Returning while asleep must not wake the device or replace its screensaver.
    [ "$(lipc-get-prop com.lab126.powerd state)" = active ] || return 0
    if [ "$reader_home_restarted" = 1 ]; then
        reader_home_tries=45
        while :; do
            [ "$(lipc-get-prop com.lab126.powerd state)" = active ] || return 0
            if [ "$(busybox timeout 5 lipc-get-prop com.lab126.kaf frameworkStarted 2>/dev/null)" = 1 ] &&
                    busybox timeout 5 lipc-set-prop com.lab126.appmgrd start app://com.lab126.booklet.home; then
                return 0
            fi
            reader_home_tries=$((reader_home_tries - 1))
            [ "$reader_home_tries" -gt 0 ] || return 1
            sleep 2
        done
    fi
    busybox timeout 5 lipc-set-prop com.lab126.appmgrd start app://com.lab126.booklet.home
}
reader_start_busy() { [ -d "$RUN/lock" ]; }

reader_recover() {
    reader_valid_session "$READER" || return 1
    [ ! -e "$READER/done" ] || return 0
    reader_owns_lock "$READER" || return 1
    reader_lock_control || return 1
    touch "$READER/recovery.requested"
    if ! reader_same_boot "$READER"; then
        # Kernel state from a previous boot is already gone. Retire only its
        # matching metadata; never replay old PIDs, pixels or power settings.
        for reader_layer in foreground framework; do
            if [ -r "$READER/$reader_layer.session" ]; then
                reader_old=$(cat "$READER/$reader_layer.session")
                reader_layer_path "$reader_old" "$reader_layer" || { reader_unlock_control; return 1; }
                if [ "$(cat "$RUN/$reader_layer.lock/session" 2>/dev/null)" = "$reader_old" ]; then
                    rm "$RUN/$reader_layer.lock/session"
                    rmdir "$RUN/$reader_layer.lock" || { reader_unlock_control; return 1; }
                fi
            fi
        done
        touch "$READER/recovered_after_reboot"
        reader_state "$READER" stopped
        touch "$READER/done"
        rm "$RUN/reader.lock/session"
        rmdir "$RUN/reader.lock"
        reader_unlock_control
        return 0
    fi
    reader_state "$READER" restoring
    reader_stop_worker "$READER/boot.owner"
    reader_stop_worker "$READER/power.owner"
    # A delayed namespace child sees recovery.requested in android-ns.sh and
    # must exit before mounting/execing init. Wait for an in-progress start.
    reader_wait=0
    while reader_start_busy; do
        reader_wait=$((reader_wait+1))
        if [ "$reader_wait" -ge 25 ]; then reader_unlock_control; return 1; fi
        sleep 1
    done
    reader_failed=0
    if [ -r "$READER/foreground.session" ]; then
        reader_fg=$(cat "$READER/foreground.session")
        reader_layer_path "$reader_fg" foreground || { reader_unlock_control; return 1; }
        if ! reader_recover_foreground "$reader_fg" || ! reader_layer_done "$reader_fg"; then reader_failed=1; fi
    fi
    # Never release the framework before foreground ownership is restored.
    if [ "$reader_failed" = 0 ] && [ -r "$READER/framework.session" ]; then
        reader_fw=$(cat "$READER/framework.session")
        reader_layer_path "$reader_fw" framework || { reader_unlock_control; return 1; }
        if ! reader_recover_framework "$reader_fw" || ! reader_layer_done "$reader_fw"; then reader_failed=1; fi
    fi
    if [ "$reader_failed" = 0 ] && [ -f "$READER/power.original" ]; then
        reader_restore_power "$READER" || reader_failed=1
    fi
    if [ "$reader_failed" = 0 ]; then reader_release_native || reader_failed=1; fi
    if [ "$reader_failed" = 0 ]; then reader_return_home || reader_failed=1; fi
    if [ "$reader_failed" != 0 ]; then reader_unlock_control; return 1; fi
    reader_state "$READER" stopped
    touch "$READER/done"
    rm "$RUN/reader.lock/session"
    rmdir "$RUN/reader.lock"
    reader_unlock_control
}
