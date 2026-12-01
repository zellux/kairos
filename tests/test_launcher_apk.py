"""Table-level DEX delivery fixtures; these are not bootable Android APKs."""
import hashlib
import importlib.util
from pathlib import Path
import struct
import tempfile
import unittest
import zipfile
import zlib

SPEC = importlib.util.spec_from_file_location('launcher_apk', Path(__file__).resolve().parents[1] / 'scripts/verify-launcher-apk.py')
MODULE = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(MODULE)
HELPER = 'Lorg/kairos/launcher/AppDetails$VersionPattern;'
OBJECT = 'Ljava/lang/Object;'


def seal(data):
    data = bytearray(data)
    data[12:32] = hashlib.sha1(data[32:]).digest()
    struct.pack_into('<I', data, 8, zlib.adler32(data[12:]) & 0xffffffff)
    return bytes(data)


def dex(definitions, references=()):
    definitions = sorted(set(definitions))
    names = sorted(set(definitions) | set(references) | {OBJECT})
    string_start = 112
    type_start = string_start + len(names) * 4
    class_start = type_start + len(names) * 4
    data_start = class_start + len(definitions) * 32
    data = bytearray(data_start)
    data[:8] = b'dex\n035\0'
    for offset, value in [(36, 112), (40, 0x12345678), (56, len(names)), (60, string_start),
                          (64, len(names)), (68, type_start), (96, len(definitions)),
                          (100, class_start), (108, data_start)]:
        struct.pack_into('<I', data, offset, value)
    for index, name in enumerate(names):
        struct.pack_into('<I', data, string_start + index * 4, len(data))
        struct.pack_into('<I', data, type_start + index * 4, index)
        length = len(name)
        while length >= 128:
            data.append((length & 127) | 128)
            length >>= 7
        data.append(length)
        data.extend(name.encode('ascii') + b'\0')
    for index, name in enumerate(definitions):
        struct.pack_into('<8I', data, class_start + index * 32,
                         names.index(name), 1, names.index(OBJECT), 0, 0xffffffff, 0, 0, 0)
    struct.pack_into('<I', data, 32, len(data))
    struct.pack_into('<I', data, 104, len(data) - data_start)
    return seal(data)


class LauncherApkTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.apk = Path(self.tmp.name) / 'fixture.apk'

    def package(self, primary, **secondary):
        with zipfile.ZipFile(self.apk, 'w') as archive:
            archive.writestr('AndroidManifest.xml', b'fixture; only presence is checked')
            archive.writestr('classes.dex', primary)
            for name, data in secondary.items():
                archive.writestr(name, data)
        return MODULE.verify(self.apk)

    def test_entry_and_direct_helper_definitions_pass(self):
        self.assertEqual(self.package(dex(MODULE.REQUIRED | {HELPER}, [HELPER])), 4)

    def test_type_name_without_helper_definition_is_rejected(self):
        with self.assertRaisesRegex(ValueError, 'app types missing.*VersionPattern'):
            self.package(dex(MODULE.REQUIRED, [HELPER]))

    def test_array_reference_requires_its_app_component_definition(self):
        with self.assertRaisesRegex(ValueError, 'app types missing.*VersionPattern'):
            self.package(dex(MODULE.REQUIRED, ['[[' + HELPER]))
        self.assertEqual(self.package(dex(MODULE.REQUIRED | {HELPER}, ['[[' + HELPER])), 4)

    def test_platform_and_primitive_references_need_no_app_definition(self):
        self.assertEqual(self.package(dex(MODULE.REQUIRED, ['Landroid/app/Activity;', '[I', 'Z'])), 3)

    def test_contiguous_secondary_dex_can_supply_helper_definition(self):
        self.assertEqual(self.package(dex(MODULE.REQUIRED, [HELPER]), **{'classes2.dex': dex({HELPER})}), 4)

    def test_secondary_dex_after_a_gap_does_not_supply_a_definition(self):
        with self.assertRaisesRegex(ValueError, 'app types missing'):
            self.package(dex(MODULE.REQUIRED, [HELPER]), **{'classes3.dex': dex({HELPER})})

    def test_required_entry_can_be_defined_in_a_loaded_secondary_dex(self):
        self.assertEqual(self.package(dex(set()), **{'classes2.dex': dex(MODULE.REQUIRED)}), 3)

    def test_missing_required_entry_is_not_a_string_or_type_reference(self):
        with self.assertRaisesRegex(ValueError, 'entry point missing'):
            self.package(dex(MODULE.REQUIRED - {MODULE.ACTIVITY}, [MODULE.ACTIVITY]))

    def test_defined_classes_api_still_returns_only_definitions(self):
        self.assertEqual(MODULE.defined_classes(dex(MODULE.REQUIRED, [HELPER])), MODULE.REQUIRED)

    def test_long_descriptor_uleb128_is_read_without_truncation(self):
        name = MODULE.APP_NAMESPACE + 'Long' * 40 + ';'
        self.assertEqual(self.package(dex(MODULE.REQUIRED | {name}, [name])), 4)

    def test_bad_checksum_is_rejected(self):
        data = bytearray(dex(MODULE.REQUIRED))
        data[-2] ^= 1
        with self.assertRaisesRegex(ValueError, 'checksum mismatch'):
            self.package(data)

    def test_out_of_range_type_descriptor_index_is_rejected(self):
        data = bytearray(dex(MODULE.REQUIRED))
        type_start = struct.unpack_from('<I', data, 68)[0]
        struct.pack_into('<I', data, type_start, 0xffffffff)
        with self.assertRaisesRegex(ValueError, 'descriptor index'):
            self.package(seal(data))

    def test_out_of_range_class_type_is_rejected(self):
        data = bytearray(dex(MODULE.REQUIRED))
        class_start = struct.unpack_from('<I', data, 100)[0]
        struct.pack_into('<I', data, class_start, 0xffffffff)
        with self.assertRaisesRegex(ValueError, 'class type'):
            self.package(seal(data))


if __name__ == '__main__':
    unittest.main()
