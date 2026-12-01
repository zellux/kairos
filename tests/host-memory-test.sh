#!/bin/sh
# Unprivileged: host-wide memory settings are journaled, applied only by
# policy and restored exactly once. Prefix assignments on function calls may
# persist in POSIX sh, so policy variables are scoped with subshells.
set -eu
DIR=$(CDPATH= cd "$(dirname "$0")/../host/kindle" && pwd)
. "$DIR/android-memory-budget.sh"
. "$DIR/android-host-memory.sh"
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
echo 0 >"$T/overcommit"
host_overcommit_read() { IFS= read -r host_vm_value <"$T/overcommit"; }
host_overcommit_write() { echo "$1" >>"$T/writes"; printf '%s\n' "$1" >"$T/overcommit"; }
fail() { echo "FAIL: $1"; exit 1; }

mkdir "$T/s1"
( export ANDROID_HOST_MEMTOTAL_KIB=485604; host_overcommit_apply "$T/s1" )
[ "$(cat "$T/overcommit")" = 1 ] && [ "$(cat "$T/s1/overcommit.original")" = 0 ] || fail 'low-RAM apply'
host_overcommit_restore "$T/s1"
host_overcommit_restore "$T/s1"
[ "$(cat "$T/overcommit")" = 0 ] && [ "$(tr '\n' ' ' <"$T/writes")" = '1 0 ' ] || fail 'restore once'

mkdir "$T/s2"
( export ANDROID_HOST_MEMTOTAL_KIB=1000000; host_overcommit_apply "$T/s2" )
[ "$(cat "$T/overcommit")" = 0 ] && [ ! -e "$T/s2/overcommit.original" ] || fail 'standard profile changed'
( export ANDROID_HOST_MEMTOTAL_KIB=1000000 ANDROID_HOST_OVERCOMMIT=always; host_overcommit_apply "$T/s2" )
[ "$(cat "$T/overcommit")" = 1 ] || fail 'explicit always'
host_overcommit_restore "$T/s2"
[ "$(cat "$T/overcommit")" = 0 ] || fail 'explicit restore'

mkdir "$T/s3"
( export ANDROID_HOST_MEMTOTAL_KIB=485604 ANDROID_HOST_OVERCOMMIT=keep; host_overcommit_apply "$T/s3" )
[ ! -e "$T/s3/overcommit.original" ] || fail 'keep changed setting'
if ( export ANDROID_HOST_OVERCOMMIT=bogus; host_overcommit_apply "$T/s3" 2>/dev/null ); then fail 'invalid mode'; fi

# An already-permissive host has nothing to restore.
echo 1 >"$T/overcommit"
mkdir "$T/s4"
( export ANDROID_HOST_MEMTOTAL_KIB=485604; host_overcommit_apply "$T/s4" )
[ ! -e "$T/s4/overcommit.original" ] || fail 'journaled mode 1'
host_overcommit_restore "$T/s4"
[ "$(cat "$T/overcommit")" = 1 ] || fail 'mode 1 restored'

# A corrupt journal is refused rather than written to the kernel.
echo 7 >"$T/s4/overcommit.original"
if host_overcommit_restore "$T/s4"; then fail 'corrupt journal accepted'; fi
echo 'PASS: overcommit is journaled, policy-gated and restored once'

# Swappiness: journaled, policy-gated (100 on low-RAM, keep on standard) and
# restored once.
echo 60 >"$T/swappiness"
host_swappiness_read() { IFS= read -r host_swappiness_value <"$T/swappiness"; }
host_swappiness_write() { echo "$1" >>"$T/swap_writes"; printf '%s\n' "$1" >"$T/swappiness"; }

mkdir "$T/sw1"
( export ANDROID_HOST_MEMTOTAL_KIB=485604; host_swappiness_apply "$T/sw1" )
[ "$(cat "$T/swappiness")" = 100 ] && [ "$(cat "$T/sw1/swappiness.original")" = 60 ] || fail 'low-RAM swappiness apply'
host_swappiness_restore "$T/sw1"
host_swappiness_restore "$T/sw1"
[ "$(cat "$T/swappiness")" = 60 ] && [ "$(tr '\n' ' ' <"$T/swap_writes")" = '100 60 ' ] || fail 'swappiness restore once'

