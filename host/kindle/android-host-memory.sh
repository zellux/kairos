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
    return 0
}

host_kindle_ui_restore() {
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
