#!/usr/bin/env python3
"""Check optional address reports with synthetic perf files, without kernel events.

Usage: simpleperf-address-test.py ORIGINAL_SIMPLEPERF PATCHED_SIMPLEPERF
The binaries must run on this host. Neither record nor stat is invoked.
"""
import argparse
from pathlib import Path
import re
import struct
import subprocess
import tempfile


def record(kind, payload):
    return struct.pack('<IHH', kind, 2, len(payload) + 8) + payload


def aligned_name(name):
    data = name.encode() + b'\0'
    return data + bytes((-len(data)) % 8)


def fixture(path, with_address, zero_address=False):
    # AOSP's perf_file_format.h: 104-byte header, perf_event_attr + ids descriptor.
    attr = bytearray(112)
    struct.pack_into('<IIQQQQ', attr, 0, 1, len(attr), 6, 1,
                     1 | 2 | 4 | 256 | (8 if with_address else 0), 0)
    attr_offset = 104
    attr_section_size = len(attr) + 16
    ids_offset = attr_offset + attr_section_size
    data_offset = ids_offset + 8
    records = [record(3, struct.pack('<II', 123, 123) + aligned_name('fixture'))]
    for start, name in [(0x1000, 'fixture-code.so'), (0x2000, 'fixture-data.bin'),
                        (0x3000, '[anon]')]:
        records.append(record(1, struct.pack('<IIQQQ', 123, 123, start, 0x1000, 0)
                              + aligned_name(name)))
    for i in range(10):
        payload = struct.pack('<QIIQ', 0x1010, 123, 123, 1000 + i)
        if with_address:
            address = 0 if zero_address else (0x2020 if i < 7 else 0x3010)
            payload += struct.pack('<Q', address)
        records.append(record(9, payload + struct.pack('<Q', 1)))
    data = b''.join(records)
    header = struct.pack('<8s8Q32s', b'PERFILE2', 104, attr_section_size,
                         attr_offset, attr_section_size, data_offset, len(data), 0, 0,
                         bytes(32))
    path.write_bytes(header + attr + struct.pack('<QQQ', ids_offset, 8, 1) + data)


def run(binary, *args):
    return subprocess.run([str(binary), *map(str, args)], capture_output=True,
                          text=True, timeout=20)


def counts(result):
    assert result.returncode == 0, result.stderr
    assert 'Samples: 10 ' in result.stdout, result.stdout
    answer = {}
    for line in result.stdout.splitlines():
        match = re.match(r'^\s*\d+\.\d+%\s+(\d+)\s+(\S+)\s*$', line)
        if match:
            answer[match[2]] = int(match[1])
    assert sum(answer.values()) == 10, result.stdout
    return answer


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('original', type=Path)
    parser.add_argument('patched', type=Path)
    args = parser.parse_args()
    original, patched = args.original.resolve(), args.patched.resolve()
    checks = 0
    with tempfile.TemporaryDirectory(prefix='simpleperf-address-test-') as scratch:
        root = Path(scratch)
        legacy, addressed, zero = [root / n for n in ['legacy.data', 'addressed.data', 'zero.data']]
        fixture(legacy, False)
        fixture(addressed, True)
        fixture(zero, True, True)
        for sample in [legacy, addressed]:
            before = run(original, 'report', '-i', sample, '--sort', 'dso', '-n')
            after = run(patched, 'report', '-i', sample, '--sort', 'dso', '-n')
            assert counts(before) == {'fixture-code.so': 10}
            assert counts(after) == {'fixture-code.so': 10}
            assert before.stdout == after.stdout, 'default report changed'
            checks += 1
        data_view = run(patched, 'report', '-i', addressed, '--sort', 'dso', '-n', '--sample-address')
        assert counts(data_view) == {'fixture-data.bin': 7, '[anon]': 3}
        assert 'Address mode: sampled data/fault address' in data_view.stdout
        checks += 1
        missing = run(patched, 'report', '-i', legacy, '--sample-address')
        assert missing.returncode != 0 and 'has no sampled addresses' in missing.stderr
        checks += 1
        for option in ['-b', '-g', '--children']:
            bad = run(patched, 'report', '-i', addressed, '--sample-address', option)
            assert bad.returncode != 0 and 'cannot be combined' in bad.stderr
            checks += 1
        empty = run(patched, 'report', '-i', zero, '--sort', 'dso', '-n', '--sample-address')
        assert counts(empty) == {'unknown': 10}, empty.stdout
        checks += 1
        for command in ['record', 'report']:
            help_text = run(patched, 'help', command)
            assert help_text.returncode == 0
            assert '--sample-address' in help_text.stdout + help_text.stderr
            checks += 1
    print(f'SIMPLEPERF_ADDRESS_CLI_PASS checks={checks} kernel_events_opened=false')


if __name__ == '__main__':
    main()
