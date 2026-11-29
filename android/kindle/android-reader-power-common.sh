#!/bin/sh
# Host powerd owns the physical key and suspend. Android owns only its virtual display.
reader_power_android() {
    reader_android 5 "$@"
}
reader_power_wait() {
    power_elapsed=0
    while [ "$power_elapsed" -lt 50 ]; do
        power_value=$(reader_power_android /system/bin/getprop "$1") || return 1
        [ "$power_value" != "$2" ] || return 0
        if busybox usleep 100000 2>/dev/null; then power_elapsed=$((power_elapsed+1))
        else sleep 1; power_elapsed=$((power_elapsed+10))
        fi
    done
    return 1
}
reader_native_activity() { lipc-set-prop com.lab126.powerd touchScreenSaverTimeout 1; }
reader_power_phase() {
    read -r power_uptime power_idle </proc/uptime
    printf '%s\t%s\n' "$power_uptime" "$1" >>"$READER/power-phases.tsv"
}
reader_native_sleep() {
    power_fg=$(cat "$READER/foreground.session") || return 1
    reader_layer_path "$power_fg" foreground || return 1
    host_ui_resume "$power_fg"
}
reader_native_wake() {
    power_fg=$(cat "$READER/foreground.session") || return 1
    reader_layer_path "$power_fg" foreground || return 1
    host_ui_repause "$power_fg"
}

reader_power_sleep() {
    reader_lease_alive "$READER" || return 1
    # Sleeping during startup cancels it; the native UI can sleep normally.
    if [ ! -e "$READER/reading" ]; then
        echo startup-sleep >"$READER/exit.reason"
        touch "$READER/exit"
        return 0
    fi
    touch "$READER/asleep"
    reader_power_phase sleep.begin
    if [ "${KEEP_VIRTUAL_AWAKE:-0}" = 1 ]; then
        # The physical panel can sleep without pausing/restarting the reader
        # activity. Its independent filter must first block all real touch.
        reader_power_android /system/bin/setprop sys.kindle.panel_sleep 1 || return 1
        reader_power_wait sys.kindle.controls_panel blocked || return 1
        reader_power_phase input.blocked
    fi
    reader_power_android /system/bin/setprop sys.kindle.display 0 || return 1
    reader_power_android /system/bin/setprop sys.kindle.display_idle 0 || return 1
    reader_power_android /system/bin/setprop sys.kindle.headless 1 || return 1
    reader_power_android /system/bin/service call SurfaceFlinger 1004 >/dev/null || return 1
    reader_power_wait sys.kindle.display_idle 1 || return 1
    reader_power_phase driver.idle
    if [ "${KEEP_VIRTUAL_AWAKE:-0}" != 1 ]; then
        reader_power_android /system/bin/setprop sys.kindle.host_sleep 1 || return 1
    fi
    # Native screensaver clients need Xorg/WM running to draw. Android keeps
    # exclusive touch and cannot post while the host owns the sleeping panel.
    reader_native_sleep || return 1
    reader_power_phase sleep.ready
    echo native-sleep >>"$READER/power.journal"
}

reader_power_wake() {
    reader_lease_alive "$READER" || return 1
    [ -e "$READER/asleep" ] || return 0
    reader_power_phase wake.begin
    # Do not give native home the whole guest wake/acknowledgement interval
    # to draw. The native screensaver is already visible at this point.
    reader_native_wake || return 1
    reader_power_phase native.paused
    if [ "${KEEP_VIRTUAL_AWAKE:-0}" != 1 ]; then
        reader_power_android /system/bin/setprop sys.kindle.host_sleep 0 || return 1
    fi
    reader_power_wait sys.kindle.controls_power awake || return 1
    reader_power_phase guest.ready
    # Native screensaver drawing invalidates the HAL's previous pixel shadow.
    # Force exactly one complete frame even when the book pixels are unchanged.
    reader_power_android /system/bin/setprop sys.kindle.force_full 1 || return 1
    reader_power_android /system/bin/setprop sys.kindle.display 1 || return 1
    reader_power_android /system/bin/setprop sys.kindle.headless 0 || return 1
    reader_power_android /system/bin/service call SurfaceFlinger 1004 >/dev/null || return 1
    reader_power_phase frame.requested
    if [ "${KEEP_VIRTUAL_AWAKE:-0}" = 1 ]; then
        # The HAL clears this only after a successful forced physical post.
        # Do not route touches into a still-hidden or failed wake frame.
        reader_power_wait sys.kindle.force_full 0 || return 1
        reader_power_phase frame.submitted
        reader_power_android /system/bin/setprop sys.kindle.panel_sleep 0 || return 1
        reader_power_wait sys.kindle.controls_panel active || return 1
        reader_power_phase input.active
    fi
    rm "$READER/asleep"
    reader_native_activity || true
    reader_power_phase wake.ready
    echo native-wake >>"$READER/power.journal"
}
