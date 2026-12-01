#!/bin/sh
# Production bootstrap: readiness checks without diagnostic observation waits.
set -eu
READER=$1
FRAMEWORK=$2
CG=$3
SCRIPT_DIR=$(CDPATH= cd "$(dirname "$0")" && pwd)
. "$SCRIPT_DIR/android-common.sh"
. "$SCRIPT_DIR/android-reader-common.sh"
export A ANDROID_READER_SESSION=$READER
PROFILE=${PROFILE:-weread}
case "$PROFILE" in weread|kairos) ;; *) exit 1 ;; esac
BOOTSTRAP=${ANDROID_READER_BOOTSTRAP:-auto}
case "$BOOTSTRAP" in auto|legacy|integrated) ;; *) exit 1 ;; esac
POLL=${ANDROID_READER_POLL:-fast}
case "$POLL" in legacy|fast) ;; *) exit 1 ;; esac
HOME_MODE=${ANDROID_READER_HOME:-reuse}
case "$HOME_MODE" in explicit|reuse) ;; *) exit 1 ;; esac
BOOT_RANDOM=${ANDROID_READER_BOOT_RANDOM:-0}
FONTS_RANDOM=${ANDROID_READER_FONTS_RANDOM:-0}
RGB565=${ANDROID_READER_RGB565:-1}
APPSLIM=${ANDROID_APPSLIM:-auto}
for experiment in "$BOOT_RANDOM" "$FONTS_RANDOM" "$RGB565"; do
    case "$experiment" in 0|1) ;; *) exit 1 ;; esac
done
case "$APPSLIM" in auto|on|off) ;; *) exit 1 ;; esac
reader_lease_alive "$READER"
progress() {
    printf '%s\n' "$1" >"$READER/stage.tmp"
    mv "$READER/stage.tmp" "$READER/stage"
    android_phase "$READER" "$2"
    if container_running; then android /system/bin/setprop sys.kindle.reader_stage "$1"; fi
}
android() {
    reader_android 20 "$@"
}
wait_prop() {
    key=$1 expected=$2 count=$3
    if [ "$POLL" = fast ]; then
        # One identity-checked entry; the guest loop retains a finite deadline.
        # Owner cancellation terminates this worker's existing process group.
        reader_android 120 /system/bin/sh -c '
            remaining=$(($3 * 5))
            while [ "$remaining" -gt 0 ]; do
                value=$(getprop "$1") || exit 1
                [ "$value" != "$2" ] || exit 0
                remaining=$((remaining - 1))
                [ "$remaining" = 0 ] || sleep 0.2
            done
            echo "reader bootstrap timed out: $1" >&2
            exit 1
        ' sh "$key" "$expected" "$count"
        return $?
    fi
    for n in $(seq 1 "$count"); do
        value=$(android /system/bin/getprop "$key") || return 1
        [ "$value" != "$expected" ] || return 0
        sleep 1
    done
    echo "reader bootstrap timed out: $key" >&2
    return 1
}
check_memory() {
    if grep -q '^oom_kill[[:space:]]' "$CG/memory.oom_control"; then
        [ "$(awk '$1=="oom_kill" {print $2}' "$CG/memory.oom_control")" = 0 ]
    else
        [ "$(awk '$1=="under_oom" {print $2}' "$CG/memory.oom_control")" = 0 ]
    fi
}
printf 'boot_random=%s\nfonts_random=%s\nrgb565=%s\n' "$BOOT_RANDOM" "$FONTS_RANDOM" "$RGB565" >"$READER/reading-experiment-profile.txt"
progress 'Starting Android' container.start
ANDROID_DIRECT_IO=1 ANDROID_DISPLAY=1 ANDROID_PRIVATE_NETWORK=1 ANDROID_STORAGE=1 \
ANDROID_MEMORY_CGROUP="$CG" ANDROID_APK="$APK" "$SCRIPT_DIR/android-start.sh"
cp "$RUN/init.identity" "$FRAMEWORK/init.identity"
android_phase "$READER" container.ready
container_running
echo "$pid" >"$CG/tasks"
touch "$FRAMEWORK/network.enabled"
"$SCRIPT_DIR/android-network-start.sh"
# Keep this ordered setup within one bounded, identity-checked container entry.
# Do not start zygote until all profile, display and dexopt properties are set.
android /system/bin/sh -c '
    set -e
    for prop in networktime bluetooth location cameraservice otadexopt; do
        setprop "config.disable_$prop" true
    done
    setprop pm.dexopt.first-boot interpret-only
    setprop pm.dexopt.boot interpret-only
    setprop sys.kindle.headless 1
    setprop sys.kindle.frames 0
    setprop sys.kindle.reader_managed 1
    setprop sys.kindle.profile "$1"
    setprop dalvik.vm.kindle.boot_random "$3"
    setprop dalvik.vm.kindle.fonts_random "$4"
    setprop sys.kindle.reader_rgb565 "$5"
    if [ "$2" = reuse ]; then setprop sys.kindle.prefer_home 1
    else setprop sys.kindle.prefer_home 0; fi
    setprop sys.kindle.reader_state preparing
    setprop sys.kindle.host_sleep 0
    setprop sys.kindle.exit_request 0
    for service in surfaceflinger installd healthd audioserver lmkd netd vold keystore gatekeeperd zygote; do
        setprop ctl.start "$service"
    done
' sh "$PROFILE" "$HOME_MODE" "$BOOT_RANDOM" "$FONTS_RANDOM" "$RGB565"
for n in $(seq 1 120); do
    ready=0
    if android /system/bin/sh -c '
        for service in activity package power display window; do
            service check "$service" | grep -q ": found" || exit 1
        done
    '; then ready=1; break; fi
    sleep 1
