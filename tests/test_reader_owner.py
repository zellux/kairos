"""Linux: execute the complete owner with private cgroup/native-I/O adapters."""
import os
from pathlib import Path
import platform
import shutil
import subprocess
import tempfile
import time
import unittest

SOURCE = Path(__file__).resolve().parents[1] / 'host/kindle'


@unittest.skipUnless(platform.system() == 'Linux' and shutil.which('busybox') and shutil.which('flock'),
                     'Linux procfs, setsid, BusyBox and flock are required')
class ReaderOwnerTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)
        self.scripts = self.root / 'scripts'
        self.scripts.mkdir()
        (self.root / 'state').mkdir()
        (self.root / 'run/reader.lock').mkdir(parents=True)
        (self.root / 'cgroup').mkdir()
        self.reader = self.root / 'state/wereader-session.ABC123'
        self.reader.mkdir()
        (self.reader / 'boot.id').write_bytes(Path('/proc/sys/kernel/random/boot_id').read_bytes())
        (self.reader / 'profile').write_text('kairos\n')
        (self.reader / 'state').write_text('requested\n')
        (self.root / 'run/reader.lock/session').write_text(str(self.reader) + '\n')
        for name in ['android-common.sh', 'android-reader-common.sh',
                     'android-native-startup-common.sh', 'android-memory-budget.sh']:
            shutil.copy(SOURCE / name, self.scripts)
        with (self.scripts / 'android-common.sh').open('a') as stream:
            stream.write('\n# No Android namespace is created by this fixture.\ncontainer_process() { return 1; }\n')
        self.script('android-host-ui-common.sh', 'host_ui_check() { return 0; }\n')
        # Host-wide VM/upstart changes are covered by tests/host-memory-test.sh.
        self.script('android-host-memory.sh', 'host_overcommit_apply() { return 0; }\n'
                    'host_swappiness_apply() { return 0; }\n'
                    'host_kindle_ui_mode() { echo keep; }\n'
                    'host_kindle_ui_stop() { return 0; }\nhost_kindle_ui_stopped() { return 1; }\n')
        self.script('android-reader-watchdog.sh', 'exit 0\n')
        self.script('busybox', '''
if [ "$1" = flock ]; then shift; exec "$TEST_REAL_FLOCK" "$@"; fi
exec "$TEST_REAL_BUSYBOX" "$@"
''')
        self.script('android-reader-recover.sh', '''
A=$1
READER=$2
. "$(dirname "$0")/android-common.sh"
. "$(dirname "$0")/android-reader-common.sh"
reader_stop_worker "$READER/boot.owner"
echo reached >"$READER/recovered"
''')
        self.script('android-reader-boot.sh', '''
reader=$1
framework=$2
for n in $(seq 1 200); do
    [ ! -e "$reader/boot.owner" ] || break
    sleep .01
done
[ -e "$reader/boot.owner" ]
if [ "${TEST_HOLD_BOOT:-0}" = 1 ]; then
    for n in $(seq 1 1000); do
        [ ! -e "$TEST_ROOT/release-boot" ] || break
        sleep .01
    done
    [ -e "$TEST_ROOT/release-boot" ]
fi
echo '42 100' >"$A/run/init.identity"
cp "$A/run/init.identity" "$framework/init.identity"
touch "$reader/controls.ready" "$reader/app.ready"
''')
        self.script('mkdir', '''
/bin/mkdir "$@"
for directory; do
    case "$directory" in "$TEST_ROOT"/cgroup/wereader-android-*)
        printf 'oom_kill_disable 0\nunder_oom 0\noom_kill 0\n' >"$directory/memory.oom_control" ;;
    esac
done
''')
        self.script('cat', '''
if [ "$#" = 1 ] && [ "$1" = "$TEST_READER/state" ]; then echo read >>"$TEST_ROOT/state-reads"; fi
exec /bin/cat "$@"
''')
        self.script('lipc-get-prop', 'case "$2" in preventScreenSaver) echo 0 ;; state) echo active ;; *) exit 1 ;; esac\n')
        self.script('lipc-set-prop', '''
printf '%s\n' "$*" >>"$TEST_ROOT/power-requests"
if [ "${TEST_HOLD_READING_POWER:-0}" = 1 ] &&
        [ "$2:$3" = preventScreenSaver:0 ]; then
    touch "$TEST_ROOT/reading-power-held"
    for n in $(seq 1 1000); do
        [ ! -e "$TEST_ROOT/release-reading-power" ] || break
        sleep .01
    done
    [ -e "$TEST_ROOT/release-reading-power" ]
fi
''')
        self.script('android-shell.sh', '''
[ "$1" = --expect-init ] && [ "$3" = -- ]
cmp -s "$2" "$TEST_ROOT/run/init.identity"
shift 3
printf '%s\n' "$*" >>"$TEST_ROOT/guest-queries"
case "$1:$2" in
    /system/bin/getprop:sys.kindle.exit_request)
        [ "${TEST_STALL_EXIT:-0}" != 1 ] || exec /bin/sleep 30
        echo 0 ;;
    /system/bin/getprop:sys.kindle.touch_epoch)
        [ "${TEST_STALL_TOUCH:-0}" != 1 ] || exec /bin/sleep 30
        count=0
        if [ -f "$TEST_ROOT/touch-count" ]; then count=$(cat "$TEST_ROOT/touch-count"); fi
        count=$((count + 1))
        echo "$count" >"$TEST_ROOT/touch-count"
        if [ "${TEST_STOP_AFTER_TOUCH:-0}" -gt 0 ] && [ "$count" -ge "$TEST_STOP_AFTER_TOUCH" ]; then
            touch "$TEST_READER/exit"
        fi
        echo 10 ;;
    *) exit 1 ;;
esac
''')
        for name in ['kindle-loop-cache', 'kindle-input-test']:
            path = self.root / name
            path.write_text('#!/bin/sh\nexit 0\n')
            path.chmod(0o700)
        self.process = None
        self.addCleanup(self.stop)
        self.env = dict(os.environ, A=str(self.root), TEST_ROOT=str(self.root), TEST_READER=str(self.reader),
                        READER_STATE_ROOT=str(self.root / 'state'), ANDROID_READER_HEADLESS='1',
                        ANDROID_READER_MEMORY_MB='384', ANDROID_READER_TEST_SECONDS='30',
                        TEST_REAL_BUSYBOX=shutil.which('busybox'), TEST_REAL_FLOCK=shutil.which('flock'),
                        PATH=str(self.scripts) + os.pathsep + os.environ['PATH'])

    def script(self, name, body):
        path = self.scripts / name
        path.write_text('#!/bin/sh\nset -eu\n' + body)
        path.chmod(0o700)

    def start(self, owner_source=None, **overrides):
        source = owner_source or (SOURCE / 'android-reader-session.sh').read_text()
        # Adapt only the two hardware-backed storage roots. The startup,
        # ownership, command policy and complete owner loop remain production.
        for original, replacement in [
                ('/var/local/android-framework.XXXXXX', '"$TEST_ROOT/android-framework.XXXXXX"'),
                ('CG=/sys/fs/cgroup/memory/wereader-android-$$', 'CG=$TEST_ROOT/cgroup/wereader-android-$$')]:
            self.assertEqual(source.count(original), 1)
            source = source.replace(original, replacement)
        path = self.scripts / 'android-reader-session.sh'
        path.write_text(source)
        self.log = self.root / 'owner.log'
        with self.log.open('w') as stream:
            self.process = subprocess.Popen(['sh', str(path), str(self.reader)], env=dict(self.env, **overrides),
                                            stdout=stream, stderr=subprocess.STDOUT)
        return self.process

    def stop(self):
        if self.process is not None:
            if self.process.poll() is None:
                self.process.terminate()
            self.process.wait(timeout=8)

    def await_state(self, value):
        deadline = time.monotonic() + 10
        while time.monotonic() < deadline:
            if (self.reader / 'state').read_text().strip() == value:
                return
            if self.process.poll() is not None:
                self.fail('Owner exited before state %s: %s' % (value, self.log.read_text()))
            time.sleep(.02)
        self.fail('Owner did not reach state %s: %s' % (value, self.log.read_text()))

    def phases(self):
        return [line.split('\t')[1] for line in (self.reader / 'startup-phases.tsv').read_text().splitlines()]

    def await_file(self, path):
        deadline = time.monotonic() + 10
        while time.monotonic() < deadline:
            if path.exists():
                return
            if self.process.poll() is not None:
                self.fail('Owner exited before %s: %s' % (path.name, self.log.read_text()))
            time.sleep(.02)
        self.fail('Owner did not create %s: %s' % (path.name, self.log.read_text()))

    def test_fixed_reading_workload_stops_and_reaches_recovery_boundary(self):
        self.start(TEST_STOP_AFTER_TOUCH='5')
        self.assertEqual(self.process.wait(timeout=12), 0, self.log.read_text())
        self.assertEqual((self.root / 'touch-count').read_text().strip(), '5')
        self.assertEqual(self.phases(), ['preparing', 'reading'])
        self.assertTrue((self.reader / 'recovered').exists(), self.log.read_text())

    def test_read_sleep_wake_states_are_published_once_per_transition(self):
        self.start()
        self.await_state('reading')
        (self.reader / 'asleep').touch()
        self.await_state('sleeping')
        (self.reader / 'asleep').unlink()
        self.await_state('reading')
        (self.reader / 'exit').touch()
        # As in the contended-publication case, a mid-iteration exit request
        # may be observed by the next managed-command lease check (status 1).
        self.assertIn(self.process.wait(timeout=5), (0, 1), self.log.read_text())
        self.assertEqual(self.phases(), ['preparing', 'reading', 'sleeping', 'reading'])
        self.assertTrue((self.reader / 'recovered').exists(), self.log.read_text())

    def test_recovery_revocation_preserves_the_recovery_writer_state(self):
        self.start()
        self.await_state('reading')
        (self.reader / 'recovery.requested').touch()
        (self.reader / 'state').write_text('restoring\n')
        (self.reader / 'asleep').touch()
        self.process.wait(timeout=8)
        self.assertEqual((self.reader / 'state').read_text(), 'restoring\n')
        self.assertTrue((self.reader / 'recovered').exists(), self.log.read_text())

    def test_contended_first_reading_write_retries_after_lock_release(self):
        import fcntl
        self.start(TEST_HOLD_BOOT='1')
        self.await_state('preparing')
        with (self.reader / 'control.lock').open('a') as lock:
            fcntl.flock(lock, fcntl.LOCK_EX)
            (self.root / 'release-boot').touch()
            self.await_file(self.reader / 'reading')
            self.assertEqual((self.reader / 'state').read_text(), 'preparing\n')
            fcntl.flock(lock, fcntl.LOCK_UN)
        self.await_state('reading')
        (self.reader / 'exit').touch()
        # Publication is mid-iteration: cancellation can reach either the next
        # loop condition (0) or the managed-command lease check (1).
        self.assertIn(self.process.wait(timeout=5), (0, 1), self.log.read_text())
        self.assertEqual(self.phases(), ['preparing', 'reading'])
        self.assertTrue((self.reader / 'recovered').exists(), self.log.read_text())

    def test_exit_between_reading_publication_and_touch_query_revokes_command(self):
        self.start(TEST_HOLD_READING_POWER='1')
        self.await_file(self.root / 'reading-power-held')
        self.assertEqual((self.reader / 'state').read_text(), 'reading\n')
        (self.reader / 'exit').touch()
        (self.root / 'release-reading-power').touch()
        self.assertEqual(self.process.wait(timeout=5), 1, self.log.read_text())
        self.assertFalse((self.root / 'touch-count').exists())
        self.assertNotIn('sys.kindle.touch_epoch', (self.root / 'guest-queries').read_text())
        self.assertEqual(self.phases(), ['preparing', 'reading'])
        self.assertTrue((self.reader / 'recovered').exists(), self.log.read_text())

    def test_stalled_exit_poll_leaves_the_actual_owner_through_its_exit_trap(self):
        self.start(TEST_STALL_EXIT='1')
        self.assertNotEqual(self.process.wait(timeout=12), 0, self.log.read_text())
        self.assertTrue((self.reader / 'recovered').exists(), self.log.read_text())

    def test_stalled_touch_poll_leaves_the_actual_owner_through_its_exit_trap(self):
        self.start(TEST_STALL_TOUCH='1')
        self.await_state('reading')
        self.assertNotEqual(self.process.wait(timeout=12), 0, self.log.read_text())
        self.assertTrue((self.reader / 'recovered').exists(), self.log.read_text())


if __name__ == '__main__':
    unittest.main()
