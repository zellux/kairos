#!/bin/sh
# Host-wide memory settings held for one framework session. Source after
# android-memory-budget.sh. Every change is journaled in the session
# directory before it is made; android-framework-recover.sh undoes it, so
# owner death and retried recovery restore the original host state.

# Linux 4.9 sysctl files end after the first byte when ash reads them one
# byte at a time, so `read` sees EOF without a newline and fails. Use cat.
host_overcommit_read() { host_vm_value=$(cat /proc/sys/vm/overcommit_memory); }
host_overcommit_write() { printf '%s\n' "$1" >/proc/sys/vm/overcommit_memory; }

# Linux 4.9 heuristic overcommit (mode 0) counts only free memory, file cache
# minus shmem and free swap as available. ART's memfd-backed heaps are shmem,
# so once zram fills, 64 MiB private mappings (heaps, JIT cache, zygote fork)
# are refused even though the cgroup limit still has room.
host_overcommit_mode() {
    case "${ANDROID_HOST_OVERCOMMIT:-auto}" in
        auto) if android_memory_is_lowram; then echo always; else echo keep; fi ;;
        always|keep) echo "${ANDROID_HOST_OVERCOMMIT}" ;;
        *) echo 'ANDROID_HOST_OVERCOMMIT must be auto, always or keep' >&2; return 1 ;;
    esac
}

host_overcommit_apply() {
    host_mode=$(host_overcommit_mode) || return 1
    [ "$host_mode" = always ] || return 0
    host_overcommit_read || return 1
    case "$host_vm_value" in 0|2) ;; 1) return 0 ;; *) return 1 ;; esac
    printf '%s\n' "$host_vm_value" >"$1/overcommit.tmp" || return 1
    mv "$1/overcommit.tmp" "$1/overcommit.original" || return 1
    host_overcommit_write 1
}

host_overcommit_restore() {
    [ -f "$1/overcommit.original" ] || return 0
    [ ! -e "$1/overcommit.restored" ] || return 0
    IFS= read -r host_vm_original <"$1/overcommit.original" || return 1
    case "$host_vm_original" in 0|2) ;; *) return 1 ;; esac
    host_overcommit_write "$host_vm_original" || return 1
    touch "$1/overcommit.restored"
}

host_swappiness_read() { host_swappiness_value=$(cat /proc/sys/vm/swappiness); }
host_swappiness_write() { printf '%s\n' "$1" >/proc/sys/vm/swappiness; }

host_swappiness_valid() {
    case "$1" in
        ''|*[!0-9]*) return 1 ;;
    esac
    [ "$1" -ge 0 ] && [ "$1" -le 100 ]
}

# Low-RAM Kindles back swap with compressed in-RAM zram rather than flash.
# Raising vm.swappiness to 100 during a low-RAM session lets cold anonymous
# pages compress into zram before hot APK/OAT/font file cache is evicted.
host_swappiness_target() {
    case "${ANDROID_HOST_SWAPPINESS:-auto}" in
        auto) if android_memory_is_lowram; then echo 100; else echo keep; fi ;;
        keep) echo keep ;;
        *)
            if host_swappiness_valid "${ANDROID_HOST_SWAPPINESS}"; then
                printf '%s\n' "${ANDROID_HOST_SWAPPINESS}"
            else
                echo 'ANDROID_HOST_SWAPPINESS must be auto, keep, or an integer 0..100' >&2
                return 1
            fi ;;
    esac
}

host_swappiness_apply() {
    host_swappiness_goal=$(host_swappiness_target) || return 1
    [ "$host_swappiness_goal" != keep ] || return 0
    host_swappiness_read || return 1
    host_swappiness_valid "$host_swappiness_value" || return 1
    [ "$host_swappiness_value" != "$host_swappiness_goal" ] || return 0
    printf '%s\n' "$host_swappiness_value" >"$1/swappiness.tmp" || return 1
    mv "$1/swappiness.tmp" "$1/swappiness.original" || return 1
    host_swappiness_write "$host_swappiness_goal"
}

host_swappiness_restore() {
    [ -f "$1/swappiness.original" ] || return 0
    [ ! -e "$1/swappiness.restored" ] || return 0
    IFS= read -r host_swappiness_original <"$1/swappiness.original" || return 1
    host_swappiness_valid "$host_swappiness_original" || return 1
    host_swappiness_write "$host_swappiness_original" || return 1
    touch "$1/swappiness.restored"
}

host_initctl() { busybox timeout 60 initctl "$@"; }

