"""Portable release ordering with private uptime and process-identity adapters."""
import os
from pathlib import Path
import subprocess
import tempfile
import time
import unittest

COMMON = Path(__file__).resolve().parents[1]/'host/kindle/android-reader-common.sh'
NATIVE = COMMON.with_name('android-native-startup-common.sh')


class NativeReleaseTests(unittest.TestCase):
    def execute(self, body):
        with tempfile.TemporaryDirectory() as scratch:
            root = Path(scratch)
            (root/'foreground').mkdir()
            (root/'foreground.session').write_text(str(root/'foreground')+'\n')
            (root/'uptime').write_text('100.00 0\n')
            source = COMMON.read_text()
            self.assertEqual(source.count('/proc/uptime'), 2)
            (root/'common.sh').write_text(source.replace('/proc/uptime', '"$TEST_ROOT/uptime"'))
            result = subprocess.run(['sh', '-c', '''
set -eu
. "$TEST_ROOT/common.sh"
READER=$TEST_ROOT
reader_layer_path() { [ "$1" = "$TEST_ROOT/foreground" ]; }
reader_process_matches() { [ -e "$TEST_ROOT/still-live" ]; }
busybox() {
    [ "$1:$2" = usleep:50000 ]
    if [ "${TEST_TIMEOUT:-0}" = 1 ]; then echo '111.00 0' >"$TEST_ROOT/uptime"
    else rm -f "$TEST_ROOT/still-live"; fi
}
''' + body], env=dict(os.environ, TEST_ROOT=str(root)), capture_output=True, text=True, timeout=5)
            self.assertEqual(result.returncode, 0, result.stderr)

    def test_ordinary_session_does_not_request_native_release(self):
        self.execute('reader_release_native\n[ ! -e "$READER/native.release" ]\n')

    def test_native_release_requires_completed_foreground_recovery(self):
        self.execute('''
touch "$READER/native.retained"
if reader_release_native; then exit 1; fi
[ ! -e "$READER/native.release" ]
''')

    def test_native_release_waits_for_the_recorded_shell(self):
        self.execute('''
touch "$READER/native.retained" "$READER/foreground/done" "$READER/still-live"
reader_release_native
[ -e "$READER/native.release" ]
[ ! -e "$READER/still-live" ]
''')

    def test_wait_deadline_does_not_signal_a_still_live_shell(self):
        self.execute('''
touch "$READER/native.retained" "$READER/foreground/done" "$READER/still-live"
TEST_TIMEOUT=1
if reader_release_native; then exit 1; fi
[ -e "$READER/native.release" ]
[ -e "$READER/still-live" ]
''')


class NativeRetentionWaitTests(unittest.TestCase):
    def retained_wait(self, owner_lost=False):
        with tempfile.TemporaryDirectory() as scratch:
            root = Path(scratch)
            process = subprocess.Popen(['sh', '-c', '''
set -eu
. "$NATIVE_COMMON"
reader_owns_lock() { [ ! -e "$TEST_ROOT/owner-lost" ]; }
reader_process_matches() { [ ! -e "$TEST_ROOT/owner-lost" ]; }
echo ready >"$TEST_ROOT/waiting"
native_wait_for_restore "$TEST_ROOT"
'''], env=dict(os.environ, NATIVE_COMMON=str(NATIVE), TEST_ROOT=str(root)))
            try:
                deadline = time.monotonic()+3
                while not (root/'waiting').exists():
                    self.assertIsNone(process.poll())
                    self.assertLess(time.monotonic(), deadline)
                    time.sleep(.01)
                (root/('owner-lost' if owner_lost else 'exit')).touch()
                if owner_lost:
                    while not (root/'exit').exists():
                        self.assertIsNone(process.poll())
                        self.assertLess(time.monotonic(), deadline)
                        time.sleep(.01)
                time.sleep(.05)
                self.assertIsNone(process.poll())
                (root/'native.release').touch()
                self.assertEqual(process.wait(timeout=3), 0)
            finally:
                if process.poll() is None:
                    process.terminate()
                process.wait(timeout=3)

    def test_reading_exit_request_does_not_release_before_restore(self):
        self.retained_wait()

    def test_owner_loss_requests_recovery_but_keeps_the_native_wait(self):
        self.retained_wait(owner_lost=True)


if __name__ == '__main__':
    unittest.main()
