#!/usr/bin/env python3
"""Compare traced Python allocation while converting a generated HAL-size PPM."""
import argparse
import contextlib
import gc
import hashlib
import importlib.util
import io
from pathlib import Path
import sys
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
               'candidate': load(Path(__file__).resolve().parents[1] / 'scripts/ppm-to-png.py', 'candidate')}
    decoder = load(Path(__file__).with_name('test_ppm_to_png.py'), 'png_decoder')
    with tempfile.TemporaryDirectory() as scratch:
        root = Path(scratch)
        source, output = root / 'generated.ppm', root / 'generated.png'
        row = bytes(i % 251 for i in range(1272 * 3))
        expected = hashlib.sha256()
        with source.open('wb') as stream:
            stream.write(b'P6\n1272 1696\n255\n')
            for _ in range(1696):
                stream.write(row)
                expected.update(row)
        print('trial\tmode\ttraced_peak_bytes')
        original_args = sys.argv
        try:
            for trial in range(3):
                modes = ['baseline', 'candidate'] if trial % 2 == 0 else ['candidate', 'baseline']
                for mode in modes:
                    sink = io.StringIO()
                    sys.argv = [str(args.baseline), str(source), str(output)]
                    gc.collect()
                    tracemalloc.start()
                    with contextlib.redirect_stdout(sink):
                        modules[mode].main()
                    _, peak = tracemalloc.get_traced_memory()
                    tracemalloc.stop()
                    dimensions, pixels = decoder.decode(output)
                    if dimensions != (1272, 1696) or hashlib.sha256(pixels).digest() != expected.digest():
                        raise AssertionError('PNG pixels changed')
                    del pixels
                    print(f'{trial}\t{mode}\t{peak}')
        finally:
            sys.argv = original_args


if __name__ == '__main__':
    main()
