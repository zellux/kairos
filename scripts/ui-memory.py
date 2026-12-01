#!/usr/bin/env python3
"""Summarize completed private UI profiles without exporting paths or app data."""
import argparse
from contextlib import ExitStack
import csv
from pathlib import Path
import re
import sys

HEADER = re.compile(r'^([0-9a-f]+)-([0-9a-f]+)\s+\S+\s+[0-9a-f]+\s+([0-9a-f]+):([0-9a-f]+)\s+(\d+)\s*(.*)$')
VALUE = re.compile(r'^(Size|Rss|Pss|SwapPss):\s+(\d+)\s+kB$')


def linux_device(major, minor):
    return ((major & 0xfff) << 8) | (minor & 0xff) | ((minor & ~0xff) << 12) | ((major & ~0xfff) << 32)


def backing_sizes(text):
    result = {}
    for line in text.splitlines() if isinstance(text, str) else text:
        if not line.strip():
            continue
        device, inode, size = line.split()
        key = (int(device, 16), int(inode))
        value = int(size)
        if value < 0 or (key in result and result[key] != value):
            raise ValueError('Inconsistent backing size')
        result[key] = value
    return result


def summarize(smaps, fds):
    # Only graphics aliases need retained identities; ordinary mappings can be
    # validated and folded into totals as the next header arrives.
    current = None
    unique = {}
    totals = dict(total_pss_kib=0, total_rss_kib=0, gralloc_virtual_mapped_kib=0,
                  gralloc_pss_kib=0, gralloc_rss_kib=0, gralloc_swap_pss_kib=0)

    def finish(item):
        if not {'Size', 'Rss', 'Pss'} <= item.keys():
            raise ValueError('Incomplete mapping accounting')
        if item['Size'] * 1024 != item['span']:
            raise ValueError('Mapping size/range mismatch')
        totals['total_pss_kib'] += item['Pss']
        totals['total_rss_kib'] += item['Rss']
        if 'kindle-gralloc' in item['name']:
            if not item['inode']:
                raise ValueError('Graphics mapping has no backing identity')
            key = (item['device'], item['inode'])
            unique[key] = max(unique.get(key, 0), item['Size'])
            totals['gralloc_virtual_mapped_kib'] += item['Size']
            totals['gralloc_pss_kib'] += item['Pss']
            totals['gralloc_rss_kib'] += item['Rss']
            totals['gralloc_swap_pss_kib'] += item.get('SwapPss', 0)

    for line in smaps.splitlines() if isinstance(smaps, str) else smaps:
        header = HEADER.match(line)
        if header:
            if current is not None:
                finish(current)
            start, end, major, minor, inode, name = header.groups()
            current = {
                'device': linux_device(int(major, 16), int(minor, 16)),
                'inode': int(inode), 'name': name,
                'span': int(end, 16) - int(start, 16),
            }
            if current['span'] <= 0:
                raise ValueError('Invalid mapping range')
        elif current is not None:
            field = VALUE.match(line)
            if field:
                current[field[1]] = int(field[2])
    if current is None:
        raise ValueError('No mapping data')
    finish(current)
    sizes = backing_sizes(fds)
    complete = all(key in sizes for key in unique)
    return {
        'total_pss_kib': totals['total_pss_kib'],
        'total_rss_kib': totals['total_rss_kib'],
        'gralloc_backings': len(unique),
        'gralloc_requested_bytes': sum(sizes[key] for key in unique) if complete else '',
        'gralloc_unique_mapped_kib': sum(unique.values()),
        'gralloc_virtual_mapped_kib': totals['gralloc_virtual_mapped_kib'],
        'gralloc_pss_kib': totals['gralloc_pss_kib'],
        'gralloc_rss_kib': totals['gralloc_rss_kib'],
        'gralloc_swap_pss_kib': totals['gralloc_swap_pss_kib'],
        'backing_sizes_complete': int(complete),
    }


def profile(directory, mapped_only=False):
    if (directory / 'result').read_text().strip() != '0':
        raise ValueError('Profile is incomplete or failed; preserve it as a failed attempt')
    rows = []
    for stage in ('initial', 'returned', 'menu', 'closed'):
        for role in ('app', 'controls', 'sf'):
            stem = directory / (stage + '.' + role)
            with ExitStack() as files:
                smaps = files.enter_context(Path(str(stem) + '.smaps.private.txt').open())
                fds = () if mapped_only else files.enter_context(
                    Path(str(stem) + '.gralloc-fds.private.txt').open())
                rows.append(dict(stage=stage, role=role, **summarize(smaps, fds)))
    return rows


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('directory', type=Path)
    parser.add_argument('--mapped-only', action='store_true',
                        help='Explicitly omit unavailable/invalid FD sizes; requested bytes remain unknown')
    args = parser.parse_args()
    try:
        rows = profile(args.directory, args.mapped_only)
    except (OSError, ValueError) as failure:
        sys.exit(str(failure))
    writer = csv.DictWriter(sys.stdout, fieldnames=list(rows[0]), delimiter='\t', lineterminator='\n')
    writer.writeheader()
    writer.writerows(rows)


if __name__ == '__main__':
    main()
