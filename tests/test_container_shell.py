"""Execute the real namespace wrapper against identity and exec adapters."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest


class ContainerShellTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)
        self.run = self.root / 'run'
        self.run.mkdir()
        (self.run / 'init.identity').write_text('42 100\n')
        self.expected = self.root / 'expected.identity'
        self.expected.write_text('42 100\n')
        source = Path(__file__).resolve().parents[1] / 'host/kindle/android-shell.sh'
        shutil.copy(source, self.root)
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
        box.write_text('#!/bin/sh\nprintf "%s\\n" "$*" >"$TEST_ROOT/exec"\n')
        box.chmod(0o700)

    def execute(self, guarded=True, cli=False, arguments=None, **overrides):
        env = dict(os.environ, TEST_ROOT=str(self.root),
                   PATH=str(self.root) + os.pathsep + os.environ['PATH'], **overrides)
        env.pop('ANDROID_EXPECT_INIT_IDENTITY', None)
        if guarded and not cli:
            env['ANDROID_EXPECT_INIT_IDENTITY'] = str(self.expected)
        command = arguments or ['/system/bin/getprop', 'fixture']
        if cli:
            command = ['--expect-init', str(self.expected), '--'] + command
        return subprocess.run(['sh', str(self.root / 'android-shell.sh')] + command,
                              env=env, capture_output=True, text=True, timeout=5)

    def test_matching_identity_validates_once_before_exec(self):
        result = self.execute()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual((self.root / 'validations').read_text(), 'validation\n')
        command = (self.root / 'exec').read_text()
        self.assertIn('nsenter -t 42', command)
        self.assertIn('/system/bin/env -i', command)

    def test_changed_expected_identity_never_executes(self):
        self.expected.write_text('42 99\n')
        self.assertNotEqual(self.execute().returncode, 0)
        self.assertFalse((self.root / 'exec').exists())

    def test_missing_expected_identity_never_executes(self):
        self.expected.unlink()
        self.assertNotEqual(self.execute().returncode, 0)
        self.assertFalse((self.root / 'exec').exists())

    def test_dead_container_never_executes(self):
        self.assertNotEqual(self.execute(TEST_DEAD='1').returncode, 0)
        self.assertFalse((self.root / 'exec').exists())

    def test_replacement_during_validation_is_rejected(self):
        self.assertNotEqual(self.execute(TEST_REPLACE='1').returncode, 0)
        self.assertFalse((self.root / 'exec').exists())

    def test_diagnostics_still_validate_without_expected_identity(self):
        result = self.execute(guarded=False)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual((self.root / 'validations').read_text(), 'validation\n')

    def test_explicit_identity_option_is_consumed_before_guest_exec(self):
        result = self.execute(cli=True)
        self.assertEqual(result.returncode, 0, result.stderr)
        command = (self.root / 'exec').read_text()
        self.assertNotIn('--expect-init', command)
        self.assertIn('/system/bin/getprop fixture', command)
        self.assertEqual((self.root / 'validations').read_text(), 'validation\n')

    def test_explicit_stale_identity_never_executes(self):
        self.expected.write_text('42 99\n')
        self.assertNotEqual(self.execute(cli=True).returncode, 0)
        self.assertFalse((self.root / 'exec').exists())

    def test_incomplete_explicit_option_never_executes(self):
        for arguments in [['--expect-init'], ['--expect-init', str(self.expected), '--'],
                          ['--expect-init', str(self.expected), 'bad', '/system/bin/getprop'],
                          ['--expect-init', '', '--', '/system/bin/getprop']]:
            with self.subTest(arguments=arguments):
                self.assertNotEqual(self.execute(guarded=False, arguments=arguments).returncode, 0)
                self.assertFalse((self.root / 'exec').exists())


if __name__ == '__main__':
    unittest.main()
