"""Check the Android N init contract, beyond Java/shell compilation."""
from pathlib import Path
import re
import unittest

ANDROID = Path(__file__).resolve().parents[1]
INIT = ANDROID / 'device/wereader/kindle/init.container.rc'


class InitConfigTests(unittest.TestCase):
    def services(self):
        return re.findall(r'^service\s+(\S+)\s+', INIT.read_text(), re.MULTILINE)

    def test_service_names_fit_android_n_parser_and_are_unique(self):
        names = self.services()
        self.assertTrue(names)
        self.assertEqual(len(names), len(set(names)))
        # system/core/init/service.cpp ServiceParser::IsValidName in N.
        for name in names:
            with self.subTest(service=name):
                self.assertRegex(name, r'^[A-Za-z0-9_-]{1,16}$')

    def test_literal_start_requests_refer_to_defined_services(self):
        names = set(self.services())
        requests = 0
        for script in (ANDROID / 'host/kindle').glob('*.sh'):
            for name in re.findall(r'\bsetprop\s+ctl\.start\s+([A-Za-z0-9_-]+)(?=\s|$)', script.read_text()):
                requests += 1
                with self.subTest(script=script.name, service=name):
                    self.assertIn(name, names)
        self.assertGreater(requests, 10)


if __name__ == '__main__':
    unittest.main()
