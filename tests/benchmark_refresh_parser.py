#!/usr/bin/env python3
"""Compare traced Python allocation on generated, overlapping log snapshots."""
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
               'candidate': load(Path(__file__).resolve().parents[1] / 'scripts/refresh-latency.py', 'candidate')}
    with tempfile.TemporaryDirectory() as scratch:
        log = Path(scratch) / 'generated.log'
        with log.open('w') as stream:
            for i in range(100000):
                stream.write(f'10-29 12:00:00.000 1 1 I Unrelated: generated fixture message {i}\n')
            stream.write('10-29 12:00:00.010 1 1 I KindleNativeInput: native down x=1 y=1\n')
        print('trial\tmode\ttraced_peak_bytes')
        for trial in range(3):
            modes = ['baseline', 'candidate'] if trial % 2 == 0 else ['candidate', 'baseline']
            for mode in modes:
                gc.collect()
                tracemalloc.start()
                events = modules[mode].parse([log, log])
                _, peak = tracemalloc.get_traced_memory()
                tracemalloc.stop()
                if events != [(43200.01, 'down', 'native down x=1 y=1')]:
                    raise AssertionError('Overlapping timing-event output changed')
                print(f'{trial}\t{mode}\t{peak}')


if __name__ == '__main__':
    main()