# KINDLE_UI=stop stops the native Java framework (cvm) and the home/library
# application while Android runs. When started outside the Library (no
# sh_integration_launcher inside appmgrd's process group), appmgrd is stopped
# first so it does not treat stopping KPPMainApp as a foreground crash and show
# an Application Error dialog. Xorg and awesome stay up for the foreground
# layer, which pauses them separately.
HOST_KINDLE_UI_STOP_JOBS='appmgrd kppmainapp framework'
HOST_KINDLE_UI_STOP_KEEP_APPMGRD_JOBS='kppmainapp framework'
HOST_KINDLE_UI_ALLOWED_JOBS='appmgrd kppmainapp framework'
HOST_KINDLE_UI_RESTORE_JOBS='appmgrd framework kppmainapp'

# Minimal com.lab126.kaf stand-in while the native framework is stopped.
# powerd queries com.lab126.kaf:frameworkStarted on power-button presses and
# ignores the button as a splash screen when the service is absent.
HOST_KAF_STANDIN_LUA=${HOST_KAF_STANDIN_LUA:-/usr/bin/lua}
HOST_KAF_STANDIN_LUA_CODE='require("liblipclua")
local handle, err_num, err_msg = lipc.init("com.lab126.kaf")
if not handle then
    io.stderr:write("kaf stand-in lipc.init failed: " .. tostring(err_num) .. " " .. tostring(err_msg) .. "\n")
    os.exit(1)
end
local prop = handle:register_int_property("frameworkStarted", "r")
if not prop then
    io.stderr:write("kaf stand-in register_int_property failed\n")
    os.exit(1)
end
prop.value = 1
while true do
    lipc.run_event_loop(60000)
end'

host_kaf_standin_executable() {
    readlink -f "$HOST_KAF_STANDIN_LUA" 2>/dev/null || printf '%s\n' "$HOST_KAF_STANDIN_LUA"
}
host_kaf_standin_start_time() { process_start_time "$1"; }
host_kaf_standin_exe() { readlink "/proc/$1/exe" 2>/dev/null; }
host_kaf_standin_signal() { kill "$1" "$2" 2>/dev/null; }
host_kaf_standin_ready() {
    [ "$(busybox timeout 2 lipc-get-prop com.lab126.kaf frameworkStarted 2>/dev/null)" = 1 ]
}
host_kaf_standin_wait_tick() {
    if busybox usleep 100000 2>/dev/null; then kaf_wait_increment=1
    else sleep 1; kaf_wait_increment=10
    fi
}
host_kaf_standin_launch() {
    [ -x "$HOST_KAF_STANDIN_LUA" ] || return 1
    setsid "$HOST_KAF_STANDIN_LUA" -e "$HOST_KAF_STANDIN_LUA_CODE" \
        >"$1/kaf-standin.log" 2>&1 </dev/null &
    kaf_pid=$!
}

host_kaf_standin_parse() {
    [ -r "$1/kaf-standin.identity" ] || return 1
    read -r kaf_pid kaf_stamp kaf_extra <"$1/kaf-standin.identity" || return 1
    [ -z "$kaf_extra" ] || return 1
    case "$kaf_pid:$kaf_stamp" in *[!0-9:]*|:*|*:) return 1 ;; esac
    [ "$kaf_pid" -gt 1 ]
}

host_kaf_standin_matches() {
    host_kaf_standin_parse "$1" || return 1
    [ "$(host_kaf_standin_start_time "$kaf_pid")" = "$kaf_stamp" ] || return 1
    [ "$(host_kaf_standin_exe "$kaf_pid")" = "$(host_kaf_standin_executable)" ]
}

host_kaf_standin_start() {
    [ ! -e "$1/kaf-standin.identity" ] || return 1
    kaf_pid=
    if ! host_kaf_standin_launch "$1"; then
        return 0
    fi
    kaf_stamp=$(host_kaf_standin_start_time "$kaf_pid" 2>/dev/null || true)
    case "$kaf_pid:$kaf_stamp" in *[!0-9:]*|:*|*:) return 0 ;; esac
    [ "$kaf_pid" -gt 1 ] || return 0
    printf '%s %s\n' "$kaf_pid" "$kaf_stamp" >"$1/kaf-standin.identity.tmp" || return 1
    mv "$1/kaf-standin.identity.tmp" "$1/kaf-standin.identity" || return 1
    kaf_wait=0
    while [ "$kaf_wait" -lt 50 ]; do
        [ "$(host_kaf_standin_start_time "$kaf_pid" 2>/dev/null || true)" = "$kaf_stamp" ] || break
        if host_kaf_standin_matches "$1" && host_kaf_standin_ready; then
            touch "$1/kaf-standin.ready"
            return 0
        fi
        host_kaf_standin_wait_tick
        kaf_wait=$((kaf_wait + kaf_wait_increment))
    done
    echo 'kaf stand-in did not become ready; stopping it' >>"$1/kaf-standin.log"
    host_kaf_standin_stop "$1"
}

