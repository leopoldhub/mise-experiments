"""Build deterministic mise tool archives. Only the publisher needs Python."""

import argparse
import hashlib
import io
import json
from pathlib import Path
from zipfile import ZipFile, ZipInfo

ROOT = Path(__file__).resolve().parents[1]
PACKAGES = {
    'leohub-digest': ['digest.js', 'package.json', 'leohub-digest.cmd', 'leohub-digest'],
    'leohub-uuid': ['leohub-uuid.ps1', 'leohub-uuid.cmd', 'leohub-uuid'],
    'leohub-verify': ['leohub-verify.ps1', 'leohub-verify.cmd', 'leohub-verify'],
}


def build(name, version):
    source = ROOT / 'packages' / name
    archive = ROOT / 'releases' / f'{name}-{version}.zip'
    archive.parent.mkdir(exist_ok=True)
    if name == 'leohub-digest':
        declared = json.loads((source / 'package.json').read_text(encoding='utf-8'))['version']
        if version != declared:
            raise SystemExit(f'Expected version {declared} from package.json')
    payload = io.BytesIO()
    with ZipFile(payload, 'w') as package:
        for filename in PACKAGES[name]:
            entry = ZipInfo('bin/' + filename)
            entry.create_system = 3
            entry.external_attr = (0o100755 if filename == name else 0o100644) << 16
            package.writestr(entry, (source / filename).read_bytes())
    data = payload.getvalue()
    if archive.exists() and archive.read_bytes() != data:
        raise SystemExit(f'{archive.name} already exists with different contents; bump the version')
    archive.write_bytes(data)
    print(f'{archive.name}: sha256:{hashlib.sha256(data).hexdigest()}')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('name', choices=PACKAGES)
    parser.add_argument('version', help='Numeric release version, e.g. 1.1.0')
    args = parser.parse_args()
    if not all(part.isascii() and part.isdigit() for part in args.version.split('.')):
        parser.error('expected a dotted numeric release version')
    build(args.name, args.version)
