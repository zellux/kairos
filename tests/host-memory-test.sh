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
echo 'PASS: Kindle UI jobs are journaled, restarted in reverse order and retried'