host_kaf_standin_stop() {
    [ -f "$1/kaf-standin.identity" ] || return 0
    [ ! -e "$1/kaf-standin.stopped" ] || return 0
    host_kaf_standin_parse "$1" || return 1
    if host_kaf_standin_matches "$1"; then
        host_kaf_standin_signal -TERM "$kaf_pid" || true
        kaf_wait=0
        while [ "$kaf_wait" -lt 50 ] && host_kaf_standin_matches "$1"; do
            host_kaf_standin_wait_tick
            kaf_wait=$((kaf_wait + kaf_wait_increment))
        done
        if host_kaf_standin_matches "$1"; then
            host_kaf_standin_signal -KILL "$kaf_pid" || true
            kaf_wait=0
            while [ "$kaf_wait" -lt 20 ] && host_kaf_standin_matches "$1"; do
                host_kaf_standin_wait_tick
                kaf_wait=$((kaf_wait + kaf_wait_increment))
            done
        fi
        if host_kaf_standin_matches "$1"; then
            return 1
        fi
    fi
    touch "$1/kaf-standin.stopped"
}

host_kindle_ui_mode() {
    case "${KINDLE_UI:-auto}" in
        auto) if android_memory_is_lowram; then echo stop; else echo fallback; fi ;;
        stop|fallback|keep) echo "$KINDLE_UI" ;;
        *) echo 'KINDLE_UI must be auto, stop, fallback or keep' >&2; return 1 ;;
    esac
}

host_job_running() {
    case "$(host_initctl status "$1" 2>/dev/null)" in
        *start/running*) return 0 ;;
    esac
    return 1
}

host_kindle_ui_stop() {
    host_session=$1
    shift
    host_force=0
    host_stop_jobs=$HOST_KINDLE_UI_STOP_JOBS
    for host_arg in "$@"; do
        case "$host_arg" in
            keep-appmgrd) host_stop_jobs=$HOST_KINDLE_UI_STOP_KEEP_APPMGRD_JOBS ;;
            force) host_force=1 ;;
            *) echo "Unknown host_kindle_ui_stop option: $host_arg" >&2; return 1 ;;
        esac
    done
    host_mode=$(host_kindle_ui_mode) || return 1
    if [ "$host_mode" != stop ]; then
        [ "$host_force" = 1 ] && [ "$host_mode" = fallback ] || return 0
    fi
    [ ! -e "$host_session/kindle-ui.stopped" ] || return 1
    : >"$host_session/kindle-ui.stopped" || return 1
    for host_job in $host_stop_jobs; do
        host_job_running "$host_job" || continue
        # Journal before stopping, so a failure mid-stop is still restarted.
        printf '%s\n' "$host_job" >>"$host_session/kindle-ui.stopped" || return 1
        if ! host_initctl stop "$host_job" >/dev/null && host_job_running "$host_job"; then
            return 1
        fi
    done
    if grep -qx framework "$host_session/kindle-ui.stopped" && ! host_job_running framework; then
        host_kaf_standin_start "$host_session" || return 1
    fi
    return 0
}

host_kindle_ui_restore() {
    # Always release the com.lab126.kaf stand-in before restarting framework so
    # cvm can reclaim the D-Bus name and frameworkStarted reflects the real UI.
    host_kaf_standin_stop "$1" || return 1
    [ -f "$1/kindle-ui.stopped" ] || return 0
    [ ! -e "$1/kindle-ui.restored" ] || return 0
    host_ui_failed=0
    host_stopped_jobs=' '
    while IFS= read -r host_job; do
        case " $HOST_KINDLE_UI_ALLOWED_JOBS " in *" $host_job "*) ;; *) return 1 ;; esac
        host_stopped_jobs="$host_stopped_jobs$host_job "
    done <"$1/kindle-ui.stopped"
    # Restore in canonical startup order: appmgrd before framework, and
    # framework before the home application. Attempt every job even if one
    # fails; recovery retries the remainder.
    for host_job in $HOST_KINDLE_UI_RESTORE_JOBS; do
        case "$host_stopped_jobs" in *" $host_job "*) ;; *) continue ;; esac
        host_job_running "$host_job" && continue
        host_initctl start "$host_job" >/dev/null || host_job_running "$host_job" || host_ui_failed=1
    done
    [ "$host_ui_failed" = 0 ] || return 1
    touch "$1/kindle-ui.restored"
}

host_kindle_ui_stopped() { [ -s "$1/kindle-ui.stopped" ]; }
