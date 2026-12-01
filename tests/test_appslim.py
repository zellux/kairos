"""Offline contract tests for host/kindle/android-appslim.sh."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

SOURCE = Path(__file__).resolve().parents[1] / 'host/kindle/android-appslim.sh'

SAMPLE_DUMPSYS = """\
Activity Resolver Table:
  Non-Data Actions:
      android.intent.action.MAIN:
        1111111 com.example.reader/.MainActivity filter 2222222
        3333333 com.example.reader/com.xiaomi.mipush.sdk.FakePushActivity filter 4444444

Receiver Resolver Table:
  Non-Data Actions:
      android.intent.action.BOOT_COMPLETED:
        a111111 com.example.reader/com.xiaomi.push.service.receivers.NetworkStatusReceiver filter b111111
        a222222 com.example.reader/com.example.reader.network.NetworkChangeReceiver filter b222222
        a333333 com.example.reader/androidx.profileinstaller.ProfileInstallReceiver filter b333333
        a444444 com.example.reader/androidx.work.impl.background.systemalarm.RescheduleReceiver filter b444444
        a555555 com.example.reader/com.huawei.hms.support.api.push.PushReceiver filter b555555
        a666666 com.example.reader/com.xiaomi.mipush.sdk.PreDisabledReceiver filter b666666

Service Resolver Table:
  Non-Data Actions:
      com.google.firebase.MESSAGING_EVENT:
        c111111 com.example.reader/com.google.firebase.messaging.FirebaseMessagingService filter d111111
        c222222 com.example.reader/com.tencent.android.tpush.service.XGPushServiceV4$Inner filter d222222
        c333333 com.example.reader/.aidl.DBDataService filter d333333
        c444444 com.example.reader/com.example.reader.audio.AudioPlayService filter d444444

Registered ContentProviders:
  com.example.reader/com.google.firebase.iid.FirebaseInitProvider:
    Provider{eeeeeee com.example.reader/com.google.firebase.iid.FirebaseInitProvider}

Packages:
  Package [com.example.reader] (9999999):
    userId=10030
    lastUpdateTime={stamp}
    User 0: ceDataInode=123 installed=true hidden=false stopped=false notLaunched=false enabled=0
      disabledComponents:
        com.xiaomi.mipush.sdk.PreDisabledReceiver
"""

SECOND_PKG_DUMPSYS = """\
Receiver Resolver Table:
  Non-Data Actions:
      cn.jpush.android.intent.NOTIFICATION_RECEIVED:
        e111111 com.example.other/cn.jpush.android.service.PushReceiver filter f111111

Packages:
  Package [com.example.other] (8888888):
    lastUpdateTime=2026-12-01 10:00:00
