#!/bin/sh
# A bounded virtual page cycle. No native Kindle panel or input ownership.
set -eu
SCRIPT_DIR=$(CDPATH= cd "$(dirname "$0")" && pwd)
. "$SCRIPT_DIR/android-common.sh"
SESSION=${1:?usage: android-headless-input-test.sh FRAMEWORK_SESSION}
case "$SESSION" in /var/local/android-framework.*) ;; *) exit 1 ;; esac
container_running
cmp -s "$SESSION/init.identity" "$RUN/init.identity"
[ "$(cat "$RUN/framework.lock/session")" = "$SESSION" ]
[ ! -e "$SESSION/done" ] && [ ! -e "$SESSION/release" ]
for lock in foreground.lock display.lock home-ui.lock; do
    [ ! -d "$RUN/$lock" ]
done
mkdir "$RUN/app.lock"
trap 'rmdir "$RUN/app.lock" 2>/dev/null || true' EXIT
owned_start=$(process_start_time "$$")
printf '%s %s\n' "$$" "$owned_start" >"$RUN/app.lock/owner"
cleanup() {
    if [ -n "${TRIAL:-}" ]; then
        rm -f "$TRIAL/frame.ppm" || true
        printf 'HEADLESS_INPUT_RESULT status=%s phase=%s\n' "${RESULT:-failed}" "${PHASE:-setup}" >"$TRIAL/outcome.txt" || true
        cat "$TRIAL/outcome.txt" || true
    fi
    if [ -r "$RUN/app.lock/owner" ] &&
            [ "$(cat "$RUN/app.lock/owner")" = "$$ $owned_start" ]; then
        rm "$RUN/app.lock/owner"
        rmdir "$RUN/app.lock"
    fi
}
trap cleanup EXIT
trap 'exit 1' HUP INT TERM
for lock in foreground.lock display.lock home-ui.lock; do
    [ ! -d "$RUN/$lock" ]
done
android() { "$SCRIPT_DIR/android-shell.sh" "$@"; }
[ "$(android /system/bin/getprop sys.kindle.headless)" = 1 ]
[ "$(android /system/bin/getprop sys.kindle.frames)" = 0 ]
[ "$(android /system/bin/getprop sys.kindle.display)" != 1 ]
android /system/bin/sh -c '[ ! -e /dev/input/event1 ]'
[ -x "$A/kindle-headless-input" ]
TRIAL=$(mktemp -d "$SESSION/headless-input.XXXXXX")
chmod 0700 "$TRIAL"
echo "HEADLESS_INPUT_TRIAL session=$TRIAL"
printf 'phase\tattempt\tuptime_s\tbody_same_as_previous\n' >"$TRIAL/stability.tsv"
android /system/bin/sh -c 'cat >/data/local/tmp/kindle_headless_input; chmod 0700 /data/local/tmp/kindle_headless_input' <"$A/kindle-headless-input"
native=/data/local/tmp/kindle_headless_input
android "$native" --self-test >"$TRIAL/self-test.txt"
# The original on-screen command must remain forbidden here.
if android "$native" --tap 1250 850 >"$TRIAL/foreground-guard.txt" 2>&1; then
    echo 'foreground-only input was unexpectedly accepted' >&2
    exit 1
fi
reader_ready() {
    container_running
    cmp -s "$SESSION/init.identity" "$RUN/init.identity"
    busybox timeout 5 "$SCRIPT_DIR/android-shell.sh" /system/bin/dumpsys activity activities >"$TRIAL/activity.txt"
    grep -q 'mResumedActivity.*com.tencent.weread.eink/com.tencent.weread.ReaderFragmentActivity' "$TRIAL/activity.txt"
}
body_hash() {
    "$SCRIPT_DIR/android-headless-capture.sh" "$TRIAL/frame.ppm" >"$TRIAL/capture.log" || return 1
    [ "$(busybox stat -c %s "$TRIAL/frame.ppm")" = 6471953 ] || return 1
    set -- $(busybox dd if="$TRIAL/frame.ppm" bs=4096 skip=186 count=1212 2>/dev/null | busybox sha256sum)
    printf '%s\n' "$1"
    rm "$TRIAL/frame.ppm"
}
stable_body_hash() {
    # Activity resume and a new composite frame can both precede the final
    # reader layout. Require two matching body snapshots two seconds apart;
    # changing or stalled output must not silently become our baseline.
    previous=
    for sample_number in 1 2 3 4 5 6; do
        current=$(body_hash) || return 1
        same=false
        [ "$current" != "$previous" ] || same=true
        read -r sample_up unused </proc/uptime
        printf '%s\t%s\t%s\t%s\n' "$1" "$sample_number" "$sample_up" "$same" >>"$TRIAL/stability.tsv"
        if [ "$same" = true ]; then printf '%s\n' "$current"; return 0; fi
        previous=$current
        [ "$sample_number" = 6 ] || sleep 2
    done
    echo 'reader body did not stabilize within six snapshots' >&2
    return 1
}
turn() {
    reader_ready
    before=$(android /system/bin/getprop sys.kindle.headless_frames)
    busybox timeout 5 "$SCRIPT_DIR/android-shell.sh" "$native" --headless-tap "$1" 850 >"$TRIAL/$2-inject.txt"
    observed=0
    for attempt in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15; do
        sleep 1
        after=$(android /system/bin/getprop sys.kindle.headless_frames)
        if [ "$after" != "$before" ]; then observed=1; break; fi
    done
    [ "$observed" = 1 ]
    sleep 2
    reader_ready
    [ "$(android /system/bin/getprop sys.kindle.frames)" = 0 ]
}
PHASE=initial_body
reader_ready
first=$(stable_body_hash initial)
PHASE=forward
turn 1250 forward
second=$(stable_body_hash forward)
PHASE=forward_changed
[ "$first" != "$second" ]
PHASE=back
turn 20 back
restored=$(stable_body_hash back)
PHASE=body_restored
[ "$first" = "$restored" ]
PHASE=final_isolation
[ "$(android /system/bin/getprop sys.kindle.frames)" = 0 ]
android /system/bin/sh -c '[ ! -e /dev/input/event1 ]'
printf 'changed=true restored=true physical_frames=0 host_input_exposed=false\n' >"$TRIAL/result.txt"
echo HEADLESS_SOFTWARE_PAGE_CYCLE_PASS
cat "$TRIAL/result.txt"
RESULT=passed
PHASE=complete
