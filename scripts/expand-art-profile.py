#!/usr/bin/env python3
"""Expand an ART N v001 profile to method IDs of its resolved types.

Keeps the original methods, classes and DEX location checksums. Method IDs
include references; dex2oat compiles only methods defined in each DEX. This
changes compiler input, never the APK. Output must not already exist.
"""
import argparse
import json
import os
from pathlib import Path
import re
import struct
import zipfile


def expand(profile, apk):
    data = profile.read_bytes()
    if len(data) < 10 or len(data) > 8 * 1024 * 1024 or data[:8] != b'pro\0' + b'001\0':
        raise ValueError('expected a bounded ART v001 profile')
    count = struct.unpack_from('<H', data, 8)[0]
    if not 1 <= count <= 64:
        raise ValueError('unexpected DEX entry count')
    pos, output, seen = 10, bytearray(data[:10]), set()
    original_total = expanded_total = classes_total = 0
    with zipfile.ZipFile(apk) as archive:
        for _ in range(count):
            key_size, method_size, class_size, checksum = struct.unpack_from('<HHHI', data, pos)
            pos += 10
            key = data[pos:pos + key_size]
            pos += key_size
            secondary = re.fullmatch(rb'base\.apk:classes([0-9]+)\.dex', key)
            if key == b'base.apk':
                name = 'classes.dex'
            elif secondary and int(secondary[1]) >= 2:
                name = 'classes' + secondary[1].decode('ascii') + '.dex'
            else:
                raise ValueError('unexpected APK location key')
            if key in seen:
                raise ValueError('duplicate DEX key')
            seen.add(key)
            indices = struct.unpack_from('<' + 'H' * (method_size + class_size), data, pos)
            pos += 2 * (method_size + class_size)
            methods, classes = set(indices[:method_size]), set(indices[method_size:])
            if len(methods) != method_size or len(classes) != class_size:
                raise ValueError('duplicate profile indices')
            info = archive.getinfo(name)
            # ART uses the ZIP CRC32 as location checksum for an APK DEX,
            # rather than the Adler32 stored in that DEX's header.
            if info.CRC != checksum or info.file_size > 128 * 1024 * 1024:
                raise ValueError('DEX location checksum/size mismatch')
            dex = archive.read(info)
            if len(dex) < 112 or dex[:8] not in (b'dex\n035\0', b'dex\n037\0'):
                raise ValueError('unsupported DEX header')
            if struct.unpack_from('<I', dex, 40)[0] != 0x12345678:
                raise ValueError('unsupported DEX byte order')
            method_count, method_offset = struct.unpack_from('<II', dex, 88)
            type_count = struct.unpack_from('<I', dex, 64)[0]
            if method_count > 65536 or method_offset + method_count * 8 > len(dex):
                raise ValueError('invalid method table')
            if any(i >= method_count for i in methods) or any(i >= type_count for i in classes):
                raise ValueError('profile index outside DEX tables')
            expanded = methods | {
                i for i in range(method_count)
                if struct.unpack_from('<H', dex, method_offset + i * 8)[0] in classes
            }
            if len(expanded) >= 65536:
                raise ValueError('expanded profile exceeds v001 method count')
            output.extend(struct.pack('<HHHI', len(key), len(expanded), len(classes), checksum))
            output.extend(key)
            output.extend(struct.pack('<' + 'H' * len(expanded), *sorted(expanded)))
            output.extend(struct.pack('<' + 'H' * len(classes), *sorted(classes)))
            original_total += len(methods)
            expanded_total += len(expanded)
            classes_total += len(classes)
    if pos != len(data):
        raise ValueError('unexpected trailing profile data')
    return output, dict(dex_entries=count, original_method_ids=original_total,
                        expanded_method_ids=expanded_total, resolved_types=classes_total,
                        profile_bytes=len(output))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('profile', type=Path)
    parser.add_argument('apk', type=Path)
    parser.add_argument('output', type=Path)
    args = parser.parse_args()
    try:
        output, summary = expand(args.profile, args.apk)
        fd = os.open(args.output, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600)
        with os.fdopen(fd, 'wb') as stream:
            stream.write(output)
    except (OSError, ValueError, KeyError, struct.error, zipfile.BadZipFile) as exc:
        parser.error(str(exc))
    print(json.dumps(summary, sort_keys=True))


if __name__ == '__main__':
    main()
