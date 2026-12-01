#!/bin/sh
# Linux, unprivileged: exercise the actual recovery wrapper's crashable mutex.
set -eu
S=$(CDPATH= cd "$(dirname "$0")/../host/kindle" && pwd)
T=$(mktemp -d)
leader=
cleanup() {
    if [ -n "$leader" ]; then kill -KILL "-$leader" 2>/dev/null || true; fi
    rm -rf "$T"
}
trap cleanup EXIT
mkdir -p "$T/scripts" "$T/session/recovering" "$T/bin"
cp "$S/android-foreground-recover.sh" "$S/android-common.sh" "$T/scripts/"
: >"$T/scripts/android-host-ui-common.sh"
cat >"$T/scripts/android-foreground-common.sh" <<'STUB'
foreground_recover() {
    echo "$$" >"$SESSION/entered"
    if [ -e "$SESSION/hold" ]; then sleep 300 & wait "$!"; fi
    touch "$SESSION/done"
}
STUB
cat >"$T/bin/busybox" <<'ADAPTER'
#!/bin/sh
[ "$1" = flock ] || exit 1
shift
exec flock "$@"
ADAPTER
chmod +x "$T/bin/busybox" "$T/scripts/android-foreground-recover.sh"
export PATH=$T/bin:$PATH
touch "$T/session/hold"
setsid "$T/scripts/android-foreground-recover.sh" "$T/android" "$T/session" >"$T/first.log" 2>&1 &
leader=$!
for n in 1 2 3 4 5; do [ ! -e "$T/session/entered" ] || break; sleep 1; done
[ "$(cat "$T/session/entered")" = "$leader" ]
if "$T/scripts/android-foreground-recover.sh" "$T/android" "$T/session" >"$T/second.log" 2>&1; then
    echo 'FAIL: concurrent recovery entered'; exit 1
fi
kill -KILL "-$leader"
wait "$leader" 2>/dev/null || true
leader=
rm "$T/session/hold"
"$T/scripts/android-foreground-recover.sh" "$T/android" "$T/session"
[ -e "$T/session/done" ]
echo 'PASS: real recovery wrapper excludes concurrency and survives killed process groups and legacy mkdir state'