mkdir "$T/sw2"
( export ANDROID_HOST_MEMTOTAL_KIB=1000000; host_swappiness_apply "$T/sw2" )
[ "$(cat "$T/swappiness")" = 60 ] && [ ! -e "$T/sw2/swappiness.original" ] || fail 'standard swappiness changed'
( export ANDROID_HOST_MEMTOTAL_KIB=1000000 ANDROID_HOST_SWAPPINESS=80; host_swappiness_apply "$T/sw2" )
[ "$(cat "$T/swappiness")" = 80 ] && [ "$(cat "$T/sw2/swappiness.original")" = 60 ] || fail 'explicit swappiness'
host_swappiness_restore "$T/sw2"
[ "$(cat "$T/swappiness")" = 60 ] || fail 'explicit swappiness restore'

mkdir "$T/sw3"
( export ANDROID_HOST_MEMTOTAL_KIB=485604 ANDROID_HOST_SWAPPINESS=keep; host_swappiness_apply "$T/sw3" )
[ ! -e "$T/sw3/swappiness.original" ] || fail 'swappiness keep changed setting'
if ( export ANDROID_HOST_SWAPPINESS=101; host_swappiness_apply "$T/sw3" 2>/dev/null ); then fail 'swappiness >100 accepted'; fi
if ( export ANDROID_HOST_SWAPPINESS=-1; host_swappiness_apply "$T/sw3" 2>/dev/null ); then fail 'negative swappiness accepted'; fi
if ( export ANDROID_HOST_SWAPPINESS=bogus; host_swappiness_apply "$T/sw3" 2>/dev/null ); then fail 'bogus swappiness accepted'; fi

# Already at target leaves nothing to journal or restore.
echo 100 >"$T/swappiness"
mkdir "$T/sw4"
( export ANDROID_HOST_MEMTOTAL_KIB=485604; host_swappiness_apply "$T/sw4" )
[ ! -e "$T/sw4/swappiness.original" ] || fail 'swappiness journaled at target'
host_swappiness_restore "$T/sw4"
[ "$(cat "$T/swappiness")" = 100 ] || fail 'swappiness at target restored'

# Corrupt swappiness journal is refused rather than written to the kernel.
echo 200 >"$T/sw4/swappiness.original"
if host_swappiness_restore "$T/sw4"; then fail 'corrupt swappiness journal accepted'; fi
echo 'PASS: swappiness is journaled, policy-gated and restored once'

# Kindle UI jobs: only running jobs are journaled, stopped in order and
# restarted in reverse order, once.
printf 'kppmainapp\nframework\n' >"$T/running"
host_initctl() {
    echo "$*" >>"$T/initctl"
    case "$1" in
        status) if grep -qx "$2" "$T/running"; then echo "$2 start/running, process 1"; else echo "$2 stop/waiting"; fi ;;
        stop) [ "${STOP_FAILS:-}" != "$2" ] || return 1; grep -vx "$2" "$T/running" >"$T/running.new" || true; mv "$T/running.new" "$T/running" ;;
        start) [ "${START_FAILS:-}" != "$2" ] || return 1; echo "$2" >>"$T/running" ;;
    esac
}
mkdir "$T/u1"
( export ANDROID_HOST_MEMTOTAL_KIB=485604; host_kindle_ui_stop "$T/u1" )
[ "$(tr '\n' ' ' <"$T/u1/kindle-ui.stopped")" = 'kppmainapp framework ' ] && [ ! -s "$T/running" ] || fail 'ui stop'
host_kindle_ui_stopped "$T/u1" || fail 'ui stopped marker'
: >"$T/initctl"
host_kindle_ui_restore "$T/u1"
[ "$(grep '^start' "$T/initctl" | tr '\n' ' ')" = 'start framework start kppmainapp ' ] || fail 'restore order'
: >"$T/initctl"
host_kindle_ui_restore "$T/u1"
[ ! -s "$T/initctl" ] || fail 'restored twice'

# Standard profile and explicit keep leave the native UI alone.
mkdir "$T/u2" "$T/u3"
( export ANDROID_HOST_MEMTOTAL_KIB=1000000; host_kindle_ui_stop "$T/u2" )
( export ANDROID_HOST_MEMTOTAL_KIB=485604 KINDLE_UI=keep; host_kindle_ui_stop "$T/u3" )
[ ! -e "$T/u2/kindle-ui.stopped" ] && [ ! -e "$T/u3/kindle-ui.stopped" ] || fail 'ui kept'
host_kindle_ui_restore "$T/u2"
if ( export KINDLE_UI=bogus; host_kindle_ui_stop "$T/u3" 2>/dev/null ); then fail 'invalid KINDLE_UI'; fi

