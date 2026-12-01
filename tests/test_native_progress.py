"""Portable native milestone dispatch and exported progress-band contracts."""
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

ANDROID = Path(__file__).resolve().parents[1]
try:
    from PIL import Image
except ImportError:
    Image = None


class NativeProgressTests(unittest.TestCase):
    def execute(self, body):
        with tempfile.TemporaryDirectory() as scratch:
            root = Path(scratch)
            script = '''
set -eu
. "$NATIVE_COMMON"
A=$TEST_ROOT
android_phase() { echo "$2" >>"$TEST_ROOT/phases"; }
busybox() {
    printf '%s\\n' "$*" >>"$TEST_ROOT/calls"
    [ "${TEST_FAIL:-0}" = 0 ]
}
''' + body
            result = subprocess.run(['sh', '-c', script], env=dict(os.environ, TEST_ROOT=str(root),
                NATIVE_COMMON=str(ANDROID/'host/kindle/android-native-startup-common.sh')),
                capture_output=True, text=True, timeout=5)
            self.assertEqual(result.returncode, 0, result.stderr)
            return tuple((root/name).read_text().splitlines() if (root/name).exists() else []
                         for name in ('calls', 'phases'))

    def test_real_stages_advance_once_without_regressing(self):
        calls, phases = self.execute('''
for stage in 'Starting Android' 'Preparing applications' 'Preparing applications' 'Starting Android' 'Opening applications' 'Preparing applications'; do
    printf '%s\\n' "$stage" >"$TEST_ROOT/stage"
    native_update_waiting "$TEST_ROOT"
done
''')
        self.assertEqual(len(calls), 2)
        self.assertIn('-W GL16 -g file=', calls[0])
        self.assertIn('kairos-startup-prepare.png,x=0,y=760', calls[0])
        self.assertIn('kairos-startup-open.png,x=0,y=760', calls[1])
        self.assertEqual(phases, ['native.progress.prepare', 'native.progress.open'])

    def test_missing_stage_does_not_invent_progress(self):
        self.assertEqual(self.execute('native_update_waiting "$TEST_ROOT"\n'), ([], []))

    def test_open_can_be_the_first_observed_milestone(self):
        calls, phases = self.execute('''
echo 'Opening applications' >"$TEST_ROOT/stage"
native_update_waiting "$TEST_ROOT"
''')
        self.assertEqual(len(calls), 1)
        self.assertIn('kairos-startup-open.png', calls[0])
        self.assertEqual(phases, ['native.progress.open'])

    def test_failed_refresh_does_not_publish_or_suppress_retry(self):
        calls, phases = self.execute('''
echo 'Preparing applications' >"$TEST_ROOT/stage"
TEST_FAIL=1
if native_update_waiting "$TEST_ROOT"; then exit 1; fi
[ "${native_shown_step:-0}" = 0 ]
TEST_FAIL=0
native_update_waiting "$TEST_ROOT"
''')
        self.assertEqual(len(calls), 2)
        self.assertEqual(phases, ['native.progress.prepare'])


@unittest.skipUnless(Image is not None, 'Pillow is required for exported raster checks')
class NativeProgressAssetTests(unittest.TestCase):
    def test_bands_fit_the_page_and_visibly_advance_the_track(self):
        assets = ANDROID/'branding'
        base = Image.open(assets/'kairos-startup.png').convert('RGB')
        self.assertEqual(base.size, (1272, 1696))
        images = [base]
        for name in ('prepare', 'open'):
            band = Image.open(assets/('kairos-startup-'+name+'.png'))
            self.assertEqual(band.size, (1272, 320))
            self.assertEqual(band.mode, 'RGB')
            page = base.copy()
            page.paste(band, (0, 760))
            self.assertEqual(page.crop((0, 0, 1272, 760)).tobytes(), base.crop((0, 0, 1272, 760)).tobytes())
            self.assertEqual(page.crop((0, 1080, 1272, 1696)).tobytes(), base.crop((0, 1080, 1272, 1696)).tobytes())
            images.append(page)
        counts = [sum(image.getpixel((x, 907))[0] < 64 for x in range(286, 985)) for image in images]
        self.assertGreater(counts[1], counts[0]+150)
        self.assertGreater(counts[2], counts[1]+150)


if __name__ == '__main__':
    unittest.main()
