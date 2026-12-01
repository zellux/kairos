#!/bin/sh
# No root/cgroup/Kindle access: test pre-start recovery and stale ownership.
set -eu
SCRIPTS=$(CDPATH= cd "$(dirname "$0")/../host/kindle" && pwd)
TEST_DIR=$(mktemp -d)
trap 'rm -rf "$TEST_DIR"' EXIT
export RECOVERY_POWER_LOG=$TEST_DIR/power.log
export RECOVERY_FAIL_ONCE=$TEST_DIR/fail-once
mkdir -p "$TEST_DIR/bin" "$TEST_DIR/android/run/framework.lock" "$TEST_DIR/session"
cat >"$TEST_DIR/bin/lipc-set-prop" <<'EOF'
#!/bin/sh
if [ -e "$RECOVERY_FAIL_ONCE" ]; then rm "$RECOVERY_FAIL_ONCE"; exit 1; fi
printf '%s\n' "$*" >>"$RECOVERY_POWER_LOG"
EOF
chmod +x "$TEST_DIR/bin/lipc-set-prop"
export PATH=$TEST_DIR/bin:$PATH
echo 0 >"$TEST_DIR/session/power.original"
echo another-session >"$TEST_DIR/android/run/framework.lock/session"
if sh "$SCRIPTS/android-framework-recover.sh" "$TEST_DIR/android" "$TEST_DIR/session"; then
    echo 'FAIL: recovery accepted a stale session' >&2; exit 1
fi
test ! -e "$RECOVERY_POWER_LOG"
echo "$TEST_DIR/session" >"$TEST_DIR/android/run/framework.lock/session"
touch "$RECOVERY_FAIL_ONCE"
if sh "$SCRIPTS/android-framework-recover.sh" "$TEST_DIR/android" "$TEST_DIR/session"; then
    echo 'FAIL: failed power restore reported success' >&2; exit 1
fi
test ! -e "$TEST_DIR/session/done"
test ! -e "$TEST_DIR/session/recovering"
test -d "$TEST_DIR/android/run/framework.lock"
sh "$SCRIPTS/android-framework-recover.sh" "$TEST_DIR/android" "$TEST_DIR/session"
test -e "$TEST_DIR/session/done"
test ! -e "$TEST_DIR/android/run/framework.lock"
test "$(cat "$RECOVERY_POWER_LOG")" = 'com.lab126.powerd preventScreenSaver 0'
sh "$SCRIPTS/android-framework-recover.sh" "$TEST_DIR/android" "$TEST_DIR/session"
test "$(wc -l <"$RECOVERY_POWER_LOG" | tr -d ' ')" = 1
echo 'PASS: framework recovery rejects stale sessions, restores power, and retries safely'