done
[ "$ready" = 1 ]
progress 'Preparing applications' java.services.ready
wait_prop sys.boot_completed 1 60
android_phase "$READER" boot.completed
check_memory
bootstrap=$(android /system/bin/sh -c '
    set -e
    # One-time default for existing data images: allow unknown sources. The
    # marker keeps a later owner choice in Security settings authoritative.
    marker=/data/system/kairos-unknown-sources.default
    if [ ! -e "$marker" ]; then
        if settings put secure install_non_market_apps 1 >/dev/null; then touch "$marker"
        else echo "unknown-sources default not applied; retrying next boot" >&2; fi
    fi
    capability=$(getprop sys.kindle.bootstrap_version)
    if [ "$1" = integrated ] && [ "$capability" != 1 ]; then
        echo "Integrated bootstrap is unavailable" >&2
        exit 1
    fi
    mode=legacy
    if [ "$1" != legacy ] && [ "$capability" = 1 ]; then mode=integrated; fi
    setprop sys.kindle.bootstrap_mode "$mode"
    if [ "$mode" = integrated ]; then setprop ctl.start reader-controls
    else setprop ctl.start boot-probe; fi
    echo "$mode"
' sh "$BOOTSTRAP")
case "$bootstrap" in legacy|integrated) ;; *) exit 1 ;; esac
printf 'bootstrap=%s\n' "$bootstrap" >"$READER/bootstrap-profile.txt"
wait_prop sys.kindle.storage_probe pass 25
android_phase "$READER" storage.ready
if [ "$bootstrap" = legacy ]; then android /system/bin/setprop ctl.start reader-controls; fi
wait_prop sys.kindle.controls ready 30
if [ "$bootstrap" = legacy ]; then android /system/bin/setprop ctl.stop boot-probe; fi
touch "$READER/controls.ready"
android_phase "$READER" controls.ready
if [ "$bootstrap" = legacy ]; then android /system/bin/setprop ctl.start reader-network; fi
if [ "$bootstrap" = legacy ] || [ "$PROFILE" = weread ]; then
    wait_prop sys.kindle.network_ready pass 20
fi
case "$PROFILE" in
    weread) PACKAGE=com.tencent.weread.eink; LAUNCH_SERVICE=reader-launch ;;
    kairos) PACKAGE=org.kairos.launcher; LAUNCH_SERVICE=kairos-launch ;;
esac
installed=$(android /system/bin/cmd package list packages --user 0 "$PACKAGE" || true)
if ! printf '%s\n' "$installed" | grep -Fqx "package:$PACKAGE"; then
    [ "$PROFILE" = weread ] || { echo 'Kairos is missing; install its matching runtime kit' >&2; exit 1; }
    android /system/bin/setprop pm.dexopt.install verify-at-runtime
    reader_android 120 /system/bin/pm install -r --abi armeabi-v7a \
        /data/local/tmp/package-under-test.apk >"$READER/install.log" 2>&1
    grep -q '^Success' "$READER/install.log"
fi
if [ "$bootstrap" = legacy ]; then
    "$SCRIPT_DIR/android-eink-settings.sh" >"$READER/settings.log" 2>&1
else
    printf '%s\n' 'ANDROID_EINK_ANIMATIONS_DISABLED_PASS source=reader-controls' >"$READER/settings.log"
fi
home_reused=0
if [ "$PROFILE" = kairos ] && [ "$HOME_MODE" = reuse ]; then
    home=$(android /system/bin/cmd package resolve-activity --brief --components --user 0 \
        -a android.intent.action.MAIN -c android.intent.category.HOME)
    printf '%s\n' "$home" >"$READER/home-resolved.txt"
    if [ "$home" = org.kairos.launcher/.LauncherActivity ]; then home_reused=1; fi
fi
printf 'home_reused=%s\n' "$home_reused" >"$READER/home-profile.txt"
if [ "$home_reused" = 1 ]; then
    # Preferred HOME is already started by ActivityManager. Still require its
    # real Displayed event and resumed component below before handing over.
    progress 'Opening applications' app.home.reused
else
    android /system/bin/setprop sys.kindle.launch_probe pending
    android /system/bin/setprop sys.kindle.launcher_reclaim early
    android /system/bin/sh -c 'cp /system/framework/kindle_framework_probe.jar /data/local/tmp/kindle_launch_probe.jar; chmod 0644 /data/local/tmp/kindle_launch_probe.jar'
    if [ "$PROFILE" = kairos ]; then
        progress 'Opening applications' app.launch
    else
        progress 'Loading your book' app.launch
    fi
    android /system/bin/setprop ctl.start "$LAUNCH_SERVICE"
    wait_prop sys.kindle.launch_probe pass 25
fi
drawn=0
for n in $(seq 1 120); do
    android /system/bin/logcat -d -v brief -s ActivityManager:I '*:S' >"$READER/launch.log"
    if grep -F "Displayed $PACKAGE/" "$READER/launch.log" |
            grep -v -F "Displayed $PACKAGE/com.tencent.weread.LauncherActivity:"; then drawn=1; break; fi
    check_memory
    sleep 1
done
[ "$drawn" = 1 ]
android /system/bin/dumpsys activity activities >"$READER/activity.private.log"
grep -q "mResumedActivity.*$PACKAGE/" "$READER/activity.private.log"
check_memory
android /system/bin/setprop sys.kindle.reader_state reading
android_phase "$READER" app.ready
touch "$READER/app.ready"
if [ "$APPSLIM" != off ] && [ -x "$SCRIPT_DIR/android-appslim.sh" ] && reader_lease_alive "$READER"; then
    "$SCRIPT_DIR/android-appslim.sh" --auto --expect-init "$FRAMEWORK/init.identity" apply \
        >"$READER/appslim.log" 2>&1 || true
fi
echo READER_APP_READY
