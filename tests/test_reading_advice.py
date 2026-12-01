"""Execute the VMA validator with shared-font and process-isolation fixtures."""
from pathlib import Path
import subprocess
import unittest

SCRIPT = Path(__file__).resolve().parents[1] / 'scripts/check-reading-advice.awk'


def mapping(path, flags='rd mr me', permissions='r--p', include_flags=True):
    return ('1000-2000 ' + permissions + ' 00000000 07:01 42 ' + path + '\n'
            'Size: 4 kB\n' + ('VmFlags: ' + flags + '\n' if include_flags else ''))


BOOT = '/system/framework/arm/boot-framework.oat'
FONT = '/system/fonts/NotoSansCJK-Regular.ttc'


class ReadingAdviceTests(unittest.TestCase):
    def run_check(self, text, boot=0, fonts=0, missing=False):
        command = ['awk', '-v', 'expected_boot=' + str(boot), '-v', 'expected_fonts=' + str(fonts),
                   '-v', 'allow_missing=' + str(int(missing)), '-f', str(SCRIPT)]
        return subprocess.run(command, input=text, capture_output=True, text=True, timeout=5)

    def test_readonly_shared_fonts_and_private_boot_require_real_rr(self):
        text = mapping(BOOT, 'rd ex rr') + mapping(FONT, 'rd sh rr', 'r--s')
        result = self.run_check(text, 1, 1)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn('system_fonts\t1\t1\t1\t1', result.stdout)
        self.assertNotEqual(self.run_check(text, 0, 0).returncode, 0)

    def test_off_keeps_accepted_app_odex_advice_out_of_scope(self):
        text = mapping(BOOT) + mapping(FONT, permissions='r--s') + mapping(
            '/data/app/com.tencent.weread.eink-1/oat/arm/base.odex', 'rd ex rr')
        self.assertEqual(self.run_check(text).returncode, 0)
        self.assertNotEqual(self.run_check(text, 1, 1).returncode, 0)

    def test_partial_family_coverage_fails(self):
        text = mapping(BOOT, 'rd rr') + mapping(FONT, 'rd sh rr', 'r--s') + mapping(
            '/system/fonts/Roboto-Regular.ttf')
        self.assertNotEqual(self.run_check(text, 1, 1).returncode, 0)

    def test_missing_or_duplicate_vmflags_does_not_imply_off(self):
        for record in (mapping(FONT, include_flags=False), mapping(FONT) + 'VmFlags: rd\n'):
            self.assertNotEqual(self.run_check(mapping(BOOT) + record).returncode, 0)

    def test_out_of_scope_modes_paths_and_deleted_maps_are_ignored(self):
        text = mapping(BOOT) + mapping(FONT, permissions='r--s')
        for path, mode in [(BOOT, 'r--s'), (FONT, 'rw-s'), (FONT, 'r-xs'),
                           ('/system/fonts/../Font.ttf', 'r--p'),
                           ('/system/fonts/Font.ttf (deleted)', 'r--p'),
                           ('/system/framework/arm64/boot.oat', 'r--p')]:
            text += mapping(path, 'rd rr', mode)
        result = self.run_check(text)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn('boot_oat\t1\t0\t0\t1', result.stdout)
        self.assertIn('system_fonts\t1\t0\t0\t1', result.stdout)

    def test_absent_family_requires_explicit_non_target_off_mode(self):
        self.assertNotEqual(self.run_check(mapping(BOOT)).returncode, 0)
        self.assertEqual(self.run_check(mapping(BOOT), missing=True).returncode, 0)
        self.assertNotEqual(self.run_check(mapping(BOOT, 'rd rr'), 1, 1, True).returncode, 0)
        self.assertNotEqual(self.run_check(mapping(BOOT) + mapping(FONT), 'true', 0).returncode, 0)


if __name__ == '__main__':
    unittest.main()
