"""Execute the real bootstrap against guest-service fixtures, without a device."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ANDROID = Path(__file__).resolve().parents[1]


class ReaderProfileTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.scripts = self.root / 'scripts'
        self.scripts.mkdir()
        self.reader = self.root / 'reader'
        self.reader.mkdir()
        (self.root / 'run').mkdir()
        self.cg = self.root / 'cgroup'
        self.cg.mkdir()
        (self.cg / 'memory.oom_control').write_text('oom_kill 0\n')
        self.commands = self.root / 'commands'
        shutil.copy(ANDROID / 'host/kindle/android-reader-boot.sh', self.scripts)
        self.script('android-common.sh', '''
A=$TEST_ROOT
RUN=$A/run
container_running() {
    echo validation >>"$TEST_ROOT/outer-validations"
    [ -f "$RUN/init.identity" ] || return 1
    pid=1
}
android_phase() { echo "$2" >>"$TEST_ROOT/phases"; }
''')
        common = (ANDROID / 'host/kindle/android-reader-common.sh').read_text()
        self.script('android-reader-common.sh', common + '\nreader_lease_alive() { return 0; }\n')
        self.script('android-start.sh', 'echo fixture >"$A/run/init.identity"\n')
        self.script('android-network-start.sh', 'exit 0\n')
        self.script('android-eink-settings.sh', 'echo EINK_FIXTURE_PASS\n')
        self.script('busybox', '''
test "$1" = timeout
shift 2
exec "$@"
''')
        self.script('sleep', 'exit 0\n')
        self.script('setprop', '''
printf 'setprop %s %s\\n' "$1" "$2" >>"$TEST_ROOT/guest-commands"
[ "${TEST_FAIL_PROPERTY:-}" != "$1" ] || exit 1
''')
        self.script('getprop', '''
printf 'getprop %s\\n' "$1" >>"$TEST_ROOT/guest-commands"
[ "${TEST_FAIL_GETPROP:-}" != "$1" ] || exit 1
if [ "${TEST_PENDING_PROPERTY:-}" = "$1" ]; then echo pending; exit 0; fi
case "$1" in
 sys.kindle.bootstrap_version) echo "${TEST_BOOTSTRAP_CAPABILITY:-0}" ;;
 sys.boot_completed) echo 1 ;;
 sys.kindle.storage_probe|sys.kindle.network_ready|sys.kindle.launch_probe) echo pass ;;
 sys.kindle.controls) echo ready ;;
 *) exit 1 ;;
esac
''')
        self.script('service', '''
printf 'service %s %s\\n' "$1" "$2" >>"$TEST_ROOT/guest-commands"
if [ "${TEST_MISSING_SERVICE:-}" = "$2" ]; then echo "$2: not found"; else echo "$2: found"; fi
''')
        self.script('android-shell.sh', '''
echo entry >>"$TEST_ROOT/entries"
echo validation >>"$TEST_ROOT/wrapper-validations"
if [ "${TEST_ALLOW_LEGACY:-0}" = 0 ]; then
    [ "$1" = --expect-init ] && [ "$2" = "$TEST_ROOT/framework/init.identity" ] && [ "$3" = -- ]
    cmp -s "$2" "$TEST_ROOT/run/init.identity"
    shift 3
fi
printf '%s\\n' "$*" >>"$TEST_ROOT/commands"
case "$1:$2" in
 /system/bin/sh:-c)
   case "$3" in *'cp /system/framework/'*) ;; *) shift 2; exec sh -c "$@" ;; esac ;;
 /system/bin/service:check) echo "$3: found" ;;
 /system/bin/getprop:*) shift; exec getprop "$@" ;;
 /system/bin/cmd:package)
   if [ "$3" = resolve-activity ]; then
     echo "${TEST_HOME:-com.android.launcher/com.android.launcher2.Launcher}"
     exit 0
   fi
   [ "$3:$4:$5:$6" = list:packages:--user:0 ]
   if [ "${TEST_MISSING:-0}" = 0 ]; then echo "package:$7"; fi
   if [ "${TEST_PREFIX_ONLY:-0}" = 1 ]; then echo "package:$7.extra"; fi ;;
 /system/bin/pm:install) echo Success ;;
 /system/bin/logcat:*)
   if [ "$PROFILE" = kairos ]; then
     echo 'Displayed org.kairos.launcher/.LauncherActivity: +1s'
   elif [ "${TEST_SPLASH_ONLY:-0}" = 1 ]; then
     echo 'Displayed com.tencent.weread.eink/com.tencent.weread.LauncherActivity: +1s'
   else
     echo 'Displayed com.tencent.weread.eink/.ReaderActivity: +1s'
   fi ;;
 /system/bin/dumpsys:*)
   if [ "$PROFILE" = kairos ]; then
     echo 'mResumedActivity org.kairos.launcher/.LauncherActivity'
   else
     echo 'mResumedActivity com.tencent.weread.eink/.ReaderActivity'
   fi ;;
esac
''')

    def script(self, name, body):
        path = self.scripts / name
        path.write_text('#!/bin/sh\nset -eu\n' + body)
        path.chmod(0o755)

    def boot(self, profile, **overrides):
        env = dict(os.environ, TEST_ROOT=str(self.root), PROFILE=profile, APK='',
                   PATH=str(self.scripts) + os.pathsep + os.environ['PATH'], **overrides)
        framework = self.root / 'framework'
        framework.mkdir()
        result = subprocess.run(['sh', str(self.scripts / 'android-reader-boot.sh'),
                                 str(self.reader), str(framework), str(self.cg)],
                                env=env, capture_output=True, text=True, timeout=20)
        commands = self.commands.read_text() if self.commands.exists() else ''
        return result, commands

    def test_kairos_starts_without_staging_or_installing_weread(self):
        result, commands = self.boot('kairos', ANDROID_READER_HOME='explicit')
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn('ctl.start kairos-launch', commands)
        self.assertIn('setprop sys.kindle.profile kairos', (self.root / 'guest-commands').read_text())
        self.assertIn('setprop sys.kindle.prefer_home 0', (self.root / 'guest-commands').read_text())
        self.assertEqual((self.reader / 'reading-experiment-profile.txt').read_text(),
                         'boot_random=0\nfonts_random=0\nrgb565=1\n')
        self.assertNotIn('com.tencent.weread', commands)
        self.assertNotIn('pm install', commands)
        self.assertTrue((self.reader / 'app.ready').exists())

    def test_setup_is_ordered_and_uses_one_container_entry(self):
        result, _ = self.boot('kairos', ANDROID_READER_HOME='explicit')
        self.assertEqual(result.returncode, 0, result.stderr)
        commands = (self.root / 'guest-commands').read_text().splitlines()
        self.assertEqual(commands[:5], [f'setprop config.disable_{name} true' for name in
                                       ['networktime', 'bluetooth', 'location', 'cameraservice', 'otadexopt']])
        zygote = commands.index('setprop ctl.start zygote')
        self.assertEqual(commands[zygote - 1], 'setprop ctl.start gatekeeperd')
        self.assertLess(commands.index('setprop sys.kindle.profile kairos'), zygote)
        self.assertLess(commands.index('setprop sys.kindle.frames 0'), zygote)
        self.assertEqual(commands[zygote + 1:zygote + 6], [f'service check {name}' for name in
                                               ['activity', 'package', 'power', 'display', 'window']])
        # Count actual android-shell invocations, not newlines in a shell batch.
        entries = (self.root / 'entries').read_text().splitlines()
        self.assertEqual(len(entries), 21)

    def test_integrated_kairos_uses_one_process_for_storage_settings_and_network(self):
        result, commands = self.boot('kairos', TEST_BOOTSTRAP_CAPABILITY='1', ANDROID_READER_BOOTSTRAP='integrated', ANDROID_READER_HOME='explicit')
        self.assertEqual(result.returncode, 0, result.stderr)
        guest = (self.root / 'guest-commands').read_text()
        self.assertIn('setprop sys.kindle.bootstrap_mode integrated', guest)
        self.assertIn('setprop ctl.start reader-controls', guest)
        self.assertNotIn('setprop ctl.start boot-probe', guest)
        self.assertNotIn('ctl.start reader-network', commands)
        self.assertNotIn('getprop sys.kindle.network_ready', commands)
        self.assertEqual(len((self.root / 'entries').read_text().splitlines()), 17)
        self.assertIn('source=reader-controls', (self.reader / 'settings.log').read_text())

    def test_fast_property_waits_share_one_checked_entry_each(self):
        result, commands = self.boot('kairos', TEST_BOOTSTRAP_CAPABILITY='1',
                                     ANDROID_READER_BOOTSTRAP='integrated', ANDROID_READER_POLL='fast', ANDROID_READER_HOME='explicit')
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertTrue((self.reader / 'app.ready').exists())
        self.assertIn('getprop sys.kindle.controls', (self.root / 'guest-commands').read_text())
        self.assertEqual(len((self.root / 'entries').read_text().splitlines()), 17)
        self.assertEqual(len((self.root / 'wrapper-validations').read_text().splitlines()), 17)
        self.assertNotIn('/system/bin/getprop sys.boot_completed', commands)

    def test_fast_wait_timeout_does_not_publish_storage_readiness(self):
        result, _ = self.boot('kairos', ANDROID_READER_POLL='fast',
                               TEST_PENDING_PROPERTY='sys.kindle.storage_probe')
        self.assertNotEqual(result.returncode, 0)
        self.assertIn('timed out: sys.kindle.storage_probe', result.stderr)
        self.assertNotIn('storage.ready', (self.root / 'phases').read_text())
        self.assertFalse((self.reader / 'app.ready').exists())

    def test_fast_wait_command_failure_is_not_treated_as_readiness(self):
        result, _ = self.boot('kairos', ANDROID_READER_POLL='fast',
                               TEST_FAIL_GETPROP='sys.boot_completed')
        self.assertNotEqual(result.returncode, 0)
        self.assertNotIn('boot.completed', (self.root / 'phases').read_text())
        self.assertFalse((self.reader / 'app.ready').exists())

    def test_unknown_poll_mode_fails_before_guest_mutation(self):
        result, commands = self.boot('kairos', ANDROID_READER_POLL='unknown')
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(commands, '')

    def test_preferred_kairos_home_skips_extra_launch_but_verifies_real_window(self):
        result, commands = self.boot('kairos', ANDROID_READER_HOME='reuse',
                                     TEST_HOME='org.kairos.launcher/.LauncherActivity')
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertNotIn('ctl.start kairos-launch', commands)
        self.assertNotIn('getprop sys.kindle.launch_probe', commands)
        self.assertIn('/system/bin/logcat', commands)
        self.assertIn('/system/bin/dumpsys activity activities', commands)
        self.assertIn('app.home.reused', (self.root / 'phases').read_text())
        self.assertIn('setprop sys.kindle.prefer_home 1', (self.root / 'guest-commands').read_text())
        self.assertEqual((self.reader / 'home-resolved.txt').read_text(), 'org.kairos.launcher/.LauncherActivity\n')
        self.assertEqual((self.reader / 'home-profile.txt').read_text(), 'home_reused=1\n')

    def test_nonpreferred_home_keeps_explicit_launch(self):
        result, commands = self.boot('kairos', ANDROID_READER_HOME='reuse',
                                     TEST_HOME='org.kairos.launcher/.LauncherActivity.extra')
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn('ctl.start kairos-launch', commands)
        self.assertEqual((self.reader / 'home-profile.txt').read_text(), 'home_reused=0\n')

    def test_weread_never_reuses_kairos_home_as_reader_readiness(self):
        result, commands = self.boot('weread', ANDROID_READER_HOME='reuse',
                                     TEST_HOME='org.kairos.launcher/.LauncherActivity')
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn('ctl.start reader-launch', commands)
        self.assertNotIn('resolve-activity', commands)

    def test_unknown_home_mode_fails_before_guest_mutation(self):
        result, commands = self.boot('kairos', ANDROID_READER_HOME='unknown')
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(commands, '')

    def test_matching_runtime_defaults_to_integrated_bootstrap(self):
        result, commands = self.boot('kairos', TEST_BOOTSTRAP_CAPABILITY='1')
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn('bootstrap=integrated', (self.reader / 'bootstrap-profile.txt').read_text())
        self.assertNotIn('ctl.start reader-network', commands)

    def test_legacy_polling_remains_an_explicit_rollback(self):
        result, commands = self.boot('kairos', ANDROID_READER_POLL='legacy')
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn('/system/bin/getprop sys.boot_completed', commands)
        self.assertNotIn('remaining=$(($3 * 5))', commands)

    def test_reading_experiments_are_explicit_and_set_before_zygote(self):
        result, _ = self.boot('weread', ANDROID_READER_BOOT_RANDOM='1',
                               ANDROID_READER_FONTS_RANDOM='1', ANDROID_READER_RGB565='1')
        self.assertEqual(result.returncode, 0, result.stderr)
        commands = (self.root / 'guest-commands').read_text().splitlines()
        for prop in ('dalvik.vm.kindle.boot_random', 'dalvik.vm.kindle.fonts_random',
                     'sys.kindle.reader_rgb565'):
            self.assertLess(commands.index('setprop ' + prop + ' 1'), commands.index('setprop ctl.start zygote'))
        self.assertEqual((self.reader / 'reading-experiment-profile.txt').read_text(),
                         'boot_random=1\nfonts_random=1\nrgb565=1\n')

    def test_invalid_reading_experiment_flag_fails_before_guest_mutation(self):
        result, commands = self.boot('weread', ANDROID_READER_RGB565='true')
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(commands, '')

    def test_reader_defaults_enable_only_rgb565_before_zygote(self):
        result, _ = self.boot('weread')
        self.assertEqual(result.returncode, 0, result.stderr)
        commands = (self.root / 'guest-commands').read_text().splitlines()
        zygote = commands.index('setprop ctl.start zygote')
        for prop, value in (('dalvik.vm.kindle.boot_random', '0'),
                            ('dalvik.vm.kindle.fonts_random', '0'),
                            ('sys.kindle.reader_rgb565', '1')):
            self.assertLess(commands.index('setprop ' + prop + ' ' + value), zygote)

    def test_rgb565_can_be_explicitly_disabled_without_other_experiments(self):
        result, _ = self.boot('weread', ANDROID_READER_RGB565='0')
        self.assertEqual(result.returncode, 0, result.stderr)
        commands = (self.root / 'guest-commands').read_text().splitlines()
        self.assertLess(commands.index('setprop sys.kindle.reader_rgb565 0'),
                        commands.index('setprop ctl.start zygote'))
        self.assertEqual((self.reader / 'reading-experiment-profile.txt').read_text(),
                         'boot_random=0\nfonts_random=0\nrgb565=0\n')

    def test_matching_preferred_home_is_reused_by_default(self):
        result, commands = self.boot('kairos', TEST_HOME='org.kairos.launcher/.LauncherActivity')
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertNotIn('ctl.start kairos-launch', commands)
        self.assertIn('home_reused=1', (self.reader / 'home-profile.txt').read_text())
        self.assertIn('setprop sys.kindle.prefer_home 1', (self.root / 'guest-commands').read_text())

    def test_integrated_weread_still_requires_network_readiness(self):
        result, commands = self.boot('weread', TEST_BOOTSTRAP_CAPABILITY='1', ANDROID_READER_BOOTSTRAP='integrated')
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn('getprop sys.kindle.network_ready', (self.root / 'guest-commands').read_text())
        self.assertNotIn('ctl.start reader-network', commands)

    def test_explicit_legacy_mode_remains_available_on_new_runtime(self):
        result, commands = self.boot('kairos', TEST_BOOTSTRAP_CAPABILITY='1', ANDROID_READER_BOOTSTRAP='legacy')
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn('setprop sys.kindle.bootstrap_mode legacy', (self.root / 'guest-commands').read_text())
        self.assertIn('ctl.start reader-network', commands)

    def test_forced_integrated_mode_rejects_an_old_runtime(self):
        result, commands = self.boot('kairos', ANDROID_READER_BOOTSTRAP='integrated')
        self.assertNotEqual(result.returncode, 0)
        self.assertNotIn('setprop ctl.start reader-controls', (self.root / 'guest-commands').read_text())
        self.assertFalse((self.reader / 'app.ready').exists())

    def test_setup_failure_does_not_start_zygote_or_accept_readiness(self):
        result, _ = self.boot('kairos', TEST_FAIL_PROPERTY='sys.kindle.profile')
        self.assertNotEqual(result.returncode, 0)
        commands = (self.root / 'guest-commands').read_text()
        self.assertNotIn('setprop ctl.start zygote', commands)
        self.assertFalse((self.reader / 'app.ready').exists())

    def test_every_java_service_is_required(self):
        result, _ = self.boot('kairos', TEST_MISSING_SERVICE='display')
        self.assertNotEqual(result.returncode, 0)
        self.assertNotIn('boot.completed', (self.root / 'phases').read_text())
        self.assertFalse((self.reader / 'app.ready').exists())

    def test_missing_kairos_fails_without_installing_the_staged_apk(self):
        result, commands = self.boot('kairos', TEST_MISSING='1')
        self.assertNotEqual(result.returncode, 0)
        self.assertIn('Kairos is missing', result.stderr)
        self.assertNotIn('pm install', commands)
        self.assertNotIn('ctl.start kairos-launch', commands)
        self.assertFalse((self.reader / 'app.ready').exists())

    def test_package_query_requires_an_exact_installed_package(self):
        result, commands = self.boot('kairos', TEST_MISSING='1', TEST_PREFIX_ONLY='1')
        self.assertNotEqual(result.returncode, 0)
        self.assertIn('cmd package list packages --user 0 org.kairos.launcher', commands)
        self.assertNotIn('pm path', commands)
        self.assertNotIn('ctl.start kairos-launch', commands)

    def test_weread_profile_retains_original_install_and_launch(self):
        result, commands = self.boot('weread', TEST_MISSING='1')
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn('pm install -r --abi armeabi-v7a', commands)
        self.assertIn('ctl.start reader-launch', commands)
        self.assertNotIn('ctl.start kairos-launch', commands)

    def test_weread_splash_is_not_accepted_as_content(self):
        result, _ = self.boot('weread', TEST_SPLASH_ONLY='1')
        self.assertNotEqual(result.returncode, 0)
        self.assertFalse((self.reader / 'app.ready').exists())

    def test_unknown_profile_fails_before_guest_mutation(self):
        result, commands = self.boot('unknown')
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(commands, '')


if __name__ == '__main__':
    unittest.main()
