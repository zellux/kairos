#!/bin/sh
# Foreground session recovery (docs/foreground-session.md). Source after
# android-common.sh and android-host-ui-common.sh with SCRIPT_DIR and SESSION
# set. Undo only journaled steps, in a fixed order, and stay retryable.
FG_FB=${KINDLE_FB:-/dev/fb0}
FG_FBINK=${KINDLE_FBINK:-/mnt/us/libkh/bin/fbink}
fb_geometry
FG_FB_STRIDE=$FB_STRIDE
FG_FB_HEIGHT=$FB_HEIGHT
FG_FB_BYTES=$FB_BYTES

fg_log() { printf '%s\n' "$1" >>"$SESSION/journal"; }

# Adapters replaced by the offline regression.
fg_android() { busybox timeout 5 "$SCRIPT_DIR/android-shell.sh" "$@"; }
fg_stop_android() { "$SCRIPT_DIR/android-stop.sh"; }
fg_reset_display() { busybox timeout 2 "$SCRIPT_DIR/android-shell.sh" /system/bin/wm overscan reset; }
fg_restore_pixels() {
    [ "$(busybox stat -c %s "$SESSION/original.bgra")" = "$FG_FB_BYTES" ] || return 1
    busybox dd if="$SESSION/original.bgra" of="$FG_FB" bs="$FG_FB_STRIDE" count="$FG_FB_HEIGHT" conv=notrunc 2>/dev/null || return 1
    busybox timeout 6 "$FG_FBINK" -q -w -W GC16 -s
}
# Best effort, once: Android's own logs are lost when it is stopped.
fg_capture_diagnostics() {
    [ ! -e "$SESSION/logcat.txt" ] || return 0
    if [ -f "$SESSION/reader.session" ]; then
        busybox timeout 1 "$SCRIPT_DIR/android-shell.sh" /system/bin/logcat -d -t 300 -v threadtime \
            >"$SESSION/logcat.txt" 2>&1 || true
        return 0
    fi
    busybox timeout 8 "$SCRIPT_DIR/android-shell.sh" /system/bin/logcat -d -v threadtime \
        >"$SESSION/logcat.txt" 2>&1 || true
    busybox timeout 8 "$SCRIPT_DIR/android-shell.sh" /system/bin/dumpsys input \
        >"$SESSION/dumpsys-input.txt" 2>&1 || true
}
fg_power_restore() {
    lipc-set-prop com.lab126.powerd preventScreenSaver "$(cat "$SESSION/power.original")"
}

fg_owns_lock() {
    [ -r "$RUN/foreground.lock/session" ] && [ "$(cat "$RUN/foreground.lock/session")" = "$SESSION" ]
}

foreground_recover() {
    [ ! -e "$SESSION/done" ] || return 0
    fg_owns_lock || { echo 'foreground recovery refused: session does not own the lock' >&2; return 1; }

    # 1-2. Android must be gone before the host takes the panel and touch back:
    # it may still draw and its EventHub fd holds the input grab.
    if container_process; then
        if ! cmp -s "$SESSION/init.identity" "$RUN/init.identity"; then
            echo 'foreground recovery refused: another container replaced the session' >&2
            return 1
        fi
        fg_capture_diagnostics
        # The production toolbar reserves private Android display space.
        # Reset its persisted inset before stopping the namespace.
        if [ -f "$SESSION/reader.session" ]; then
            fg_reset_display >/dev/null 2>&1 || true
        fi
        if [ -e "$SESSION/display.enabled" ]; then
            fg_android /system/bin/setprop sys.kindle.display 0 >/dev/null 2>&1 || true
            fg_log display-off
        fi
        fg_stop_android || { echo 'foreground recovery: Android did not stop; retry later' >&2; return 1; }
        ! container_process || { echo 'foreground recovery: Android still running; retry later' >&2; return 1; }
        fg_log android-stopped
    fi

    fg_failed=0
    # 3. Pixels first, while the native UI is still paused.
    if [ -f "$SESSION/original.bgra" ]; then
        if [ -f "$SESSION/reader.session" ] && [ -e "$SESSION/host-ui/restored" ]; then
            # A production sleep already handed the panel to native clients.
            # Do not overwrite their screensaver with the old home snapshot.
            ui_dir=$SESSION/host-ui
            if host_ui_matches server && host_ui_matches wm; then
                rm "$SESSION/original.bgra"
                fg_log pixels-native-owned
            else
                fg_failed=1
            fi
        elif fg_restore_pixels; then
            rm "$SESSION/original.bgra"
            fg_log pixels-restored
        else
            echo 'foreground recovery: pixel restore failed' >&2
            fg_failed=1
        fi
    fi
    # 4-5. Even after a pixel failure, give the user a responsive Kindle UI.
    if host_ui_resume "$SESSION"; then
        if [ -e "$SESSION/host-ui/pause-attempted" ]; then
            fg_log ui-resumed
            if host_ui_refresh "$SESSION"; then fg_log ui-refreshed; else fg_failed=1; fi
        fi
    else
        echo 'foreground recovery: native UI resume failed' >&2
        fg_failed=1
    fi
    # 6.
    if [ -f "$SESSION/power.original" ]; then
        if fg_power_restore; then fg_log power-restored; else fg_failed=1; fi
    fi
    [ "$fg_failed" = 0 ] || return 1

    # 7. Only a complete recovery ends the framework's diagnostic hold.
    touch "$SESSION/done"
    if [ -r "$SESSION/framework.session" ]; then
        fg_framework=$(cat "$SESSION/framework.session")
        if [ -r "$RUN/framework.lock/session" ] &&
            [ "$(cat "$RUN/framework.lock/session")" = "$fg_framework" ]; then
            touch "$fg_framework/release"
            fg_log framework-released
        fi
    fi
    rm "$RUN/foreground.lock/session"
    rmdir "$RUN/foreground.lock"
}