"""


class AppslimTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)
        self.scripts = self.root / 'scripts'
        self.scripts.mkdir()
        self.container_state = self.root / 'data/system'
        self.container_state.mkdir(parents=True)
        self.dumpsys_dir = self.root / 'dumpsys'
        self.dumpsys_dir.mkdir()
        shutil.copy(SOURCE, self.scripts / 'android-appslim.sh')
        (self.scripts / 'android-appslim.sh').chmod(0o755)
        self.write_dumpsys('com.example.reader', '2026-12-01 09:00:00')
        (self.dumpsys_dir / 'com.example.other').write_text(SECOND_PKG_DUMPSYS)
        (self.root / 'packages.txt').write_text(
            'package:com.example.reader\npackage:com.example.other\npackage:org.kairos.launcher\n'
        )
        self._install_mock_shell()

    def write_dumpsys(self, pkg: str, stamp: str):
        (self.dumpsys_dir / pkg).write_text(SAMPLE_DUMPSYS.replace('{stamp}', stamp))

    def _install_mock_shell(self):
        shell = self.scripts / 'android-shell.sh'
        shell.write_text('''#!/bin/sh
set -eu
if [ "${1:-}" = --expect-init ]; then
    echo "expect-init:$2" >>"$TEST_ROOT/shell.calls"
    shift 3
fi
cmd=$1
shift
case "$cmd" in
    /system/bin/cmd)
        if [ "$1:$2:$3:$4" = "package:list:packages:-3" ]; then
            cat "$TEST_ROOT/packages.txt"
            exit 0
        fi
        exit 1 ;;
    /system/bin/dumpsys)
        [ "$1" = package ] || exit 1
        echo "dumpsys:$2" >>"$TEST_ROOT/shell.calls"
        cat "$TEST_ROOT/dumpsys/$2" ;;
    /system/bin/sh)
        [ "$1" = -c ] || exit 1
        code=$2
        shift 2
        if [ "${1:-}" = sh ]; then shift; fi
        # Rewrite /data/system paths to $TEST_ROOT/data/system and provide mock pm.
        PATH="$TEST_ROOT/mockbin:$PATH"
        export PATH
        rewritten=$(printf '%s' "$code" | sed "s|/data/system|$TEST_ROOT/data/system|g")
        if [ "$#" -gt 0 ]; then
            arg1=$(printf '%s' "$1" | sed "s|/data/system|$TEST_ROOT/data/system|g")
            shift
            sh -c "$rewritten" sh "$arg1" "$@"
        else
            sh -c "$rewritten" sh
        fi ;;
    *)
        exit 1 ;;
esac
''')
        shell.chmod(0o755)
        mockbin = self.root / 'mockbin'
        mockbin.mkdir()
        pm = mockbin / 'pm'
        pm.write_text('''#!/bin/sh
printf '%s\\n' "$*" >>"$TEST_ROOT/pm.calls"
exit 0
''')
        pm.chmod(0o755)
        busybox = mockbin / 'busybox'
        busybox.write_text('''#!/bin/sh
if [ "$1" = timeout ]; then
    shift 2
    exec "$@"
fi
exit 1
''')
        busybox.chmod(0o755)

    def run_appslim(self, *args):
        env = dict(
            os.environ,
            TEST_ROOT=str(self.root),
            PATH=f"{self.root / 'mockbin'}:{os.environ['PATH']}",
        )
        return subprocess.run(
            [str(self.scripts / 'android-appslim.sh'), *args],
            env=env,
            capture_output=True,
            text=True,
            timeout=15,
        )

    def test_dry_run_matches_only_allowlisted_receivers_and_services(self):
        res = self.run_appslim('--dry-run', 'apply', 'com.example.reader')
        self.assertEqual(res.returncode, 0, res.stderr)
        lines = sorted(res.stdout.strip().splitlines())
        expected = sorted([
            'DRY_RUN_DISABLE com.example.reader/androidx.profileinstaller.ProfileInstallReceiver',
            'DRY_RUN_DISABLE com.example.reader/com.google.firebase.messaging.FirebaseMessagingService',
            'DRY_RUN_DISABLE com.example.reader/com.huawei.hms.support.api.push.PushReceiver',
            'DRY_RUN_DISABLE com.example.reader/com.tencent.android.tpush.service.XGPushServiceV4$Inner',
            'DRY_RUN_DISABLE com.example.reader/com.xiaomi.push.service.receivers.NetworkStatusReceiver',
        ])
        self.assertEqual(lines, expected)
        self.assertFalse((self.root / 'pm.calls').exists())
        self.assertFalse((self.container_state / 'kairos-appslim.disabled').exists())

    def test_protected_system_packages_are_refused(self):
        for pkg in ('android', 'com.android.settings', 'org.kairos.launcher'):
            res = self.run_appslim('apply', pkg)
            self.assertNotEqual(res.returncode, 0, pkg)

    def test_apply_auto_skip_and_stamp_update_rescan(self):
        res = self.run_appslim('--auto', '--expect-init', '/tmp/id.file', 'apply')
        self.assertEqual(res.returncode, 0, res.stderr)
        self.assertIn('APPSLIM_APPLY_PASS scanned=2 skipped=0 disabled=6', res.stdout)
        self.assertIn('expect-init:/tmp/id.file', (self.root / 'shell.calls').read_text())

        ledger = (self.container_state / 'kairos-appslim.disabled').read_text().splitlines()
        self.assertEqual(len(ledger), 6)
        self.assertIn('com.example.reader/com.tencent.android.tpush.service.XGPushServiceV4$Inner', ledger)
        self.assertIn('com.example.other/cn.jpush.android.service.PushReceiver', ledger)

        # Second --auto run skips unchanged packages without calling pm disable again.
        pm_before = (self.root / 'pm.calls').read_text()
        res2 = self.run_appslim('--auto', 'apply')
        self.assertEqual(res2.returncode, 0, res2.stderr)
        self.assertIn('APPSLIM_APPLY_PASS scanned=0 skipped=2 disabled=0', res2.stdout)
        self.assertEqual((self.root / 'pm.calls').read_text(), pm_before)

        # Updating lastUpdateTime triggers a rescan of that package only.
        self.write_dumpsys('com.example.reader', '2026-12-02 10:00:00')
        res3 = self.run_appslim('--auto', 'apply')
        self.assertEqual(res3.returncode, 0, res3.stderr)
        self.assertIn('APPSLIM_APPLY_PASS scanned=1 skipped=1', res3.stdout)

    def test_restore_respects_package_scope_and_auto_optout(self):
        res = self.run_appslim('apply')
        self.assertEqual(res.returncode, 0, res.stderr)

        status_other = self.run_appslim('status', 'com.example.other')
        self.assertEqual(status_other.returncode, 0, status_other.stderr)
        self.assertEqual(
            status_other.stdout.strip().splitlines(),
            ['com.example.other/cn.jpush.android.service.PushReceiver'],
        )

        # Restore only com.example.other.
        rest = self.run_appslim('restore', 'com.example.other')
        self.assertEqual(rest.returncode, 0, rest.stderr)
        self.assertIn('APPSLIM_RESTORE_PASS restored=1', rest.stdout)
        pm_calls = (self.root / 'pm.calls').read_text()
        self.assertIn('enable --user 0 com.example.other/cn.jpush.android.service.PushReceiver', pm_calls)

        # Ledger still retains com.example.reader entries, and com.example.other is opted out of --auto.
        ledger = (self.container_state / 'kairos-appslim.disabled').read_text()
        self.assertNotIn('com.example.other/', ledger)
        self.assertIn('com.example.reader/', ledger)

        auto_after = self.run_appslim('--auto', 'apply')
        self.assertEqual(auto_after.returncode, 0, auto_after.stderr)
        self.assertNotIn('com.example.other/', (self.container_state / 'kairos-appslim.disabled').read_text())

        # Explicit apply re-enables slimming for com.example.other.
        reapply = self.run_appslim('apply', 'com.example.other')
        self.assertEqual(reapply.returncode, 0, reapply.stderr)
        self.assertIn('APPSLIM_APPLY_PASS scanned=1 skipped=0 disabled=1', reapply.stdout)
        self.assertIn('com.example.other/cn.jpush.android.service.PushReceiver',
                      (self.container_state / 'kairos-appslim.disabled').read_text())


if __name__ == '__main__':
    unittest.main()
