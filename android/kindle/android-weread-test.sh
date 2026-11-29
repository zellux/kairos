#!/bin/sh
# Called only inside the bounded --boot test's lifetime; no host display/input.
set -eu
SCRIPT_DIR=$(CDPATH= cd "$(dirname "$0")" && pwd)
. "$SCRIPT_DIR/android-common.sh"
SESSION=$1
CG=$2
if [ "${ANDROID_TEST_TRACE:-0}" = 1 ]; then
    exec 2>"$SESSION/weread-trace.txt"
    set -x
fi
container_running
cmp -s "$SESSION/init.identity" "$RUN/init.identity"
[ "$(cat "$RUN/framework.lock/session")" = "$SESSION" ]
[ "$(cat "$SESSION/cgroup")" = "$CG" ]
PACKAGE=com.tencent.weread.eink
COMPONENT=$PACKAGE/com.tencent.weread.LauncherActivity
RECLAIM=${ANDROID_TEST_LAUNCHER_RECLAIM:-auto}
case "$RECLAIM" in
    auto) RECLAIM=late; [ ! -f "$A/kindle-launch-probe.jar" ] || RECLAIM=early ;;
    early|late) ;;
    *) exit 1 ;;
esac
[ "$RECLAIM" != early ] || [ -f "$A/kindle-launch-probe.jar" ]
APK_CACHE=${ANDROID_TEST_APK_CACHE:-keep}
case "$APK_CACHE" in keep|inspect|release) ;; *) exit 1 ;; esac
STOP_BOOT_PROBE=${ANDROID_TEST_STOP_BOOT_PROBE:-1}
case "$STOP_BOOT_PROBE" in 0|1) ;; *) exit 1 ;; esac
android() { "$SCRIPT_DIR/android-shell.sh" "$@"; }
snapshot() {
    android /system/bin/dumpsys activity activities >"$SESSION/weread-activities.txt" 2>&1 || true
    android /system/bin/dumpsys window windows >"$SESSION/weread-windows.txt" 2>&1 || true
    if [ "${ANDROID_TEST_CAPTURE:-0}" = 1 ]; then
        "$SCRIPT_DIR/android-headless-capture.sh" "$SESSION/weread-screen.ppm" \
            >"$SESSION/capture.log" 2>&1 || true
    fi
    android_phase "$SESSION" app.snapshot.done || true
}
trap snapshot EXIT
android_phase "$SESSION" app.begin
"$SCRIPT_DIR/android-eink-settings.sh" >"$SESSION/eink-settings.txt" 2>&1
cat "$SESSION/eink-settings.txt"
android_phase "$SESSION" app.settings.ready
android /system/bin/am kill-all
# N's verify-at-runtime defers class verification to class loading. Unlike
# verify-none, it never marks unverified classes as already verified. This
# avoids keeping the entire 13-DEX verifier working set live at installation.
android /system/bin/setprop pm.dexopt.install verify-at-runtime
android_phase "$SESSION" app.apk.begin
installed=$(android /system/bin/pm path "$PACKAGE" | busybox sed -n 's/^package://p')
if [ -n "$installed" ] && android /system/bin/cmp -s /data/local/tmp/package-under-test.apk "$installed"; then
    echo 'Success (identical installed APK retained)' >"$SESSION/apk-install.txt"
elif ! busybox timeout 120 "$SCRIPT_DIR/android-shell.sh" /system/bin/pm install -r --abi armeabi-v7a \
    /data/local/tmp/package-under-test.apk >"$SESSION/apk-install.txt" 2>&1; then
    cat "$SESSION/apk-install.txt" >&2
    exit 1
else
    installed=$(android /system/bin/pm path "$PACKAGE" | busybox sed -n 's/^package://p')
