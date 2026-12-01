import importlib.util
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

SCRIPT = Path(__file__).resolve().parents[1] / 'scripts/refresh-latency.py'
spec = importlib.util.spec_from_file_location('refresh_latency', SCRIPT)
latency = importlib.util.module_from_spec(spec)
spec.loader.exec_module(latency)


def line(t, tag, text):
    return f'10-27 12:00:{t} 1 1 I {tag}: {text}\n'


FRAME = ('kindle frame n=1 policy=full gap_ms=1 wait_prev_ms=0 diff_ms=10 '
         'rect=0,0 1272x1696 area=100.0% wf=14 mode=1 send_ms=20 '
         'wait_ms=30 total_ms=60 rc=0')


class LatencyTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.log = Path(self.tmp.name) / 'logcat.txt'
        self.base = (line('00.000', 'KindleBench', 'config refresh=full swaprect=0') +
                     line('00.001', 'KindleBench', 'tap 1100 850 sample=full-1-forward') +
                     line('00.010', 'KindleNativeInput', 'native down x=1100 y=850') +
                     line('00.210', 'gralloc.kindle', FRAME))

    def sample(self, tail):
        self.log.write_text(self.base + tail)
        return list(latency.taps(latency.parse(self.log)))[0]

    def test_diagnostic_capture_frame_is_not_counted_as_input_response(self):
        tap = self.sample(line('00.250', 'KindleBench', 'capture begin') +
                          line('00.350', 'gralloc.kindle', FRAME))
        result = latency.summarize(tap)
        self.assertEqual(result['frames'], 1)
        self.assertAlmostEqual(result['post_return_ms'], 200)
        self.assertAlmostEqual(result['submit_ms'], 170)

    def test_changed_activity_or_rejected_native_input_invalidates_sample(self):
        for tail in [line('00.220', 'KindleBench', 'reject activity changed'),
                     line('00.220', 'KindleNativeInput', 'native up accepted=0 submit_ms=1')]:
            self.assertIsNone(latency.summarize(self.sample(tail)))

    def test_unrelated_clock_refresh_does_not_become_page_latency(self):
        small = FRAME.replace('1272x1696 area=100.0%', '160x26 area=0.2%')
        self.log.write_text(self.base.replace(line('00.210', 'gralloc.kindle', FRAME),
                            line('00.020', 'gralloc.kindle', small) + line('00.210', 'gralloc.kindle', FRAME)))
        result = latency.summarize(list(latency.taps(latency.parse(self.log)))[0])
        self.assertEqual(result['frames'], 1)
        self.assertAlmostEqual(result['post_return_ms'], 200)

    def test_async_post_return_does_not_create_a_false_submission_speedup(self):
        full = latency.summarize(self.sample(line('00.250', 'KindleBench', 'capture begin')))
        damage_frame = FRAME.replace('policy=full', 'policy=damage').replace('wait_ms=30', 'wait_ms=0').replace('total_ms=60', 'total_ms=30')
        self.log.write_text(self.base.replace(line('00.210', 'gralloc.kindle', FRAME),
                                             line('00.180', 'gralloc.kindle', damage_frame)))
        damage = latency.summarize(list(latency.taps(latency.parse(self.log)))[0])
        self.assertAlmostEqual(full['submit_ms'], damage['submit_ms'])
        self.assertGreater(full['post_return_ms'], damage['post_return_ms'])

    def test_unreviewed_pages_never_enter_latency_comparison(self):
        self.sample(line('00.250', 'KindleBench', 'capture begin'))
        result = subprocess.run([sys.executable, str(SCRIPT), str(self.log)], check=True, capture_output=True, text=True)
        self.assertIn('No verified page-turn samples', result.stdout)
        reviewed = Path(self.tmp.name) / 'reviewed.txt'
        reviewed.write_text('full-1-forward\n')
        result = subprocess.run([sys.executable, str(SCRIPT), str(self.log), '--verified-samples', str(reviewed)],
                                check=True, capture_output=True, text=True)
        self.assertIn('median of 1', result.stdout)

    def test_overlapping_log_snapshots_do_not_count_frames_twice(self):
        self.sample('')
        later = Path(self.tmp.name) / 'later.txt'
        later.write_text(self.base + line('00.250', 'KindleBench', 'capture begin'))
        taps = list(latency.taps(latency.parse([self.log, later])))
        self.assertEqual(len(taps), 1)
        self.assertEqual(latency.summarize(taps[0])['frames'], 1)

    def test_early_snapshot_recovers_a_frame_pruned_from_final_log(self):
        self.sample('')
        final = Path(self.tmp.name) / 'final.txt'
        final.write_text(self.base.replace(line('00.210', 'gralloc.kindle', FRAME), '') +
                         line('00.250', 'KindleBench', 'capture begin'))
        taps = list(latency.taps(latency.parse([final, self.log])))
        self.assertAlmostEqual(latency.summarize(taps[0])['submit_ms'], 170)

    def test_unrelated_overlapping_traffic_does_not_change_timing_events(self):
        noise = ''.join(line('00.100', 'Unrelated', f'fixture message {i}') for i in range(1000))
        self.log.write_text(noise + self.base + noise)
        duplicate = Path(self.tmp.name) / 'duplicate.txt'
        duplicate.write_text(noise + self.base + noise)
        events = latency.parse([self.log, duplicate])
        self.assertEqual([event[1] for event in events], ['bench', 'bench', 'down', 'frame'])
        self.assertAlmostEqual(latency.summarize(list(latency.taps(events))[0])['submit_ms'], 170)


if __name__ == '__main__':
    unittest.main()
