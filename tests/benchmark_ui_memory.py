#!/usr/bin/env python3
"""Compare traced allocation for complete, generated twelve-snapshot UI profiles."""
import argparse
import gc
import importlib.util
from pathlib import Path
import tempfile
import tracemalloc


def load(path, name):
    spec = importlib.util.spec_from_file_location(name, path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('baseline', type=Path)
    args = parser.parse_args()
    modules = {'baseline': load(args.baseline, 'baseline'),
               'candidate': load(Path(__file__).resolve().parents[1] / 'scripts/ui-memory.py', 'candidate')}
    fixture = load(Path(__file__).with_name('test_ui_memory.py'), 'fixture')
    count = 5000
    expected = dict(total_pss_kib=count*2+12, total_rss_kib=count*4+24,
                    gralloc_backings=2, gralloc_requested_bytes=14336,
                    gralloc_unique_mapped_kib=20, gralloc_virtual_mapped_kib=24,
                    gralloc_pss_kib=12, gralloc_rss_kib=24, gralloc_swap_pss_kib=0,
                    backing_sizes_complete=1)
    with tempfile.TemporaryDirectory() as scratch:
        root = Path(scratch)
        (root / 'result').write_text('0\n')
        stages, roles = ('initial', 'returned', 'menu', 'closed'), ('app', 'controls', 'sf')
        size = 0
        for stage in stages:
            for role in roles:
                path = root / (stage + '.' + role + '.smaps.private.txt')
                with path.open('w') as stream:
                    for index in range(count):
                        stream.write(fixture.mapping(0x1000 + index*4096, 0, '[anon:generated]'))
                    for start, inode, pages in [(0x10000000,42,4), (0x20000000,42,8), (0x30000000,43,12)]:
                        stream.write(fixture.mapping(start, inode, '/memfd:kindle-gralloc', size=pages,
                                                     rss=pages, pss=pages//2))
                (root / (stage + '.' + role + '.gralloc-fds.private.txt')).write_text('5 42 4096\n5 43 10240\n')
                size += path.stat().st_size
        print('trial\tmode\tsmaps_bytes\tmappings_per_snapshot\ttraced_peak_bytes')
        for trial in range(3):
            modes = ['baseline', 'candidate'] if trial % 2 == 0 else ['candidate', 'baseline']
            for mode in modes:
                gc.collect()
                tracemalloc.start()
                rows = modules[mode].profile(root)
                _, peak = tracemalloc.get_traced_memory()
                tracemalloc.stop()
                reference = [dict(stage=stage, role=role, **expected) for stage in stages for role in roles]
                if rows != reference:
                    raise AssertionError('Profile accounting changed')
                print(f'{trial}\t{mode}\t{size}\t{count+3}\t{peak}', flush=True)


if __name__ == '__main__':
    main()