fi
cat "$SESSION/apk-install.txt"
busybox grep -q '^Success' "$SESSION/apk-install.txt"
android /system/bin/dumpsys package "$PACKAGE" >"$SESSION/weread-package.txt"
busybox grep -E 'versionCode=|versionName=|primaryCpuAbi=|codePath=' "$SESSION/weread-package.txt"
echo WEREAD_EINK_INSTALL_PASS
android_phase "$SESSION" app.apk.ready
if [ "$APK_CACHE" != keep ]; then
    [ -n "$installed" ] && [ -x "$A/kindle-loop-cache" ]
    android /system/bin/sh -c 'cat >/data/local/tmp/kindle_apk_cache; chmod 0700 /data/local/tmp/kindle_apk_cache' <"$A/kindle-loop-cache"
    cp "$CG/memory.stat" "$SESSION/memory.before-apk-cache"
    cat /proc/meminfo >"$SESSION/host.before-apk-cache"
    case "$APK_CACHE" in inspect) cache_arg=--apk-inspect ;; release) cache_arg=--apk-release ;; esac
    android /data/local/tmp/kindle_apk_cache "$cache_arg" /data/local/tmp/package-under-test.apk >"$SESSION/apk-cache.txt"
    android /data/local/tmp/kindle_apk_cache "$cache_arg" "$installed" >>"$SESSION/apk-cache.txt"
    cp "$CG/memory.stat" "$SESSION/memory.after-apk-cache"
    cat /proc/meminfo >"$SESSION/host.after-apk-cache"
    cat "$SESSION/apk-cache.txt"
fi
android_phase "$SESSION" app.cache.ready
# The eng WebView reads this file. Keep software Canvas and skip the GLES2
# driver-info probe rather than advertising unsupported GL capabilities.
android /system/bin/sh -c 'printf "%s\n" "webview --disable-gpu --disable-gpu-compositing --disable-gpu-rasterization --disable-webgl --skip-gpu-data-loading" >/data/local/tmp/webview-command-line; chmod 0644 /data/local/tmp/webview-command-line'
android /system/bin/cat /data/local/tmp/webview-command-line >"$SESSION/webview-command-line.txt"
# A single native holder avoids repeatedly booting a Java VM during app launch.
# The optional host-staged binary allows testing without replacing system.img.
native_helper=/system/bin/kindle_tap_test
if [ -f "$A/kindle-tap-test" ]; then
    android /system/bin/sh -c 'cat >/data/local/tmp/kindle_launch_helper; chmod 0700 /data/local/tmp/kindle_launch_helper' <"$A/kindle-tap-test"
    native_helper=/data/local/tmp/kindle_launch_helper
fi
android /system/bin/setprop sys.kindle.native_awake pending
android /system/bin/sh -c "$native_helper --keep-awake 600 >/data/local/tmp/kindle-awake.log 2>&1 </dev/null &"
arm_wake() {
    wake_wait=0
    while [ "$wake_wait" -lt 15 ]; do
        [ "$(android /system/bin/getprop sys.kindle.native_awake)" != held ] || break
        wake_wait=$((wake_wait+1))
        sleep 1
    done
    [ "$wake_wait" -lt 15 ]
}
arm_wake
probe_state=$(android /system/bin/getprop init.svc.boot-probe)
printf 'before=%s stop_requested=%s\n' "$probe_state" "$STOP_BOOT_PROBE" >"$SESSION/boot-probe-handoff.txt"
if [ "$STOP_BOOT_PROBE" = 1 ] && [ "$probe_state" = running ]; then
    cp "$CG/memory.stat" "$SESSION/memory.before-probe-stop"
    # Storage/unlock passed before this script. The native holder is now
    # active, so the probe's extra 45s Java wake-lock lifetime is redundant.
    android /system/bin/setprop ctl.stop boot-probe
    probe_wait=0
    while [ "$(android /system/bin/getprop init.svc.boot-probe)" != stopped ] && [ "$probe_wait" -lt 5 ]; do
        sleep 1
        probe_wait=$((probe_wait + 1))
    done
    [ "$(android /system/bin/getprop init.svc.boot-probe)" = stopped ]
    cp "$CG/memory.stat" "$SESSION/memory.after-probe-stop"
    android /system/bin/dumpsys power >"$SESSION/power.after-probe-stop"
    grep -q 'mWakefulness=Awake' "$SESSION/power.after-probe-stop"
    grep -q 'KindleLaunchHold' "$SESSION/power.after-probe-stop"
    echo 'stopped=true native_wake_held=true' >>"$SESSION/boot-probe-handoff.txt"