# Only jobs that were running are journaled and restarted.
echo framework >"$T/running"
mkdir "$T/u4"
( export KINDLE_UI=stop; host_kindle_ui_stop "$T/u4" )
[ "$(cat "$T/u4/kindle-ui.stopped")" = framework ] || fail 'stopped job journaled'
host_kindle_ui_restore "$T/u4"
[ "$(cat "$T/running")" = framework ] || fail 'unowned job started'

# A failed stop is journaled first, so recovery still restarts what stopped.
printf 'kppmainapp\nframework\n' >"$T/running"
mkdir "$T/u5"
if ( export KINDLE_UI=stop STOP_FAILS=framework; host_kindle_ui_stop "$T/u5" ); then fail 'failed stop accepted'; fi
[ "$(tr '\n' ' ' <"$T/u5/kindle-ui.stopped")" = 'kppmainapp framework ' ] || fail 'failed stop journal'
# A failed start leaves recovery incomplete and is retried.
if ( export START_FAILS=kppmainapp; host_kindle_ui_restore "$T/u5" ); then fail 'failed start accepted'; fi
[ ! -e "$T/u5/kindle-ui.restored" ] || fail 'failed start marked restored'
host_kindle_ui_restore "$T/u5"
[ -e "$T/u5/kindle-ui.restored" ] && grep -qx kppmainapp "$T/running" || fail 'retried start'

# A tampered journal never names an arbitrary job.
mkdir "$T/u6"
echo sshd >"$T/u6/kindle-ui.stopped"
if host_kindle_ui_restore "$T/u6"; then fail 'unknown job accepted'; fi

# Non-Library starts also stop appmgrd first and restore appmgrd before
# framework and kppmainapp; keep-appmgrd preserves appmgrd for Library starts.
printf 'appmgrd\nkppmainapp\nframework\n' >"$T/running"
mkdir "$T/u7" "$T/u8"
( export ANDROID_HOST_MEMTOTAL_KIB=485604; host_kindle_ui_stop "$T/u7" )
[ "$(tr '\n' ' ' <"$T/u7/kindle-ui.stopped")" = 'appmgrd kppmainapp framework ' ] &&
    [ ! -s "$T/running" ] || fail 'ui stop with appmgrd'
: >"$T/initctl"
host_kindle_ui_restore "$T/u7"
[ "$(grep '^start' "$T/initctl" | tr '\n' ' ')" = 'start appmgrd start framework start kppmainapp ' ] ||
    fail 'restore order with appmgrd'
( export ANDROID_HOST_MEMTOTAL_KIB=485604; host_kindle_ui_stop "$T/u8" keep-appmgrd )
[ "$(tr '\n' ' ' <"$T/u8/kindle-ui.stopped")" = 'kppmainapp framework ' ] &&
    [ "$(cat "$T/running")" = appmgrd ] || fail 'keep-appmgrd stop'
: >"$T/initctl"
host_kindle_ui_restore "$T/u8"
[ "$(grep '^start' "$T/initctl" | tr '\n' ' ')" = 'start framework start kppmainapp ' ] ||
    fail 'keep-appmgrd restore order'
if ( export ANDROID_HOST_MEMTOTAL_KIB=485604; host_kindle_ui_stop "$T/u9" bogus 2>/dev/null ); then
    fail 'invalid ui stop option'
fi

