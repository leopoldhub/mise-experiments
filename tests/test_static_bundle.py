import hashlib
import json
from pathlib import Path
import runpy
import tarfile
from tempfile import TemporaryDirectory
import tomllib
import unittest

ROOT = Path(__file__).resolve().parents[1]
bundle = runpy.run_path(str(ROOT / 'scripts/build-release.py'))['bundle_static_site']


class StaticBundleTest(unittest.TestCase):
    def test_workstation_layout_and_published_pins(self):
        with TemporaryDirectory() as temp:
            output = Path(temp)
            # Even a single-package local build must keep the published catalog usable.
            (output / 'releases').mkdir()
            fixture = b'unpublished release fixture'
            (output / 'releases/leohub-fixture-0.1.0.zip').write_bytes(fixture)
            bundle(output, {'fixture': {'description': 'fixture', 'releases': [
                {'version': '0.1.0', 'sha256': hashlib.sha256(fixture).hexdigest()}]}})
            with tarfile.open(output / 'leohub-static.tar.gz') as archive:
                self.assertEqual(archive.extractfile('artifacts/releases/leohub-fixture-0.1.0.zip').read(), fixture)
                hosted = json.load(archive.extractfile('artifacts/catalog.json'))
                del hosted['fixture']
                self.assertEqual(hosted, json.loads((ROOT / 'artifacts/catalog.json').read_bytes()))
                for name, tool in hosted.items():
                    for release in tool['releases']:
                        if 'sha256' in release:
                            path = f"artifacts/releases/leohub-{name}-{release['version']}.zip"
                            self.assertEqual(hashlib.sha256(archive.extractfile(path).read()).hexdigest(), release['sha256'])
                config = tomllib.load(archive.extractfile('mise.toml'))
                self.assertIn(config['dotfiles']['leohub-defaults']['source'], archive.getnames())
                for path in ('common.toml', 'profiles/dev.toml', 'user-environment.json', 'metadata.lua',
                             'hooks/backend_install.lua', 'lib/catalog.lua', 'lib/winget.lua',
                             'scripts/winget-app.ps1', 'scripts/winget-options.json', 'scripts/apply-selected.ps1',
                             'scripts/apply-user-environment.ps1', 'scripts/register-startup-sync.ps1', 'scripts/sync-workstation.cmd', 'scripts/sync-workstation.ps1'):
                    self.assertIn(path, archive.getnames())
                self.assertNotIn('scripts/build-release.py', archive.getnames())
