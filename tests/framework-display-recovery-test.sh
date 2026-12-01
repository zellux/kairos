#!/bin/sh
# A framework hold must only be released after successful panel recovery.
set -eu
SCRIPTS=$(CDPATH= cd "$(dirname "$0")/../host/kindle" && pwd)
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
export RECOVERY_FAIL_ONCE=$T/fail-once
mkdir -p "$T/bin" "$T/android/run/display.lock" "$T/android/run/framework.lock" "$T/display" "$T/framework" "$T/other"
cat >"$T/bin/lipc-set-prop" <<'EOF'
#!/bin/sh
if [ -e "$RECOVERY_FAIL_ONCE" ]; then rm "$RECOVERY_FAIL_ONCE"; exit 1; fi
EOF
chmod +x "$T/bin/lipc-set-prop"
export PATH=$T/bin:$PATH
echo "$T/display" >"$T/android/run/display.lock/session"
echo "$T/framework" >"$T/android/run/framework.lock/session"
echo "$T/framework" >"$T/display/framework.session"
echo 0 >"$T/display/power.original"
touch "$RECOVERY_FAIL_ONCE"
if sh "$SCRIPTS/android-framework-display-recover.sh" "$T/android" "$T/display"; then
    echo 'FAIL: failed restoration released the framework' >&2; exit 1
fi
test ! -e "$T/framework/release"
sh "$SCRIPTS/android-framework-display-recover.sh" "$T/android" "$T/display"
test -e "$T/framework/release"
test -e "$T/display/done"
rm "$T/framework/release"
echo "$T/other" >"$T/android/run/framework.lock/session"
sh "$SCRIPTS/android-framework-display-recover.sh" "$T/android" "$T/display"
test ! -e "$T/framework/release"
test ! -e "$T/other/release"
echo 'PASS: display recovery releases only its framework after restoration, and rejects changed ownership'