# Standard 1 GiB profile defaults to fallback: non-forced stop leaves the UI
# alone, forced stop stops it (respecting keep-appmgrd), and explicit keep
# refuses even forced stops.
printf 'appmgrd\nkppmainapp\nframework\n' >"$T/running"
mkdir "$T/u10" "$T/u11" "$T/u12"
[ "$(export ANDROID_HOST_MEMTOTAL_KIB=1000000; host_kindle_ui_mode)" = fallback ] || fail 'standard auto mode'
( export ANDROID_HOST_MEMTOTAL_KIB=1000000; host_kindle_ui_stop "$T/u10" )
[ ! -e "$T/u10/kindle-ui.stopped" ] || fail 'unforced fallback stopped ui'
( export ANDROID_HOST_MEMTOTAL_KIB=1000000 KINDLE_UI=keep; host_kindle_ui_stop "$T/u11" force )
[ ! -e "$T/u11/kindle-ui.stopped" ] || fail 'keep overridden by force'
( export ANDROID_HOST_MEMTOTAL_KIB=1000000; host_kindle_ui_stop "$T/u12" force keep-appmgrd )
[ "$(tr '\n' ' ' <"$T/u12/kindle-ui.stopped")" = 'kppmainapp framework ' ] &&
    [ "$(cat "$T/running")" = appmgrd ] || fail 'forced fallback stop'
host_kindle_ui_restore "$T/u12"
[ "$(tr '\n' ' ' <"$T/running")" = 'appmgrd framework kppmainapp ' ] || fail 'forced fallback restore'
echo 'PASS: Kindle UI jobs are journaled, restarted in canonical order and retried'

# reader_return_home waits for frameworkStarted=1 after a UI restart before
# requesting home, and never wakes a sleeping Kindle.
A=$T/android
mkdir -p "$A" "$T/reader" "$T/fw" "$T/bin"
printf '%s\n' "$T/fw" >"$T/reader/framework.session"
printf 'kppmainapp\nframework\n' >"$T/fw/kindle-ui.stopped"
cat >"$T/bin/busybox" <<'EOF'
#!/bin/sh
[ "$1" = timeout ] && shift 2
exec "$@"
EOF
cat >"$T/bin/sleep" <<'EOF'
#!/bin/sh
exit 0
EOF
cat >"$T/bin/lipc-get-prop" <<EOF
#!/bin/sh
if [ "\$1" = com.lab126.powerd ] && [ "\$2" = state ]; then
    cat "$T/power"
    exit 0
fi
if [ "\$1" = com.lab126.kaf ] && [ "\$2" = frameworkStarted ]; then
    n=\$(( \$(cat "$T/fs_calls") + 1 ))
    echo "\$n" >"$T/fs_calls"
    if [ "\$n" -lt 3 ]; then echo 0; else echo 1; fi
    exit 0
fi
exit 1
EOF
cat >"$T/bin/lipc-set-prop" <<EOF
#!/bin/sh
echo "\$*" >>"$T/home_calls"
EOF
chmod 0755 "$T/bin/busybox" "$T/bin/sleep" "$T/bin/lipc-get-prop" "$T/bin/lipc-set-prop"
. "$DIR/android-common.sh"
. "$DIR/android-reader-common.sh"
READER=$T/reader
echo 0 >"$T/fs_calls"
echo active >"$T/power"
: >"$T/home_calls"
( PATH="$T/bin:$PATH"; reader_return_home )
[ "$(cat "$T/fs_calls")" = 3 ] &&
    [ "$(cat "$T/home_calls")" = 'com.lab126.appmgrd start app://com.lab126.booklet.home' ] ||
    fail 'return home waited for frameworkStarted'
echo 0 >"$T/fs_calls"
echo screenSaver >"$T/power"
: >"$T/home_calls"
( PATH="$T/bin:$PATH"; reader_return_home )
[ ! -s "$T/home_calls" ] || fail 'return home woke sleeping device'
echo 'PASS: reader_return_home waits for frameworkStarted and respects sleep'

# com.lab126.kaf stand-in: starts only when framework is stopped, is stopped
# strictly before framework restarts, escalates TERM->KILL, and fails closed on
# corrupt identity or an unkillable stand-in.
host_kaf_standin_executable() { echo /usr/bin/lua; }
host_kaf_standin_wait_tick() { kaf_wait_increment=25; }
host_kaf_standin_launch() {
    echo 'launch' >>"$T/kaf_events"
    kaf_pid=4242
    echo '4242 999 /usr/bin/lua' >"$T/kaf_proc"
}
host_kaf_standin_start_time() {
    [ -r "$T/kaf_proc" ] || return 1
    read -r kp ks ke <"$T/kaf_proc"
    [ "$kp" = "$1" ] && echo "$ks"
}
host_kaf_standin_exe() {
    [ -r "$T/kaf_proc" ] || return 1
    read -r kp ks ke <"$T/kaf_proc"
    [ "$kp" = "$1" ] && echo "$ke"
}
host_kaf_standin_ready() { [ "${KAF_READY:-1}" = 1 ]; }
host_kaf_standin_signal() {
    echo "signal $1 $2" >>"$T/kaf_events"
    echo "kaf-signal $1 $2" >>"$T/initctl"
    if [ "${KAF_STUCK:-0}" = 1 ]; then return 0; fi
    if [ "$1" = -TERM ] && [ "${KAF_IGNORE_TERM:-0}" = 1 ]; then return 0; fi
    rm -f "$T/kaf_proc"
}

