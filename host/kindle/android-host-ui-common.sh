#!/bin/sh
# Native Kindle UI ownership. Does not manage KOReader or restart framework jobs.
host_ui_executable() {
    case "$1" in server) echo /usr/bin/Xorg ;; wm) echo /usr/bin/awesome ;; *) return 1 ;; esac
}

host_ui_state() {
    [ -r "/proc/$1/status" ] || return 1
    while read -r key value rest; do
        if [ "$key" = State: ]; then printf '%s\n' "$value"; return 0; fi
    done <"/proc/$1/status"
    return 1
}

host_ui_matches() {
    [ -r "$ui_dir/$1.identity" ] || return 1
    read -r ui_pid ui_stamp ui_extra <"$ui_dir/$1.identity" || return 1
    [ -z "$ui_extra" ] || return 1
    case "$ui_pid:$ui_stamp" in *[!0-9:]*|:*|*:) return 1 ;; esac
    [ "$ui_pid" -gt 1 ] || return 1
    [ "$(process_start_time "$ui_pid")" = "$ui_stamp" ] || return 1
    [ "$(readlink "/proc/$ui_pid/exe")" = "$(host_ui_executable "$1")" ]
}

host_ui_signal() { kill "$1" "$2"; }

host_ui_wait_tick() {
    # Units are 50 ms. Retain the old deadline if this firmware lacks usleep.
    if busybox usleep 50000 2>/dev/null; then ui_wait_increment=1
    else sleep 1; ui_wait_increment=20
    fi
}

host_ui_check() {
    if pidof reader.lua >/dev/null 2>&1; then
        echo 'Exit KOReader normally and return to the Kindle home screen first.' >&2
        return 1
    fi
    ui_server=$(pidof Xorg) || return 1
    ui_wm=$(pidof awesome) || return 1
    for ui_role in server wm; do
        case "$ui_role" in server) ui_candidate=$ui_server ;; wm) ui_candidate=$ui_wm ;; esac
        case "$ui_candidate" in ''|*[!0-9]*) echo 'Expected exactly one native UI process per role.' >&2; return 1 ;; esac
        [ "$ui_candidate" -gt 1 ] || return 1
        [ "$(readlink "/proc/$ui_candidate/exe")" = "$(host_ui_executable "$ui_role")" ] || return 1
        case "$(host_ui_state "$ui_candidate")" in R|S) ;; *) echo 'Native UI must already be running.' >&2; return 1 ;; esac
    done
    [ "$ui_server" != "$ui_wm" ]
}

host_ui_prepare() {
    host_ui_check || return 1
    ui_dir=$1/host-ui
    mkdir "$ui_dir" || return 1
    chmod 0700 "$ui_dir"
    for ui_role in server wm; do
        case "$ui_role" in server) ui_candidate=$ui_server ;; wm) ui_candidate=$ui_wm ;; esac
        ui_time=$(process_start_time "$ui_candidate") || return 1
        printf '%s %s\n' "$ui_candidate" "$ui_time" >"$ui_dir/$ui_role.identity"
        host_ui_matches "$ui_role" || return 1
        case "$(host_ui_state "$ui_pid")" in R|S) ;; *) return 1 ;; esac
    done
    touch "$ui_dir/ready"
}

host_ui_pause() {
    ui_dir=$1/host-ui
    [ -e "$ui_dir/ready" ] && [ ! -e "$ui_dir/restored" ] || return 1
    host_ui_check || return 1
    # Journal before signalling, including death between STOP and acknowledgement.
    touch "$ui_dir/pause-attempted"
    for ui_role in wm server; do
        host_ui_matches "$ui_role" || return 1
        case "$(host_ui_state "$ui_pid")" in R|S) ;; *) return 1 ;; esac
        touch "$ui_dir/$ui_role.pause-intent"
        host_ui_signal -STOP "$ui_pid" || return 1
        ui_wait=0
        while [ "$ui_wait" -lt 60 ]; do
            host_ui_matches "$ui_role" || return 1
            [ "$(host_ui_state "$ui_pid")" != T ] || break
            host_ui_wait_tick
            ui_wait=$((ui_wait+ui_wait_increment))
        done
        [ "$ui_wait" -lt 60 ] || return 1
    done
    touch "$ui_dir/paused"
}

host_ui_resume() {
    ui_dir=$1/host-ui
    [ -d "$ui_dir" ] || return 0
    ui_failed=0
    # Resume server first; attempt both roles even if one fails. Reject stale PIDs.
    for ui_role in server wm; do
        [ -e "$ui_dir/$ui_role.pause-intent" ] || continue
        [ ! -e "$ui_dir/$ui_role.released" ] || continue
        if host_ui_matches "$ui_role" && host_ui_signal -CONT "$ui_pid"; then
            ui_wait=0
            while [ "$ui_wait" -lt 60 ] && host_ui_matches "$ui_role"; do
                case "$(host_ui_state "$ui_pid")" in
                    R|S) break ;;
                esac
                host_ui_wait_tick
                ui_wait=$((ui_wait+ui_wait_increment))
            done
            if [ "$ui_wait" -lt 60 ] && host_ui_matches "$ui_role"; then
                case "$(host_ui_state "$ui_pid")" in
                    R|S) touch "$ui_dir/$ui_role.released"; continue ;;
                esac
            fi
        fi
        ui_failed=1
    done
    [ "$ui_failed" = 0 ] || return 1
    touch "$ui_dir/restored"
}

host_ui_refresh() {
    ui_dir=$1/host-ui
    [ -e "$ui_dir/restored" ] || return 1
    host_ui_matches server && host_ui_matches wm || return 1
    # Ask native clients to redraw, rather than copy an old screenshot.
    DISPLAY=:0 busybox timeout 5 /usr/bin/xrefresh
}

# The same owned native processes draw the screensaver between reader frames.
# Clear completion markers before a new pause so recovery covers every signal.
host_ui_repause() {
    ui_dir=$1/host-ui
    [ -e "$ui_dir/restored" ] || return 1
    host_ui_check || return 1
    host_ui_matches server && host_ui_matches wm || return 1
    rm -f "$ui_dir/restored" "$ui_dir/paused" "$ui_dir/server.released" "$ui_dir/wm.released"
    host_ui_pause "$1"
}
