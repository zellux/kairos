"""Exercise real power-command delegation without native power or namespace I/O."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import time
import unittest

SOURCE = Path(__file__).resolve().parents[1] / 'host/kindle'


class PowerCommandTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)
        (self.root / 'run').mkdir()
        (self.root / 'framework').mkdir()
        self.expected = self.root / 'framework/init.identity'
        self.expected.write_text('42 100\n')
        (self.root / 'run/init.identity').write_text('42 100\n')
        shutil.copy(SOURCE / 'android-shell.sh', self.root)
        (self.root / 'android-common.sh').write_text('''
RUN=$TEST_ROOT/run
container_running() {
    echo validation >>"$TEST_ROOT/validations"
    [ "${TEST_DEAD:-0}" = 0 ] || return 1
    if [ "${TEST_REPLACE:-0}" = 1 ]; then echo '43 200' >"$RUN/init.identity"; fi
    pid=42
}
''')
        box = self.root / 'busybox'
        box.write_text('''#!/bin/sh
if [ "$1" = timeout ]; then
    case "$2" in 5|20|120) ;; *) exit 1 ;; esac
    echo "timeout$2" >>"$TEST_ROOT/timeouts"
    if [ "${TEST_REAL_TIMEOUT:-0}" = 1 ]; then exec "$TEST_REAL_BUSYBOX" "$@"; fi
    shift 2
    exec "$@"
fi
[ "$1" = nsenter ] || exit 1
printf '%s\\n' "$*" >>"$TEST_ROOT/exec"
if [ "${TEST_EXEC_HOST:-0}" = 1 ]; then
    while [ "$1" != /system/bin/env ]; do shift; done
    shift
    exec /usr/bin/env "$@"
fi
''')
        box.chmod(0o700)

    def execute(self, source=None, repeat=1, command=None, caller='power', seconds=5, **overrides):
        env = dict(os.environ, TEST_ROOT=str(self.root), POWER_SOURCE=str(source or SOURCE / 'android-reader-power-common.sh'),
                   TEST_REPEAT=str(repeat), READER_COMMON=str(SOURCE / 'android-reader-common.sh'),
                   TEST_CALLER=caller, TEST_SECONDS=str(seconds), READER=str(self.root / 'reader'),
                   FRAMEWORK=str(self.root / 'framework'), SCRIPT_DIR=str(self.root),
                   PATH=str(self.root) + os.pathsep + os.environ['PATH'], **overrides)
        env.pop('ANDROID_EXPECT_INIT_IDENTITY', None)
        return subprocess.run(['sh', '-c', '''
set -eu
. "$TEST_ROOT/android-common.sh"
. "$READER_COMMON"
. "$POWER_SOURCE"
reader_lease_alive() { echo lease >>"$TEST_ROOT/leases"; [ "${TEST_EXPIRED:-0}" = 0 ]; }
if [ "${TEST_EXIT_TRAP:-0}" = 1 ]; then trap 'echo recovered >"$TEST_ROOT/exit-trap"' EXIT; fi
for n in $(seq 1 "$TEST_REPEAT"); do
    if [ "$TEST_CALLER" = shared ]; then reader_android "$TEST_SECONDS" "$@"
    else reader_power_android "$@"; fi
done
''', 'power-command-test'] + (command or ['/system/bin/getprop', 'sys.kindle.controls_power']),
            env=env, capture_output=True, text=True, timeout=15)

    def test_live_identity_validates_once_under_existing_timeout(self):
        result = self.execute()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual((self.root / 'leases').read_text(), 'lease\n')
        self.assertEqual((self.root / 'validations').read_text(), 'validation\n')
        self.assertEqual((self.root / 'timeouts').read_text(), 'timeout5\n')
        self.assertIn('nsenter -t 42', (self.root / 'exec').read_text())

    def test_stale_framework_identity_never_executes(self):
        self.expected.write_text('42 99\n')
        self.assertNotEqual(self.execute().returncode, 0)
        self.assertFalse((self.root / 'exec').exists())

    def test_missing_framework_identity_never_executes(self):
        self.expected.unlink()
        self.assertNotEqual(self.execute().returncode, 0)
        self.assertFalse((self.root / 'exec').exists())

    def test_dead_container_never_executes(self):
        self.assertNotEqual(self.execute(TEST_DEAD='1').returncode, 0)
        self.assertFalse((self.root / 'exec').exists())

    def test_expired_reader_never_reaches_timeout_or_container(self):
        self.assertNotEqual(self.execute(TEST_EXPIRED='1').returncode, 0)
        self.assertFalse((self.root / 'timeouts').exists())
        self.assertFalse((self.root / 'validations').exists())
        self.assertFalse((self.root / 'exec').exists())

    def test_replacement_during_live_validation_is_rejected(self):
        self.assertNotEqual(self.execute(TEST_REPLACE='1').returncode, 0)
        self.assertFalse((self.root / 'exec').exists())

    def test_guarded_command_executes_after_option_consumption(self):
        target = self.root / 'target'
        command = ['/bin/sh', '-c', 'echo target >"$1"', 'fixture', str(target)]
        result = self.execute(command=command, TEST_EXEC_HOST='1')
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(target.read_text(), 'target\n')

    def test_legacy_pass_through_wrapper_rejects_new_guarded_command(self):
        # Reproduce the earlier wrapper's argument forwarding, using the same
        # namespace adapter and the host's real env command for execution.
        (self.root / 'android-shell.sh').write_text('''#!/bin/sh
set -e
. "$(dirname "$0")/android-common.sh"
container_running || exit 1
exec busybox nsenter -t "$pid" -m -p -u -i -n /system/bin/env -i PATH=/sbin:/system/bin:/system/xbin "$@"
''')
        target = self.root / 'target'
        command = ['/bin/sh', '-c', 'echo target >"$1"', 'fixture', str(target)]
        result = self.execute(command=command, TEST_EXEC_HOST='1')
        self.assertNotEqual(result.returncode, 0)
        self.assertFalse(target.exists())

    def test_shared_helper_preserves_boot_and_install_deadlines(self):
        for seconds in [20, 120]:
            result = self.execute(caller='shared', seconds=seconds)
            self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual((self.root / 'timeouts').read_text(), 'timeout20\ntimeout120\n')

    def test_shared_helper_rejects_unbounded_or_unknown_deadlines(self):
        for seconds in [0, -1, 10000, 'invalid']:
            result = self.execute(caller='shared', seconds=seconds)
            self.assertNotEqual(result.returncode, 0)
        self.assertFalse((self.root / 'timeouts').exists())
        self.assertFalse((self.root / 'exec').exists())

    @unittest.skipUnless(shutil.which('busybox'), 'real BusyBox timeout is required')
    def test_stalled_guest_command_expires_and_runs_caller_exit_trap(self):
        started = time.monotonic()
        result = self.execute(caller='shared', command=['/bin/sleep', '30'],
                              TEST_REAL_TIMEOUT='1', TEST_REAL_BUSYBOX=shutil.which('busybox'),
                              TEST_EXEC_HOST='1', TEST_EXIT_TRAP='1')
        elapsed = time.monotonic() - started
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual((self.root / 'exit-trap').read_text(), 'recovered\n')
        self.assertEqual((self.root / 'timeouts').read_text(), 'timeout5\n')
        print('READER_GUEST_TIMEOUT configured_s=5 elapsed_s=%.3f caller_exit_trap=yes' % elapsed)


if __name__ == '__main__':
    unittest.main()
