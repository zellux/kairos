"""Verify lossless streaming PNGs and preservation of failed destinations."""
import binascii
import importlib.util
from pathlib import Path
import random
import stat
import struct
import tempfile
import unittest
from unittest import mock
import zlib

SPEC = importlib.util.spec_from_file_location('ppm_to_png', Path(__file__).resolve().parents[1] / 'scripts/ppm-to-png.py')
MODULE = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(MODULE)


def decode(path):
    raw = path.read_bytes()
    if raw[:8] != b'\x89PNG\r\n\x1a\n':
        raise AssertionError('PNG signature')
    position, blocks, dimensions, ended = 8, [], None, False
    while position < len(raw):
        length = struct.unpack_from('>I', raw, position)[0]
        kind = raw[position + 4:position + 8]
        data = raw[position + 8:position + 8 + length]
        crc = struct.unpack_from('>I', raw, position + 8 + length)[0]
        if crc != binascii.crc32(kind + data):
            raise AssertionError('Chunk checksum')
        if kind == b'IHDR':
            width, height, depth, color, compression, filtering, interlace = struct.unpack('>IIBBBBB', data)
            if (depth, color, compression, filtering, interlace) != (8, 2, 0, 0, 0):
                raise AssertionError('Expected RGB8 without interlace')
            dimensions = width, height
        elif kind == b'IDAT':
            blocks.append(data)
        elif kind == b'IEND':
            ended = True
        position += 12 + length
    if not ended or dimensions is None:
        raise AssertionError('Incomplete PNG')
    width, height = dimensions
    scanlines = zlib.decompress(b''.join(blocks))
    stride = width * 3 + 1
    if len(scanlines) != stride * height or any(scanlines[y * stride] != 0 for y in range(height)):
        raise AssertionError('Filtered row shape')
    pixels = b''.join(scanlines[y * stride + 1:(y + 1) * stride] for y in range(height))
    return dimensions, pixels


class PpmToPngTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)
        self.source, self.output = self.root / 'capture.ppm', self.root / 'capture.png'

    def test_lossless_rows_multiple_blocks_and_private_mode(self):
        rng = random.Random(61)
        for width, height in [(1, 1), (3, 7), (257, 129)]:
            pixels = bytes(rng.randrange(256) for _ in range(width * height * 3))
            self.source.write_bytes(f'P6\n{width} {height}\n255\n'.encode() + pixels)
            self.assertEqual(MODULE.convert(self.source, self.output), (width, height))
            self.assertEqual(decode(self.output), ((width, height), pixels))
            self.assertEqual(stat.S_IMODE(self.output.stat().st_mode), 0o600)

    def test_bad_header_or_payload_preserves_previous_output(self):
        self.output.write_bytes(b'previous complete capture')
        for data in [b'P3\n1 1\n255\nabc', b'P6\n0 1\n255\n', b'P6\n8193 1\n255\n',
                     b'P6\n1 1\n65535\nabc', b'P6\n1 2\n255\nabc', b'P6\n1 1\n255\nabcd']:
            self.source.write_bytes(data)
            with self.assertRaises(ValueError):
                MODULE.convert(self.source, self.output)
            self.assertEqual(self.output.read_bytes(), b'previous complete capture')
            self.assertEqual(list(self.root.glob('*.tmp')), [])

    def test_publish_failure_preserves_destination_and_cleans_temporary(self):
        self.source.write_bytes(b'P6\n1 1\n255\nabc')
        self.output.write_bytes(b'previous')
        with mock.patch.object(MODULE.os, 'replace', side_effect=OSError('injected publish failure')):
            with self.assertRaises(OSError):
                MODULE.convert(self.source, self.output)
        self.assertEqual(self.output.read_bytes(), b'previous')
        self.assertEqual(list(self.root.glob('*.tmp')), [])

    def test_symlink_destination_does_not_modify_its_target(self):
        target = self.root / 'other-file'
        target.write_bytes(b'preserved')
        self.output.symlink_to(target)
        self.source.write_bytes(b'P6\n1 1\n255\nabc')
        MODULE.convert(self.source, self.output)
        self.assertEqual(target.read_bytes(), b'preserved')
        self.assertFalse(self.output.is_symlink())
        self.assertEqual(decode(self.output), ((1, 1), b'abc'))


if __name__ == '__main__':
    unittest.main()
