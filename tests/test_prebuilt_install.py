"""Offline checks for host/install-prebuilt.sh."""
import gzip
import hashlib
import os
from pathlib import Path
import shutil
import stat
import subprocess
import tarfile
import tempfile
import unittest

ANDROID = Path(__file__).resolve().parents[1]
INSTALLER = ANDROID / 'host/install-prebuilt.sh'


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class PrebuiltInstallTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.bin = self.root / 'bin'
        self.bin.mkdir()
        self.kit = self.root / 'kit'
        self.kit.mkdir()
        self.dest = self.root / 'android'
        self.log = self.root / 'install-reader.log'

        self.sh_launcher = self.root / 'sh_integration_launcher'
        self.sh_launcher.write_text('#!/bin/sh\nexit 0\n')
        self.sh_launcher.chmod(0o755)
        self.fbink = self.root / 'fbink'
        self.fbink.write_text('#!/bin/sh\nexit 0\n')
        self.fbink.chmod(0o755)

        self._write_stub('busybox', '''#!/bin/sh
cmd=$1
shift
case "$cmd" in
    flock) exit 0 ;;
    awk) exec awk "$@" ;;
    sha256sum)
        if [ "${1:-}" = -c ]; then
            manifest=$2
            python3 -c '
import hashlib, pathlib, sys
ok = True
for raw in pathlib.Path(sys.argv[1]).read_text().splitlines():
    if not raw.strip():
        continue
    expected, name = raw.split(None, 1)
    name = name.lstrip("*")
    actual = hashlib.sha256(pathlib.Path(name).read_bytes()).hexdigest()
    if actual != expected:
        sys.stderr.write(f"{name}: FAILED\\n")
        ok = False
sys.exit(0 if ok else 1)
' "$manifest"
            exit $?
        fi
        exit 1 ;;
    *) exit 1 ;;
esac
''')
        self._write_stub('df', '''#!/bin/sh
echo "Filesystem 1024-blocks Used Available Capacity Mounted on"
echo "fake 2000000 100000 ${TEST_FREE_KB:-2000000} 5% /"
''')
        self._build_bundle()

    def _write_stub(self, name: str, body: str):
        path = self.bin / name
        path.write_text(body)
        path.chmod(0o755)

    def _build_bundle(self):
        shutil.copy(INSTALLER, self.kit / 'install-prebuilt.sh')
        (self.kit / 'install-prebuilt.sh').chmod(0o755)

        # root.tgz
        root_stage = self.root / 'root-stage'
        (root_stage / 'root').mkdir(parents=True)
        (root_stage / 'root/init').write_bytes(b'init-bin')
        (root_stage / 'root/init.container.rc').write_text('on init\n')
        with tarfile.open(self.kit / 'root.tgz', 'w:gz') as tf:
            tf.add(root_stage / 'root', arcname='root')

        # system.img.gz and data.img.gz + images.sha256
        sys_raw = b'fake-system-image-bytes'
        data_raw = b'fake-data-image-bytes'
        with gzip.open(self.kit / 'system.img.gz', 'wb') as gf:
            gf.write(sys_raw)
        with gzip.open(self.kit / 'data.img.gz', 'wb') as gf:
            gf.write(data_raw)
        (self.kit / 'images.sha256').write_text(
            f'{hashlib.sha256(sys_raw).hexdigest()}  system.img\n'
            f'{hashlib.sha256(data_raw).hexdigest()}  data.img\n'
        )

        # Helpers
        for helper in ('container-enter', 'kindle-input-test', 'kindle-loop-cache', 'slirp4netns'):
            p = self.kit / helper
            p.write_bytes(f'bin-{helper}'.encode())
            p.chmod(0o644)
        (self.kit / 'kindle-launch-probe.jar').write_bytes(b'jar-bytes')

        # reader-host-update.tgz + .sha256
        host_stage = self.root / 'host-stage'
        host_stage.mkdir()
        install_reader = host_stage / 'android-install-reader.sh'
        install_reader.write_text(
            '#!/bin/sh\n'
            'set -eu\n'
            f'printf "%s %s\\n" "$1" "$2" >>"{self.log}"\n'
        )
        install_reader.chmod(0o755)
        (host_stage / 'kairos-home.sh').write_text('#!/bin/sh\n# KAIROS_HOME_ENTRY_V1\n')
        (host_stage / 'READER_SHA256SUMS').write_text(
            f'{sha256(install_reader)}  ./android-install-reader.sh\n'
            f'{sha256(host_stage / "kairos-home.sh")}  ./kairos-home.sh\n'
        )
        with tarfile.open(self.kit / 'reader-host-update.tgz', 'w:gz') as tf:
            for item in ('android-install-reader.sh', 'kairos-home.sh', 'READER_SHA256SUMS'):
                tf.add(host_stage / item, arcname=item)
        (self.kit / 'reader-host-update.sha256').write_text(
            f'{sha256(self.kit / "reader-host-update.tgz")}  reader-host-update.tgz\n'
        )

        (self.kit / 'MANIFEST.txt').write_text('version: 0.1-dev\n')

        manifest_files = [
            'install-prebuilt.sh',
            'MANIFEST.txt',
            'root.tgz',
            'system.img.gz',
            'data.img.gz',
            'container-enter',
            'kindle-input-test',
            'kindle-loop-cache',
            'kindle-launch-probe.jar',
            'slirp4netns',
            'reader-host-update.tgz',
            'reader-host-update.sha256',
            'images.sha256',
        ]
        (self.kit / 'SHA256SUMS').write_text(
            ''.join(f'{sha256(self.kit / f)}  {f}\n' for f in manifest_files)
        )

    def run_installer(self, **env_overrides):
        env = dict(
            os.environ,
            PATH=str(self.bin) + os.pathsep + os.environ['PATH'],
            KAIROS_SKIP_ROOT_CHECK='1',
            KAIROS_INSTALL_DIR=str(self.dest),
            KAIROS_VNDBINDER='/dev/null',
            KAIROS_SH_LAUNCHER=str(self.sh_launcher),
            KAIROS_FBINK=str(self.fbink),
        )
        env.update(env_overrides)
        return subprocess.run(
            ['sh', str(self.kit / 'install-prebuilt.sh')],
            env=env,
            capture_output=True,
            text=True,
            timeout=20,
        )

    def test_fresh_install_succeeds_and_installs_kairos_entry(self):
        result = self.run_installer()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn('KAIROS_PREBUILT_INSTALL_PASS', result.stdout)
        self.assertEqual((self.dest / 'system.img').read_bytes(), b'fake-system-image-bytes')
        self.assertEqual((self.dest / 'data.img').read_bytes(), b'fake-data-image-bytes')
        self.assertEqual((self.dest / 'root/init').read_bytes(), b'init-bin')
        self.assertEqual((self.dest / 'MANIFEST.txt').read_text(), 'version: 0.1-dev\n')
        for helper in ('container-enter', 'kindle-input-test', 'kindle-loop-cache', 'slirp4netns'):
            mode = stat.S_IMODE((self.dest / helper).stat().st_mode)
            self.assertEqual(mode, 0o755, helper)
        jar_mode = stat.S_IMODE((self.dest / 'kindle-launch-probe.jar').stat().st_mode)
        self.assertEqual(jar_mode, 0o644)
        self.assertEqual(self.log.read_text().splitlines(), ['check kairos', 'install kairos'])

    def test_refuses_existing_destination_without_modifying_it(self):
        self.dest.mkdir()
        sentinel = self.dest / 'data.img'
        sentinel.write_bytes(b'existing-user-books')
        result = self.run_installer()
        self.assertNotEqual(result.returncode, 0)
        self.assertIn('Refusing to overwrite', result.stderr)
        self.assertEqual(sentinel.read_bytes(), b'existing-user-books')

    def test_rejects_tampered_bundle_and_leaves_no_partial_install(self):
        (self.kit / 'slirp4netns').write_bytes(b'tampered')
        result = self.run_installer()
        self.assertNotEqual(result.returncode, 0)
        self.assertFalse(self.dest.exists())

    def test_rejects_insufficient_free_space(self):
        result = self.run_installer(TEST_FREE_KB='100000')
        self.assertNotEqual(result.returncode, 0)
        self.assertIn('Need at least', result.stderr)
        self.assertFalse(self.dest.exists())

    def test_rejects_missing_prerequisites(self):
        result = self.run_installer(KAIROS_VNDBINDER=str(self.root / 'missing-binder'))
        self.assertNotEqual(result.returncode, 0)
        self.assertIn('Binder', result.stderr)

        result = self.run_installer(KAIROS_FBINK=str(self.root / 'missing-fbink'))
        self.assertNotEqual(result.returncode, 0)
        self.assertIn('FBInk', result.stderr)

    def test_split_install_places_runtime_and_images_separately(self):
        images_dest = self.root / 'vfat-images'
        result = self.run_installer(KAIROS_IMAGES_DIR=str(images_dest))
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn(f'KAIROS_PREBUILT_INSTALL_PASS dest={self.dest} images={images_dest}', result.stdout)
        self.assertEqual((self.dest / 'images.dir').read_text().strip(), str(images_dest))
        self.assertEqual((images_dest / 'system.img').read_bytes(), b'fake-system-image-bytes')
        self.assertEqual((images_dest / 'data.img').read_bytes(), b'fake-data-image-bytes')
        self.assertFalse((self.dest / 'system.img').exists())
        self.assertEqual((self.dest / 'root/init').read_bytes(), b'init-bin')
        self.assertEqual(self.log.read_text().splitlines(), ['check kairos', 'install kairos'])

    def test_split_install_refuses_existing_images_dir(self):
        images_dest = self.root / 'vfat-images'
        images_dest.mkdir()
        (images_dest / 'data.img').write_bytes(b'keep')
        result = self.run_installer(KAIROS_IMAGES_DIR=str(images_dest))
        self.assertNotEqual(result.returncode, 0)
        self.assertIn('Refusing to overwrite existing image directory', result.stderr)
        self.assertFalse(self.dest.exists())
        self.assertEqual((images_dest / 'data.img').read_bytes(), b'keep')


if __name__ == '__main__':
    unittest.main()