printf 'kppmainapp\nframework\n' >"$T/running"
mkdir "$T/k1"
: >"$T/kaf_events"
: >"$T/initctl"
( export ANDROID_HOST_MEMTOTAL_KIB=485604; host_kindle_ui_stop "$T/k1" keep-appmgrd )
[ "$(cat "$T/k1/kaf-standin.identity")" = '4242 999' ] && [ -e "$T/k1/kaf-standin.ready" ] || fail 'kaf stand-in start'
: >"$T/initctl"
host_kindle_ui_restore "$T/k1"
[ "$(grep -E '^(kaf-signal|start )' "$T/initctl" | tr '\n' ' ')" = 'kaf-signal -TERM 4242 start framework start kppmainapp ' ] ||
    fail 'kaf stand-in stopped before framework restart'
[ -e "$T/k1/kaf-standin.stopped" ] || fail 'kaf stand-in stopped marker'
: >"$T/initctl"
host_kindle_ui_restore "$T/k1"
[ ! -s "$T/initctl" ] || fail 'kaf stand-in restored twice'

# When framework was not running, no stand-in is started.
echo kppmainapp >"$T/running"
mkdir "$T/k2"
: >"$T/kaf_events"
( export KINDLE_UI=stop; host_kindle_ui_stop "$T/k2" keep-appmgrd )
[ ! -e "$T/k2/kaf-standin.identity" ] && [ ! -s "$T/kaf_events" ] || fail 'kaf stand-in started without framework'

# A stand-in that ignores TERM escalates to KILL before framework restarts.
printf 'framework\n' >"$T/running"
mkdir "$T/k3"
( export KINDLE_UI=stop; host_kindle_ui_stop "$T/k3" keep-appmgrd )
: >"$T/initctl"
( export KAF_IGNORE_TERM=1; host_kindle_ui_restore "$T/k3" )
[ "$(grep -E '^(kaf-signal|start )' "$T/initctl" | tr '\n' ' ')" = 'kaf-signal -TERM 4242 kaf-signal -KILL 4242 start framework ' ] ||
    fail 'kaf stand-in TERM->KILL escalation'

# An unkillable stand-in blocks framework restart; retry succeeds once it exits.
printf 'framework\n' >"$T/running"
mkdir "$T/k4"
( export KINDLE_UI=stop; host_kindle_ui_stop "$T/k4" keep-appmgrd )
: >"$T/initctl"
if ( export KAF_STUCK=1; host_kindle_ui_restore "$T/k4" ); then fail 'stuck stand-in allowed framework start'; fi
if grep -q '^start framework' "$T/initctl"; then fail 'framework started while stand-in alive'; fi
host_kindle_ui_restore "$T/k4"
grep -qx framework "$T/running" || fail 'retried restore after stand-in exited'

# A corrupt stand-in identity fails closed before restarting framework.
printf 'framework\n' >"$T/running"
mkdir "$T/k5"
echo framework >"$T/k5/kindle-ui.stopped"
echo 'bad identity' >"$T/k5/kaf-standin.identity"
if host_kindle_ui_restore "$T/k5"; then fail 'corrupt stand-in identity accepted'; fi

# A stand-in that never becomes ready is stopped and not left running.
printf 'framework\n' >"$T/running"
mkdir "$T/k6"
( export KINDLE_UI=stop KAF_READY=0; host_kindle_ui_stop "$T/k6" keep-appmgrd )
[ ! -e "$T/k6/kaf-standin.ready" ] && [ -e "$T/k6/kaf-standin.stopped" ] && [ ! -e "$T/kaf_proc" ] ||
    fail 'unready stand-in cleaned up'
echo 'PASS: com.lab126.kaf stand-in is journaled, ordered before framework restart and fails closed'