fi
android_phase "$SESSION" app.awake.ready
android /system/bin/wm dismiss-keyguard
android_phase "$SESSION" app.window.ready
cp "$CG/memory.stat" "$SESSION/memory.before-launch"
android_phase "$SESSION" app.launch.begin
if [ -f "$A/kindle-launch-probe.jar" ]; then
    android /system/bin/sh -c 'cat >/data/local/tmp/kindle_launch_probe.jar; chmod 0644 /data/local/tmp/kindle_launch_probe.jar' <"$A/kindle-launch-probe.jar"
    android /system/bin/setprop sys.kindle.launch_probe pending
    android /system/bin/setprop sys.kindle.launcher_reclaim "$RECLAIM"
    android /system/bin/setprop ctl.start reader-launch
    launch_wait=0
    while [ "$launch_wait" -lt 20 ]; do
        [ "$(android /system/bin/getprop sys.kindle.launch_probe)" != pass ] || break
        sleep 1
        launch_wait=$((launch_wait + 1))
    done
    android /system/bin/logcat -d -v brief -s KindleFrameworkProbe:I '*:S' >"$SESSION/weread-start.txt"
    [ "$launch_wait" -lt 20 ]
    busybox grep -q "READER_LAUNCH_REQUEST_PASS reclaim=$RECLAIM " "$SESSION/weread-start.txt"
else
    busybox timeout 15 "$SCRIPT_DIR/android-shell.sh" /system/bin/am start -n "$COMPONENT" \
        >"$SESSION/weread-start.txt" 2>&1
fi
cp "$CG/memory.stat" "$SESSION/memory.after-launch-request"
cat "$SESSION/weread-start.txt"
android_phase "$SESSION" app.launch.requested
# am -W itself times out at about ten seconds on N. Cold class verification
# can take longer, so require the actual first-draw report within our bound.
draw_wait=0
drawn=0
read -r launch_up rest </proc/uptime
draw_deadline=$(( ${launch_up%%.*} + 180 ))
while :; do
    android /system/bin/logcat -d -v brief -s ActivityManager:I '*:S' >"$SESSION/weread-launch-events.txt"
    # A fast splash alone is not a usable shelf/reader window.
    if busybox grep -F "Displayed $PACKAGE/" "$SESSION/weread-launch-events.txt" |
            busybox grep -v -F "Displayed $COMPONENT:"; then drawn=1; break; fi
    read -r launch_up rest </proc/uptime
    [ "${launch_up%%.*}" -lt "$draw_deadline" ] || break
    draw_wait=$((draw_wait+1))
    case "$draw_wait" in 30|60|90|120|150) arm_wake ;; esac
    sleep 1
done
[ "$drawn" = 1 ] || { echo 'WeRead first draw timed out after 180 seconds; see saved diagnostics' >&2; exit 1; }
android_phase "$SESSION" app.content.detected
cp "$CG/memory.stat" "$SESSION/memory.first-draw"
# Until the first app draw, the launcher can still be visible behind the
# starting window. AMS will not reclaim it until it really is background.
if [ "$RECLAIM" = late ]; then
    android /system/bin/am kill --user 0 com.android.launcher >"$SESSION/launcher-reclaim.txt" 2>&1
else
    echo 'launcher already reclaimed by guarded launch probe' >"$SESSION/launcher-reclaim.txt"
fi
arm_wake
app_pid=$(android /system/bin/pidof "$PACKAGE")
sleep 15
[ "$app_pid" = "$(android /system/bin/pidof "$PACKAGE")" ]
android /system/bin/dumpsys activity activities >"$SESSION/weread-activities.txt"
busybox grep "mResumedActivity.*$PACKAGE/" "$SESSION/weread-activities.txt"
android_phase "$SESSION" app.stable.checked
android /system/bin/dumpsys meminfo "$PACKAGE" >"$SESSION/weread-memory.txt"
# Inspect the actual login controls without depending on GLES FBO screenshots.
if busybox timeout 20 "$SCRIPT_DIR/android-shell.sh" /system/bin/sh -c '
    set -e
    rm -f /data/local/tmp/weread-window.xml
    uiautomator dump /data/local/tmp/weread-window.xml
    chmod 0600 /data/local/tmp/weread-window.xml
' >"$SESSION/uiautomator.log" 2>&1; then
    android /system/bin/cat /data/local/tmp/weread-window.xml >"$SESSION/weread-window.xml"
fi
android_phase "$SESSION" app.diagnostics.done
[ "$(android /system/bin/getprop sys.kindle.frames)" = 0 ]
[ "$(busybox awk '$1 == "oom_kill" {print $2}' "$CG/memory.oom_control")" = 0 ]
echo "WEREAD_EINK_ACTIVITY_STABLE_PASS memory_peak=$(cat "$CG/memory.max_usage_in_bytes") memory_limit_hits=$(cat "$CG/memory.failcnt") oom_kills=0 screen_drawn=false"
