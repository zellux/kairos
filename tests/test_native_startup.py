"""Linux unprivileged execution of the real wrapper with native I/O adapters."""
import os
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import platform
import shutil
import subprocess
import tempfile
import time
import unittest

SOURCE = Path(__file__).resolve().parents[1] / 'host/kindle'


@unittest.skipUnless(platform.system() == 'Linux',
                     'Linux procfs process and boot identities are required')
class NativeStartupTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.scripts = self.root / 'scripts'
        self.scripts.mkdir()
        for name in ('android-common.sh', 'android-reader-common.sh',
                     'android-native-startup-common.sh', 'android-kairos-native-start.sh'):
            shutil.copy(SOURCE / name, self.scripts)
        self.launcher = subprocess.Popen(['sleep', '30'])
        self.owner = subprocess.Popen(['sleep', '30'])
        self.children = [self.launcher, self.owner]
        self.addCleanup(self.stop_children)
        self.reader = self.root / 'state/wereader-session.ABC123'
        self.reader.mkdir(parents=True)
        (self.root / 'run/reader.lock').mkdir(parents=True)
        (self.root / 'run/reader.lock/session').write_text(str(self.reader) + '\n')
        (self.reader / 'boot.id').write_text(Path('/proc/sys/kernel/random/boot_id').read_text())
        fields = Path('/proc/%d/stat' % self.owner.pid).read_text().rsplit(') ', 1)[1].split()
        (self.reader / 'owner').write_text('%d %s\n' % (self.owner.pid, fields[19]))
        (self.reader / 'profile').write_text('kairos\n')
        (self.root / 'kairos-startup.png').write_bytes(b'fixture; renderer is replaced')
        with (self.scripts / 'android-native-startup-common.sh').open('a') as stream:
            stream.write('''
# Native process-discovery/render adapters only; wrapper and lease logic stay real.
native_find_launcher() { native_pid=$TEST_NATIVE_PID; native_stamp=$(process_start_time "$native_pid"); }
native_launcher_pid() { [ "$1" = "$TEST_NATIVE_PID" ]; }
native_draw_waiting() { echo drawn >>"$TEST_ROOT/draws"; }
''')
        (self.scripts / 'android-reader.sh').write_text('''#!/bin/sh
set -eu
. "$(dirname "$0")/android-common.sh"
. "$(dirname "$0")/android-reader-common.sh"
. "$(dirname "$0")/android-native-startup-common.sh"
R=$(cat "$RUN/reader.lock/session")
if [ "${TEST_ORDINARY:-0}" = 0 ] && [ ! -f "$R/native.launcher" ]; then native_register "$R"; fi
''')
        (self.scripts / 'android-reader.sh').chmod(0o755)
        (self.scripts / 'lipc-get-prop').write_text('#!/bin/sh\necho active\n')
        (self.scripts / 'lipc-get-prop').chmod(0o755)
        self.env = dict(os.environ, A=str(self.root), READER_STATE_ROOT=str(self.root / 'state'),
                        TEST_ROOT=str(self.root), TEST_NATIVE_PID=str(self.launcher.pid),
                        PATH=str(self.scripts) + os.pathsep + os.environ['PATH'])

    def stop_children(self):
        for process in self.children:
            if process.poll() is None:
                process.terminate()
            process.wait(timeout=5)

    def start(self, **overrides):
        process = subprocess.Popen(['sh', str(self.scripts / 'android-kairos-native-start.sh')],
                                   env=dict(self.env, **overrides), stdout=subprocess.DEVNULL,
                                   stderr=subprocess.DEVNULL)
        self.children.append(process)
        return process

    def await_draw(self):
        for _ in range(100):
            if (self.root / 'draws').exists():
                return
            time.sleep(.02)
        self.fail('Native waiting page was never requested')

    def await_native_handoff(self):
        for _ in range(100):
            if (self.reader / 'native.handoff').exists():
                return
            time.sleep(.02)
        self.fail('Native wrapper did not acknowledge handoff')

    def test_visible_wait_and_release(self):
        process = self.start()
        self.await_draw()
        self.assertIsNone(process.poll())
        self.assertFalse((self.reader / 'native.handoff').exists())
        (self.reader / 'controls.ready').touch()
        time.sleep(.15)
        self.assertIsNone(process.poll())
        self.assertFalse((self.reader / 'native.handoff').exists())
        (self.reader / 'native.foreground.ready').touch()
        self.await_native_handoff()
        self.assertTrue((self.reader / 'native.retained').exists())
        self.assertIsNone(process.poll())
        (self.reader / 'native.release').touch()
        self.assertEqual(process.wait(timeout=5), 0)
        self.assertTrue((self.reader / 'native.handoff').exists())
        self.assertFalse((self.reader / 'exit').exists())

    def test_duplicate_joins_without_drawing_or_replacing_identity(self):
        first = self.start()
        self.await_draw()
        identity = (self.reader / 'native.shell').read_text()
        second = self.start()
        time.sleep(.2)
        self.assertIsNone(second.poll())
        (self.reader / 'controls.ready').touch()
        (self.reader / 'native.foreground.ready').touch()
        self.assertEqual(second.wait(timeout=5), 0)
        self.assertIsNone(first.poll())
        (self.reader / 'native.release').touch()
        self.assertEqual(first.wait(timeout=5), 0)
        self.assertEqual((self.reader / 'native.shell').read_text(), identity)
        self.assertEqual((self.root / 'draws').read_text(), 'drawn\n')

    def test_existing_ordinary_session_is_not_covered(self):
        process = self.start(TEST_ORDINARY='1')
        self.assertEqual(process.wait(timeout=5), 0)
        self.assertFalse((self.root / 'draws').exists())
        self.assertFalse((self.reader / 'exit').exists())

    def test_abandoned_native_launcher_cancels_startup(self):
        process = self.start()
        self.await_draw()
        self.launcher.terminate()
        self.launcher.wait(timeout=5)
        self.assertNotEqual(process.wait(timeout=5), 0)
        self.assertTrue((self.reader / 'exit').exists())
        self.assertFalse((self.reader / 'native.handoff').exists())

    def request_handoff(self, registered=True, seconds='30'):
        if registered:
            self.shell = subprocess.Popen(['sleep', seconds])
            self.children.append(self.shell)
            for name, process in [('native.launcher', self.launcher), ('native.shell', self.shell)]:
                fields = Path('/proc/%d/stat' % process.pid).read_text().rsplit(') ', 1)[1].split()
                (self.reader / name).write_text('%d %s\n' % (process.pid, fields[19]))
        process = subprocess.Popen(['sh', '-c', '''
set -eu
. "$1/android-common.sh"
. "$1/android-reader-common.sh"
. "$1/android-native-startup-common.sh"
# The host fixture need not have the Kindle BusyBox usleep applet.
busybox() { [ "$1" = usleep ]; sleep .05; }
native_request_handoff "$2"
''', 'handoff-fixture', str(self.scripts), str(self.reader)], env=self.env)
        self.children.append(process)
        return process

    def await_handoff_request(self, process):
        for _ in range(100):
            if (self.reader / 'native.foreground.ready').exists():
                return
            self.assertIsNone(process.poll())
            time.sleep(.02)
        self.fail('Foreground did not request native handoff')

    def test_foreground_request_waits_for_release_and_both_native_identities(self):
        process = self.request_handoff()
        self.await_handoff_request(process)
        self.assertIsNone(process.poll())
        (self.reader / 'native.handoff').touch()
        time.sleep(.1)
        self.assertIsNone(process.poll())
        self.launcher.terminate()
        self.launcher.wait(timeout=5)
        time.sleep(.1)
        self.assertIsNone(process.poll())
        self.shell.terminate()
        self.shell.wait(timeout=5)
        self.assertEqual(process.wait(timeout=5), 0)

    def test_foreground_request_rejects_cancelled_lease(self):
        process = self.request_handoff()
        self.await_handoff_request(process)
        (self.reader / 'exit').touch()
        self.assertNotEqual(process.wait(timeout=5), 0)
        self.assertFalse((self.reader / 'native.handoff').exists())

    def test_foreground_request_rejects_native_loss_before_release(self):
        process = self.request_handoff()
        self.await_handoff_request(process)
        self.launcher.terminate()
        self.launcher.wait(timeout=5)
        self.assertNotEqual(process.wait(timeout=5), 0)

    def test_foreground_request_keeps_ordinary_startup_without_native_metadata(self):
        process = self.request_handoff(registered=False)
        self.assertEqual(process.wait(timeout=5), 0)
        self.assertFalse((self.reader / 'native.foreground.ready').exists())

    def test_foreground_request_rejects_partial_native_metadata(self):
        (self.reader / 'native.shell').write_text('bad identity\n')
        process = self.request_handoff(registered=False)
        self.assertNotEqual(process.wait(timeout=5), 0)
        self.assertFalse((self.reader / 'native.foreground.ready').exists())

    def test_retained_handoff_accepts_live_identities_without_releasing_them(self):
        process = self.request_handoff()
        self.await_handoff_request(process)
        (self.reader / 'native.retained').touch()
        (self.reader / 'native.handoff').touch()
        self.assertEqual(process.wait(timeout=5), 0)
        self.assertIsNone(self.launcher.poll())
        self.assertIsNone(self.shell.poll())

    def test_native_wrapper_keeps_waiting_after_reading_exit_request(self):
        process = self.start()
        self.await_draw()
        (self.reader / 'controls.ready').touch()
        (self.reader / 'native.foreground.ready').touch()
        self.await_native_handoff()
        (self.reader / 'exit').touch()
        time.sleep(.15)
        self.assertIsNone(process.poll())
        (self.reader / 'native.release').touch()
        self.assertEqual(process.wait(timeout=5), 0)

    def test_foreground_request_deadline_preserves_live_native_processes(self):
        # All lease/caller processes outlive the production 30-second deadline.
        # A natural sleeper exit must not masquerade as deadline enforcement.
        for name in ('owner', 'launcher'):
            old = getattr(self, name)
            old.terminate()
            old.wait(timeout=5)
            replacement = subprocess.Popen(['sleep', '60'])
            self.children.append(replacement)
            setattr(self, name, replacement)
        fields = Path('/proc/%d/stat' % self.owner.pid).read_text().rsplit(') ', 1)[1].split()
        (self.reader / 'owner').write_text('%d %s\n' % (self.owner.pid, fields[19]))
        self.env['TEST_NATIVE_PID'] = str(self.launcher.pid)
        started = time.monotonic()
        process = self.request_handoff(seconds='60')
        self.await_handoff_request(process)
        self.assertNotEqual(process.wait(timeout=35), 0)
        elapsed = time.monotonic() - started
        self.assertGreaterEqual(elapsed, 28)
        self.assertLess(elapsed, 35)
        for survivor in (self.owner, self.launcher, self.shell):
            self.assertIsNone(survivor.poll())
        self.assertFalse((self.reader / 'native.handoff').exists())
        self.assertFalse((self.reader / 'exit').exists())

    def foreground_flow(self, cover_fails=False):
        if not shutil.which('flock'):
            self.skipTest('The complete foreground fixture requires host flock')
        if cover_fails:
            # A legacy caller releases before pause and still needs the cover.
            native = subprocess.Popen(['sleep', '30'])
            self.children.append(native)
            for name, process in [('native.launcher', self.launcher), ('native.shell', native)]:
                fields = Path('/proc/%d/stat' % process.pid).read_text().rsplit(') ', 1)[1].split()
                (self.reader / name).write_text('%d %s\n' % (process.pid, fields[19]))
        else:
            native = self.start()
            self.await_draw()
        (self.reader / 'controls.ready').touch()
        framework = self.root / 'android-framework.ABC123'
        framework.mkdir()
        (self.root / 'run/framework.lock').mkdir()
        (self.root / 'run/framework.lock/session').write_text(str(framework) + '\n')
        (self.root / 'run/init.identity').write_text('42 100\n')
        (framework / 'init.identity').write_text('42 100\n')
        (framework / 'power.original').write_text('0\n')
        (self.reader / 'framework.session').write_text(str(framework) + '\n')
        with (self.scripts / 'android-common.sh').open('a') as stream:
            stream.write('\ncontainer_running() { pid=42; }\n')
        with (self.scripts / 'android-native-startup-common.sh').open('a') as stream:
            stream.write('''
native_draw_waiting() {
    echo cover >>"$TEST_ROOT/trace"
    [ "${TEST_COVER_FAIL:-0}" = 0 ]
}
''')

        def adapter(name, body):
            path = self.scripts / name
            path.write_text('#!/bin/sh\nset -eu\n' + body)
            path.chmod(0o700)

        adapter('android-host-ui-common.sh', '''
host_ui_check() { echo preflight >>"$TEST_ROOT/trace"; }
host_ui_prepare() { echo prepared >>"$TEST_ROOT/trace"; }
host_ui_pause() { echo paused >>"$TEST_ROOT/trace"; }
''')
        adapter('id', '[ "$1" = -u ]; echo 0\n')
        adapter('setsid', '''
# The independent watchdog is covered elsewhere; do not spawn it here.
if [ "$1" = sh ]; then exit 0; fi
exec "$@"
''')
        adapter('busybox', '''
case "$1" in
    timeout) shift 2; exec "$@" ;;
    flock) shift; exec "$TEST_REAL_FLOCK" "$@" ;;
    usleep) exec sleep .05 ;;
    stat) case "$3" in %t|%T) echo 1 ;; %s) echo 8629248 ;; *) exit 1 ;; esac ;;
    dd)
        for argument; do case "$argument" in of=*) printf saved >"${argument#of=}" ;; esac; done
        echo saved >>"$TEST_ROOT/trace" ;;
    *) exit 1 ;;
esac
''')
        adapter('android-shell.sh', '''
case "$1" in
    /system/bin/getprop)
        case "$2" in
            sys.kindle.headless) echo 1 ;;
            sys.kindle.frames) if [ -e "$TEST_ROOT/display-on" ]; then echo 1; else echo 0; fi ;;
            sys.kindle.display) echo 0 ;;
            sys.kindle.controls) echo ready ;;
            sys.kindle.controls_tick) echo 1 ;;
            sys.kindle.exit_request) echo 1 ;;
            init.svc.reader-controls) echo running ;;
            *) exit 1 ;;
        esac ;;
    /system/bin/setprop)
        if [ "$2:$3" = sys.kindle.display:1 ]; then
            echo display-on >>"$TEST_ROOT/trace"; touch "$TEST_ROOT/display-on"
        fi ;;
    /system/bin/stat) echo 0:1004:660 ;;
    /system/bin/sh)
        case "$3" in *mknod*) echo exposed >>"$TEST_ROOT/trace" ;; esac ;;
    /system/bin/dumpsys|/system/bin/input|/system/bin/wm|/system/bin/service) : ;;
    *) exit 1 ;;
esac
''')
        adapter('android-foreground-recover.sh', 'touch "$2/done"; echo recovered >>"$TEST_ROOT/trace"\n')
        for name in ('xrefresh', 'fbink', 'kindle-input-test'):
            path = self.root / name
            path.write_text('#!/bin/sh\necho "input:$1" >>"$TEST_ROOT/trace"\n')
            path.chmod(0o700)
        source = (SOURCE / 'android-foreground-test.sh').read_text()
        replacements = [
            ('case "$FRAMEWORK" in /var/local/android-framework.*)',
             'case "$FRAMEWORK" in "$TEST_ROOT"/android-framework.*)'),
            ('mktemp -d /var/local/android-foreground.XXXXXX',
             'mktemp -d "$TEST_ROOT/android-foreground.XXXXXX"'),
            ('[ -x /usr/bin/xrefresh ] && [ -x /mnt/us/libkh/bin/fbink ]',
             '[ -x "$A/xrefresh" ] && [ -x "$A/fbink" ]'),
        ]
        for original, replacement in replacements:
            self.assertEqual(source.count(original), 1)
            source = source.replace(original, replacement)
        path = self.scripts / 'android-foreground-test.sh'
        path.write_text(source)
        with (self.root / 'foreground.log').open('w') as output:
            process = subprocess.Popen(['sh', str(path), '--managed', str(self.reader), str(framework)],
                                       env=dict(self.env, TEST_COVER_FAIL='1' if cover_fails else '0',
                                                TEST_REAL_FLOCK=shutil.which('flock')),
                                       stdout=output, stderr=subprocess.STDOUT)
        self.children.append(process)
        self.await_handoff_request(process)
        trace = (self.root / 'trace').read_text().splitlines()
        self.assertIn('input:--expect-held', trace)
        if cover_fails:
            self.assertNotIn('paused', trace)
            (self.reader / 'native.handoff').touch()
            native.terminate()
            native.wait(timeout=5)
            self.launcher.terminate()
            self.launcher.wait(timeout=5)
        else:
            self.await_native_handoff()
            self.assertIsNone(native.poll())
            self.assertIsNone(self.launcher.poll())
        result = process.wait(timeout=8)
        trace = (self.root / 'trace').read_text().splitlines()
        if cover_fails:
            self.assertNotEqual(result, 0)
            self.assertNotIn('display-on', trace)
        else:
            self.assertEqual(result, 0, (self.root / 'foreground.log').read_text())
        ordered = ['prepared', 'exposed', 'input:--expect-held', 'paused', 'saved']
        if cover_fails:
            ordered.append('cover')
        else:
            self.assertNotIn('cover', trace)
        if not cover_fails:
            ordered.append('display-on')
        ordered.append('recovered')
        positions = [trace.index(item) for item in ordered]
        self.assertEqual(positions, sorted(positions), trace)
        if not cover_fails:
            self.assertIsNone(native.poll())
            # SH_Integration waits for and reaps its child. Without a concurrent
            # parent wait, this fixture leaves a zombie with the same procfs
            # identity until after the release check, unlike the real caller.
            with ThreadPoolExecutor(max_workers=1) as parent:
                reaped = parent.submit(native.wait, timeout=15)
                released = subprocess.run(['sh', '-c', '''
set -eu
. "$1/android-common.sh"
. "$1/android-reader-common.sh"
READER=$2
reader_layer_path() { case "$1" in "$TEST_ROOT"/android-foreground.??????) return 0 ;; *) return 1 ;; esac; }
reader_release_native
''', 'release-fixture', str(self.scripts), str(self.reader)], env=self.env, timeout=12,
                                          capture_output=True, text=True)
                self.assertEqual(released.returncode, 0, released.stderr)
                self.assertEqual(reaped.result(timeout=2), 0)
            self.assertIsNone(self.launcher.poll())

    def test_foreground_retains_native_caller_through_display_and_recovery(self):
        self.foreground_flow()

    def test_foreground_cover_failure_recovers_before_enabling_display(self):
        self.foreground_flow(cover_fails=True)


if __name__ == '__main__':
    unittest.main()
