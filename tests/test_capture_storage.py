#!/usr/bin/env python3
"""Exercise capture storage failures without a device or real Android calls."""
import os
from pathlib import Path
import shutil
import stat
import subprocess
import tempfile
import unittest


class CaptureStorageTest(unittest.TestCase):
    def setUp(self):
        self.scratch = tempfile.TemporaryDirectory()
        self.addCleanup(self.scratch.cleanup)
        self.root = Path(self.scratch.name)
        self.bin = self.root / "bin"
        self.bin.mkdir()
        self.script = self.root / "android-headless-capture.sh"
        source = Path(__file__).resolve().parents[1] / "host/kindle" / self.script.name
        shutil.copyfile(source, self.script)
        (self.root / "android-common.sh").write_text("container_running() { :; }\n")
        self.fixture = self.root / "fixture.ppm"
        self.fixture.write_bytes(b"P6\n1272 1696\n255\n" + bytes(6471936))
        self.calls = self.root / "calls"
        self.output = self.root / "output.ppm"
        self.output.write_bytes(b"preserve-existing-destination")
        self.executable(self.bin / "busybox", r'''#!/bin/sh
if [ "$1" = df ]; then
    [ "${DF_FAIL:-0}" = 0 ] || exit 1
    printf 'Filesystem 1024-blocks Used Available Capacity Mounted\n'
    printf 'fixture 999999 1 %s 1%% /\n' "$AVAILABLE_KIB"
else
    exec "$@"
fi
''')
        self.executable(self.root / "android-shell.sh", r'''#!/bin/sh
printf '%s\n' "$*" >>"$CALL_LOG"
case "$1:$2" in
    /system/bin/getprop:sys.kindle.headless) echo 1 ;;
    /system/bin/getprop:sys.kindle.frames)
        if [ "${CHANGE_FRAMES:-0}" = 1 ] && [ -e "$FRAME_CHECK" ]; then
            echo 1
        else
            touch "$FRAME_CHECK"
            echo 0
        fi ;;
    /system/bin/getprop:sys.kindle.capture) echo done ;;
    /system/bin/cat:*)
        if [ "${COPY_FAIL:-0}" = 1 ]; then printf partial; exit 1; fi
        if [ "${SHORT_COPY:-0}" = 1 ]; then printf short; else cat "$FIXTURE"; fi ;;
    /system/bin/rm:*|/system/bin/setprop:*|/system/bin/service:*) : ;;
    *) exit 1 ;;
esac
''')

    def executable(self, path, content):
        path.write_text(content)
        path.chmod(0o700)

    def run_capture(self, **settings):
        env = dict(os.environ, PATH=str(self.bin) + os.pathsep + os.environ["PATH"],
                   AVAILABLE_KIB="22705", CALL_LOG=str(self.calls),
                   FIXTURE=str(self.fixture), FRAME_CHECK=str(self.root / "frame-check"))
        env.update(settings)
        return subprocess.run(["sh", str(self.script), str(self.output)], env=env,
                              text=True, capture_output=True, timeout=10)

    def assert_preserved(self, result):
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(self.output.read_bytes(), b"preserve-existing-destination")
        self.assertEqual(list(self.root.glob("output.ppm.tmp.*")), [])
        self.assertNotIn("HEADLESS_COMPOSITE_CAPTURE_PASS", result.stdout)

    def assert_no_request(self):
        calls = self.calls.read_text() if self.calls.exists() else ""
        self.assertNotIn("setprop sys.kindle.capture request", calls)

    def test_low_space_refuses_before_request_or_truncation(self):
        self.assert_preserved(self.run_capture(AVAILABLE_KIB="22704"))
        self.assert_no_request()

    def test_exact_headroom_publishes_complete_private_frame(self):
        result = self.run_capture()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.output.read_bytes(), self.fixture.read_bytes())
        self.assertEqual(stat.S_IMODE(self.output.stat().st_mode), 0o600)
        self.assertEqual(list(self.root.glob("output.ppm.tmp.*")), [])
        self.assertIn("/system/bin/rm -f /data/misc/kindle-capture/frame.ppm\n",
                      self.calls.read_text())

    def test_df_failure_refuses_before_request(self):
        self.assert_preserved(self.run_capture(DF_FAIL="1"))
        self.assert_no_request()

    def test_malformed_space_refuses_before_request(self):
        self.assert_preserved(self.run_capture(AVAILABLE_KIB="unknown"))
        self.assert_no_request()

    def test_copy_failure_removes_partial_and_preserves_destination(self):
        self.assert_preserved(self.run_capture(COPY_FAIL="1"))

    def test_short_copy_is_not_published(self):
        self.assert_preserved(self.run_capture(SHORT_COPY="1"))

    def test_changed_physical_frame_count_is_not_published(self):
        self.assert_preserved(self.run_capture(CHANGE_FRAMES="1"))

    def test_directory_destination_is_rejected(self):
        self.output.unlink()
        self.output.mkdir()
        result = self.run_capture()
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(list(self.output.iterdir()), [])
        self.assert_no_request()


if __name__ == "__main__":
    unittest.main()
