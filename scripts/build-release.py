"""Stage files for an internal static server and refresh the Git bucket."""

import argparse
import hashlib
import json
from pathlib import Path
from shutil import copyfile
from urllib.parse import urlsplit
from zipfile import ZipFile, ZipInfo

ROOT = Path(__file__).resolve().parents[1]
BUCKET = ROOT / 'bucket'
DIST = ROOT / 'dist'


def load_json(path):
    return json.loads(path.read_text(encoding='utf-8'))


def save_manifest(path, manifest):
    path.write_text(json.dumps(manifest, indent=2) + '\n', encoding='utf-8', newline='\n')


def build(base_url, node_zip):
    runtime_path = BUCKET / 'leohub-node26.json'
    runtime = load_json(runtime_path)
    windows = runtime['architecture']['64bit']
    if hashlib.sha256(node_zip.read_bytes()).hexdigest() != windows['hash']:
        raise SystemExit('Wrong Node archive: expected SHA-256 ' + windows['hash'])

    runtime_dir = DIST / runtime_path.stem / runtime['version']
    runtime_dir.mkdir(parents=True, exist_ok=True)
    archive = runtime_dir / (windows['extract_dir'] + '.zip')
    copyfile(node_zip, archive)
    windows['url'] = base_url + '/' + archive.relative_to(DIST).as_posix()
    save_manifest(runtime_path, runtime)

    for name in ('leohub-digest', 'leohub-verify'):
        path = BUCKET / (name + '.json')
        manifest = load_json(path)
        source = ROOT / 'packages' / name
        version = manifest['version']
        if name == 'leohub-digest' and load_json(source / 'package.json')['version'] != version:
            raise SystemExit('Digest version mismatch between package.json and the bucket')
        directory = DIST / name / version
        directory.mkdir(parents=True, exist_ok=True)
        archive = directory / f'{name}-{version}.zip'
        files = [manifest['bin']]
        if name == 'leohub-digest':
            files.extend(['package.json', 'digest.js'])
        with ZipFile(archive, 'w') as package:
            for filename in files:
                # Fixed ZIP metadata keeps the checksum identical across build machines.
                entry = ZipInfo(filename)
                entry.create_system = 3
                entry.external_attr = 0o100644 << 16
                package.writestr(entry, (source / filename).read_bytes())
        manifest['url'] = base_url + '/' + archive.relative_to(DIST).as_posix()
        manifest['hash'] = hashlib.sha256(archive.read_bytes()).hexdigest()
        save_manifest(path, manifest)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('base_url', help='Internal HTTPS location that serves dist/')
    parser.add_argument('node_zip', type=Path, help='Approved upstream Windows x64 Node ZIP')
    args = parser.parse_args()
    url = urlsplit(args.base_url)
    if url.scheme != 'https' or not url.hostname or url.username or url.password or url.query or url.fragment:
        parser.error('Use an HTTPS base URL without credentials, query, or fragment')
    build(args.base_url.rstrip('/'), args.node_zip)
