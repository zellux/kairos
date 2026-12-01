import importlib.util
import io
from pathlib import Path
import tempfile
import unittest

SPEC = importlib.util.spec_from_file_location('ui_memory', Path(__file__).resolve().parents[1] / 'scripts/ui-memory.py')
MODULE = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(MODULE)


def mapping(start, inode, name, size=4, rss=4, pss=2):
    return (f'{start:x}-{start + size*1024:x} rw-s 00000000 00:05 {inode} {name}\n'
            f'Size: {size} kB\nRss: {rss} kB\nPss: {pss} kB\nSwapPss: 0 kB\n')


class UiMemoryTests(unittest.TestCase):
    def test_shared_aliases_are_not_double_counted_as_backing_capacity(self):
        text = mapping(0x1000, 42, '/memfd:kindle-gralloc (deleted)')
        text += mapping(0x3000, 42, '/memfd:kindle-gralloc (deleted)')
        text += mapping(0x5000, 0, '[heap]', size=8, rss=8, pss=8)
        result = MODULE.summarize(text, '5 42 2048\n5 42 2048\n')
        self.assertEqual(result['gralloc_backings'], 1)
        self.assertEqual(result['gralloc_requested_bytes'], 2048)
        self.assertEqual(result['gralloc_unique_mapped_kib'], 4)
        self.assertEqual(result['gralloc_virtual_mapped_kib'], 8)
        self.assertEqual(result['gralloc_pss_kib'], 4)
        self.assertEqual(result['total_pss_kib'], 12)

    def test_missing_backing_size_is_unknown_rather_than_inferred_from_pages(self):
        text = mapping(0x1000, 42, '/memfd:kindle-gralloc (deleted)')
        result = MODULE.summarize(text, '')
        self.assertEqual(result['gralloc_requested_bytes'], '')
        self.assertEqual(result['backing_sizes_complete'], 0)

    def test_no_graphics_is_a_measured_zero(self):
        result = MODULE.summarize(mapping(0x1000, 0, '[heap]'), '')
        self.assertEqual(result['gralloc_requested_bytes'], 0)
        self.assertEqual(result['gralloc_backings'], 0)

    def test_inconsistent_backing_snapshot_is_rejected(self):
        with self.assertRaises(ValueError):
            MODULE.backing_sizes('5 42 4096\n5 42 8192\n')

    def test_incomplete_and_empty_process_data_are_rejected(self):
        with self.assertRaises(ValueError):
            MODULE.summarize('', '')
        with self.assertRaises(ValueError):
            MODULE.summarize('1000-2000 rw-s 0 00:05 42 /memfd:kindle-gralloc\nSize: 4 kB\n', '')

    def test_streamed_aliases_keep_maximum_mapping_and_sum_accounting(self):
        text = mapping(0x1000, 42, '/memfd:kindle-gralloc', size=4)
        text += mapping(0x5000, 42, '/memfd:kindle-gralloc', size=8, rss=8, pss=4)
        text += mapping(0x10000, 43, '/memfd:kindle-gralloc', size=12, rss=12, pss=6)
        fds = '5 42 2048\n5 43 10240\n'
        result = MODULE.summarize(iter(io.StringIO(text)), iter(io.StringIO(fds)))
        self.assertEqual(result, MODULE.summarize(text, fds))
        self.assertEqual(result['gralloc_unique_mapped_kib'], 20)
        self.assertEqual(result['gralloc_virtual_mapped_kib'], 24)
        self.assertEqual(result['gralloc_pss_kib'], 12)
        self.assertEqual(result['gralloc_requested_bytes'], 12288)

    def test_incomplete_first_middle_and_final_stream_records_are_rejected(self):
        valid = mapping(0x1000, 0, '[heap]')
        incomplete = mapping(0x10000, 0, '[anon:generated]').replace('Pss: 2 kB\n', '')
        malformed = [incomplete + valid, valid + incomplete + valid, valid + incomplete,
                     valid.replace('Size: 4 kB', 'Size: 8 kB'),
                     mapping(0x1000, 0, '/memfd:kindle-gralloc')]
        for text in malformed:
            for source in (text, iter(io.StringIO(text))):
                with self.subTest(text=text, streamed=not isinstance(source, str)):
                    with self.assertRaises(ValueError):
                        MODULE.summarize(source, iter(()))
        with self.assertRaises(ValueError):
            MODULE.backing_sizes(iter(['5 42 4096\n', '5 42 8192\n']))

    def test_profile_reads_all_stages_and_explicit_mapped_only_without_fds(self):
        with tempfile.TemporaryDirectory() as scratch:
            root = Path(scratch)
            (root / 'result').write_text('0\n')
            for stage in ('initial', 'returned', 'menu', 'closed'):
                for role in ('app', 'controls', 'sf'):
                    stem = root / (stage + '.' + role)
                    Path(str(stem) + '.smaps.private.txt').write_text(
                        mapping(0x1000, 42, '/memfd:kindle-gralloc'))
                    Path(str(stem) + '.gralloc-fds.private.txt').write_text('5 42 2048\n')
            rows = MODULE.profile(root)
            self.assertEqual(len(rows), 12)
            self.assertEqual(rows[0]['stage'], 'initial')
            self.assertEqual(rows[-1]['role'], 'sf')
            self.assertTrue(all(row['gralloc_requested_bytes'] == 2048 for row in rows))
            for path in root.glob('*.gralloc-fds.private.txt'):
                path.unlink()
            mapped = MODULE.profile(root, mapped_only=True)
            self.assertTrue(all(row['gralloc_requested_bytes'] == '' for row in mapped))
            self.assertTrue(all(row['backing_sizes_complete'] == 0 for row in mapped))
            with self.assertRaises(FileNotFoundError):
                MODULE.profile(root)
            (root / 'result').write_text('1\n')
            with self.assertRaisesRegex(ValueError, 'incomplete or failed'):
                MODULE.profile(root, mapped_only=True)


if __name__ == '__main__':
    unittest.main()
