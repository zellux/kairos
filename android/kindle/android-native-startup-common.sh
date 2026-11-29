#!/bin/sh
# Native Scriptlet boundary only; never acquire input or signal its launcher.
native_launcher_pid() {
    case "$(readlink "/proc/$1/exe" 2>/dev/null)" in
        /var/local/kmc/kindlehf/bin/sh_integration_launcher|/var/local/kmc/kindlepw2/bin/sh_integration_launcher) return 0 ;;
    esac
    return 1
}
native_find_launcher() {
    native_ancestor=$$
    for native_depth in 1 2 3 4 5 6 7 8 9 10 11 12; do
        if native_launcher_pid "$native_ancestor"; then
            native_pid=$native_ancestor
            native_stamp=$(process_start_time "$native_pid")
            return 0
        fi
        native_ancestor=$(awk '/^PPid:/ {print $2}' "/proc/$native_ancestor/status" 2>/dev/null) || return 1
        case "$native_ancestor" in ''|*[!0-9]*) return 1 ;; esac
        [ "$native_ancestor" -gt 1 ] || return 1
    done
    return 1
}
native_context_valid() {
    case "${KAIROS_NATIVE_PID:-}:${KAIROS_NATIVE_START:-}:${KAIROS_NATIVE_SHELL:-}:${KAIROS_NATIVE_SHELL_START:-}" in
        *[!0-9:]*|:*|*::*) return 1 ;;
    esac
    [ "${KAIROS_NATIVE_PID:-0}" -gt 1 ] && [ "${KAIROS_NATIVE_START:-0}" -gt 0 ] &&
        [ "${KAIROS_NATIVE_SHELL:-0}" = "$1" ] && [ "${KAIROS_NATIVE_SHELL_START:-0}" -gt 0 ] &&
        [ "$(process_start_time "$KAIROS_NATIVE_PID")" = "$KAIROS_NATIVE_START" ] &&
        [ "$(process_start_time "$KAIROS_NATIVE_SHELL")" = "$KAIROS_NATIVE_SHELL_START" ] &&
        native_launcher_pid "$KAIROS_NATIVE_PID"
}
native_register() {
    printf '%s %s\n' "$KAIROS_NATIVE_PID" "$KAIROS_NATIVE_START" >"$1/native.launcher"
    printf '%s %s\n' "$KAIROS_NATIVE_SHELL" "$KAIROS_NATIVE_SHELL_START" >"$1/native.shell"
}
native_identity_syntax() {
    [ -f "$1" ] || return 1
    read -r native_id native_time native_extra <"$1" || return 1
    case "$native_id:$native_time" in *[!0-9:]*|:*|*:) return 1 ;; esac
    [ -z "$native_extra" ] && [ "$native_id" -gt 1 ] && [ "$native_time" -gt 0 ]
}
native_launcher_alive() {
    native_identity_syntax "$1/native.launcher" && reader_process_matches "$1/native.launcher" &&
        native_launcher_pid "$reader_pid"
}
native_handoff_ready() {
    if [ ! -e "$1/native.launcher" ]; then
        [ ! -e "$1/native.shell" ] && [ ! -e "$1/native.handoff" ]
        return $?
    fi
    native_identity_syntax "$1/native.launcher" && native_identity_syntax "$1/native.shell" || return 1
    [ -e "$1/native.handoff" ] || return 1
    if [ -e "$1/native.retained" ]; then
        native_launcher_alive "$1" && reader_process_matches "$1/native.shell"
        return $?
    fi
    # The upstream launcher stops its app and calls xrefresh after the child
    # exits. Wait for both identities to disappear before pausing native Xorg.
    ! reader_process_matches "$1/native.launcher" && ! reader_process_matches "$1/native.shell"
}
native_request_handoff() {
    if [ ! -e "$1/native.launcher" ]; then
        native_handoff_ready "$1"
        return $?
    fi
    native_identity_syntax "$1/native.launcher" && native_identity_syntax "$1/native.shell" || return 1
    reader_lease_alive "$1" || return 1
    touch "$1/native.foreground.ready" || return 1
    read -r native_now native_rest </proc/uptime || return 1
    native_deadline=$(( ${native_now%%.*} + 30 ))
    while ! native_handoff_ready "$1"; do
        reader_lease_alive "$1" || return 1
        # Before release, loss of the real native caller cancels startup.
        if [ ! -e "$1/native.handoff" ] || [ -e "$1/native.retained" ]; then
            native_launcher_alive "$1" || return 1
        fi
        if [ -e "$1/native.retained" ]; then reader_process_matches "$1/native.shell" || return 1; fi
        read -r native_now native_rest </proc/uptime || return 1
        [ "${native_now%%.*}" -lt "$native_deadline" ] || return 1
        busybox usleep 50000 2>/dev/null || sleep 1
    done
    reader_lease_alive "$1"
}
native_wait_for_restore() {
    # An exit request revokes the reading lease before native UI is restored.
    # Keep the Scriptlet alive through that interval so upstream cannot redraw
    # home over Android or block its cleanup in the paused display server.
    while [ ! -e "$1/native.release" ] && [ ! -e "$1/done" ]; do
        if ! reader_owns_lock "$1" || ! reader_process_matches "$1/owner"; then
            touch "$1/exit" || return 1
        fi
        sleep 1
    done
}
native_update_waiting() {
    native_stage=
    if [ -r "$1/stage" ]; then IFS= read -r native_stage <"$1/stage" || return 1; fi
    case "$native_stage" in
        'Preparing applications') native_step=1; native_band=prepare ;;
        'Opening applications') native_step=2; native_band=open ;;
        *) return 0 ;;
    esac
    [ "$native_step" -gt "${native_shown_step:-0}" ] || return 0
    # Only this label/track/node band changes; the logo and page remain intact.
    busybox timeout 10 /mnt/us/libkh/bin/fbink -q -w -W GL16 \
        -g "file=$A/kairos-startup-$native_band.png,x=0,y=760" \
        >>"$1/native-startup.log" 2>&1 || return 1
    native_shown_step=$native_step
    android_phase "$1" "native.progress.$native_band"
}
native_draw_waiting() {
    busybox timeout 10 /mnt/us/libkh/bin/fbink -q -w -W GC16 -i "$A/kairos-startup.png" \
        >"$1/native-startup.log" 2>&1
}
