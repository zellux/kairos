#!/usr/bin/env python3
"""Verify Kairos entry points and referenced app types in packaged DEX files."""
import hashlib
from pathlib import Path
import struct
import sys
import zipfile
import zlib

ACTIVITY = 'Lorg/kairos/launcher/LauncherActivity;'
REQUIRED = {ACTIVITY, 'Lorg/kairos/launcher/ManagerActivity;', 'Lorg/kairos/launcher/ApkProvider;'}
APP_NAMESPACE = 'Lorg/kairos/launcher/'


def _dex_info(dex):
    if len(dex) < 112 or dex[:4] != b'dex\n' or dex[7] != 0:
        raise ValueError('Invalid DEX header')

    def word(offset):
        if offset < 0 or offset + 4 > len(dex):
            raise ValueError('DEX offset outside file')
        return struct.unpack_from('<I', dex, offset)[0]

    if word(32) != len(dex) or word(36) != 112 or word(40) != 0x12345678:
        raise ValueError('Unsupported or truncated DEX')
    if word(8) != zlib.adler32(dex[12:]) & 0xffffffff:
        raise ValueError('DEX checksum mismatch')
    if dex[12:32] != hashlib.sha1(dex[32:]).digest():
        raise ValueError('DEX signature mismatch')

    def table(count_offset, stride):
        count, start = word(count_offset), word(count_offset + 4)
        if count and (start < 112 or start + count * stride > len(dex)):
            raise ValueError('DEX table outside file')
        return count, start

    strings, string_start = table(56, 4)
    types, type_start = table(64, 4)
    classes, class_start = table(96, 32)

    def descriptor(type_index):
        string_index = word(type_start + type_index * 4)
        if string_index >= strings:
            raise ValueError('Invalid DEX descriptor index')
        start = word(string_start + string_index * 4)
        # Skip the string's ULEB128 UTF-16 length. Class descriptors are ASCII
        # in this application, so normal UTF-8 decoding is sufficient here.
        for _ in range(5):
            if start >= len(dex):
                raise ValueError('Truncated DEX string')
            value = dex[start]
            start += 1
            if value < 128:
                break
        else:
            raise ValueError('Invalid DEX string length')
        end = dex.find(b'\0', start)
        if end < 0:
            raise ValueError('Unterminated DEX descriptor')
        return dex[start:end].decode('utf-8')

    type_names = [descriptor(index) for index in range(types)]
    result = set()
    for index in range(classes):
        type_index = word(class_start + index * 32)
        if type_index >= types:
            raise ValueError('Invalid DEX class type')
        result.add(type_names[type_index])
    return result, set(type_names)


def defined_classes(dex):
    return _dex_info(dex)[0]


def verify(apk):
    with zipfile.ZipFile(apk) as archive:
        archive.getinfo('AndroidManifest.xml')
        names = set(archive.namelist())
        classes, types = set(), set()
        index, name = 1, 'classes.dex'
        while True:
            definitions, references = _dex_info(archive.read(name))
            classes.update(definitions)
            types.update(references)
            index += 1
            name = f'classes{index}.dex'
            if name not in names:
                break
    if not REQUIRED.issubset(classes):
        raise ValueError('Kairos entry point missing from packaged DEX: ' + ', '.join(sorted(REQUIRED - classes)))
    own_types = {name.lstrip('[') for name in types if name.lstrip('[').startswith(APP_NAMESPACE)}
    missing = own_types - classes
    if missing:
        raise ValueError('Kairos app types missing from packaged DEX: ' + ', '.join(sorted(missing)))
    return len(classes)


if __name__ == '__main__':
    if len(sys.argv) != 2:
        sys.exit('usage: verify-launcher-apk.py KAIROS_APK')
    try:
        count = verify(Path(sys.argv[1]))
    except (ValueError, OSError, KeyError, zipfile.BadZipFile) as failure:
        sys.exit(str(failure))
    print('KAIROS_APK_VERIFIED classes=' + str(count))
