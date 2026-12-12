"""Publish one package from its package.toml. Requires Python 3.11+ and mise."""

import argparse
import gzip
import hashlib
import io
import json
from pathlib import Path
import re
import shlex
import shutil
import subprocess
import tarfile
from tempfile import TemporaryDirectory
import tomllib
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo

ROOT = Path(__file__).resolve().parents[1]
ARTIFACTS = ROOT / 'artifacts'


def command(spec, key):
    args = shlex.split(spec[key])
    if not args:
        raise ValueError(f'Empty {key} command')
    # npm consumes the separator and passes subsequent arguments to scripts.start.
    if key == 'run' and args == ['npm', 'start']:
        args.append('--')
    tools = spec.get('tools', [])
    return ['mise', 'exec', *tools, '--', *args] if tools else args


def launcher(spec):
    args = command(spec, 'run')
    for arg in args:
        if not re.fullmatch(r'[A-Za-z0-9_./:@=-]+', arg):
            raise ValueError(f'Unsupported token in Windows launcher: {arg!r}')
    lines = [
        '@echo off',
        'setlocal DisableDelayedExpansion',
        'set "LEOHUB_CALLER_CWD=%CD%"',
        'set "npm_config_loglevel=silent"',
        'pushd "%~dp0..\\app" || exit /b 1',
        ' '.join(args) + ' %*',
        'set "status=%ERRORLEVEL%"',
        'popd',
        'exit /b %status%',
    ]
    return ('\r\n'.join(lines) + '\r\n').encode()


def zip_entry(archive, name, data):
    entry = ZipInfo(name)  # fixed timestamp and permissions across build hosts
    entry.create_system = 3
    entry.external_attr = 0o100644 << 16
    archive.writestr(entry, data, compress_type=ZIP_DEFLATED)


def python_console(app, spec, archive):
    # t32.exe from the distlib 0.4.0 PyPI wheel (distlib/t32.exe): run the appended __main__.py ZIP as a Python
    # application. The stub forwards argv to mise.exe without a command shell.
    runtime, = spec['tools']
    if not re.fullmatch(r'python@[0-9]+(?:\.[0-9]+)*', runtime):
        raise ValueError('python_console requires one versioned Python runtime')
    script = app / spec['python_console']
    if script.suffix != '.py' or not script.resolve().is_relative_to(app):
        raise ValueError('python_console must identify a Python file in the package')
    if 'apply' in spec or 'run' in spec:
        raise ValueError('python_console is a standalone CLI entry point')
    payload = io.BytesIO()
    with ZipFile(payload, 'w') as executable:
        zip_entry(executable, '__main__.py', script.read_bytes())
    launcher_dir = ROOT / 'scripts/distlib'
    shebang = f'#!mise.exe exec {runtime} -- python\n'.encode('ascii')
    zip_entry(archive, f"bin/{spec['name']}.exe",
              (launcher_dir / 't32.exe').read_bytes() + shebang + payload.getvalue())
    zip_entry(archive, 'licenses/distlib.txt', (launcher_dir / 'LICENSE.txt').read_bytes())


def build(source, spec):
    payload = io.BytesIO()
    with TemporaryDirectory() as temp:
        app = Path(temp) / 'app'
        shutil.copytree(source, app, ignore=shutil.ignore_patterns('node_modules', '.git'))
        if 'build' in spec:
            subprocess.run(command(spec, 'build'), cwd=app, check=True)
        with ZipFile(payload, 'w') as archive:
            if 'python_console' in spec:
                python_console(app, spec, archive)
            else:
                entrypoint = launcher(spec)
                zip_entry(archive, f"bin/leohub-{spec['name']}.cmd", entrypoint)
                if spec.get('short_launcher', False):
                    zip_entry(archive, f"bin/{spec['name']}.cmd", entrypoint)
            for item in spec['files']:
                path = app / item
                if not path.exists() or not path.resolve().is_relative_to(app):
                    raise ValueError(f'Missing or invalid package file: {item}')
                files = sorted(path.rglob('*'), key=lambda p: p.parts) if path.is_dir() else [path]
                for file in files:
                    if file.is_file():
                        zip_entry(archive, 'app/' + file.relative_to(app).as_posix(), file.read_bytes())
    return payload.getvalue()


def bundle_static_site(output, catalog):
    # Keep immutable published bytes (including old pins). Add unpublished local versions.
    hosted = json.loads((ARTIFACTS / 'catalog.json').read_text(encoding='utf-8'))
    release_dirs = {}
    for name, tool in catalog.items():
        item = hosted.setdefault(name, {'description': tool['description'], 'releases': []})
        published_versions = {release['version'] for release in item['releases']}
        for release in tool['releases']:
            if release['version'] not in published_versions:
                item['description'] = tool['description']
                item['releases'].append(release)
                release_dirs[name, release['version']] = output
        item['releases'].sort(key=lambda release: tuple(map(int, release['version'].split('.'))))

    runtime = ['common.toml', 'defaults.toml.tera', 'metadata.lua', 'user-environment.json',
               'scripts/apply-selected.ps1', 'scripts/apply-user-environment.ps1',
               'scripts/register-startup-sync.ps1', 'scripts/sync-workstation.cmd', 'scripts/sync-workstation.ps1',
               'scripts/winget-app.ps1', 'scripts/winget-options.json']
    for pattern in ('profiles/*.toml', 'hooks/*.lua', 'lib/*.lua'):
        runtime.extend(path.relative_to(ROOT).as_posix() for path in ROOT.glob(pattern)
                       if not path.name.startswith('.') and not path.name.endswith('.local.toml'))
    members = {member: (ROOT / member, None) for member in runtime}
    for name, tool in hosted.items():
        for release in tool['releases']:
            if 'winget' in release:
                continue
            version = release['version']
            filename = f'leohub-{name}-{version}.zip'
            if not re.fullmatch(r'[a-z0-9.-]+', filename):
                raise ValueError(f'Invalid release filename: {filename!r}')
            directory = release_dirs.get((name, version), ARTIFACTS)
            members['artifacts/releases/' + filename] = (directory / 'releases' / filename, release['sha256'])

    target = output / 'leohub-static.tar.gz'
    with TemporaryDirectory(dir=output) as temp:
        staged = Path(temp) / target.name
        # Ship the same enrollment config, without the checkout-only tools and build task.
        enrollment, marker, _ = (ROOT / 'mise.toml').read_text(encoding='utf-8').partition(
            '# Contributor build configuration\n')
        if not marker:
            raise ValueError('Missing contributor configuration boundary in mise.toml')
        config = Path(temp) / 'mise.toml'
        config.write_bytes(enrollment.rstrip().encode() + b'\n')
        members['mise.toml'] = (config, None)
        index = Path(temp) / 'catalog.json'
        index.write_bytes((json.dumps(hosted, indent=2, sort_keys=True) + '\n').encode())
        members['artifacts/catalog.json'] = (index, None)
        with (staged.open('wb') as raw,
              gzip.GzipFile(filename='', fileobj=raw, mode='wb', mtime=0) as compressed,
              tarfile.open(fileobj=compressed, mode='w|') as archive):
            for member, (source, checksum) in sorted(members.items()):
                data = source.read_bytes()
                if checksum is not None and hashlib.sha256(data).hexdigest() != checksum:
                    raise ValueError(f'Checksum mismatch for {member}')
                entry = tarfile.TarInfo(member)  # fixed timestamp, owner and permissions
                entry.size = len(data)
                archive.addfile(entry, io.BytesIO(data))
        staged.replace(target)
    print(f'Static hosting archive: {target}')


def validate_winget_options(options):
    schema = json.loads((ROOT / 'scripts/winget-options.json').read_text(encoding='utf-8'))
    if not isinstance(options, dict) or options.keys() - schema.keys():
        raise ValueError('winget_options accepts install and upgrade lists')
    for operation, args in options.items():
        if not isinstance(args, list) or not all(isinstance(arg, str) and arg.strip() and
                not any(c in arg for c in '\0\r\n') for arg in args):
            raise ValueError(f'Expected an array of nonempty arguments for {operation}')
        index = 0
        while index < len(args):
            flag = args[index]
            if flag not in schema[operation]:
                raise ValueError(f'Unsupported WinGet {operation} option: {flag}')
            index += 1 + schema[operation][flag]
            if index > len(args):
                raise ValueError(f'Missing value for {flag}')


def publish(source, catalog, output):
    with (source / 'package.toml').open('rb') as manifest:
        spec = tomllib.load(manifest)
    name = spec['name']
    version = spec['version']
    if not re.fullmatch(r'[a-z0-9]+(?:-[a-z0-9]+)*', name):
        raise ValueError('Expected a lowercase, hyphen-separated tool name')
    version_format = r'\d+(?:\.\d+){1,3}' if 'winget' in spec else r'(?:0|[1-9][0-9]*)(?:\.(?:0|[1-9][0-9]*)){2}'
    if not re.fullmatch(version_format, version, re.ASCII):
        raise ValueError('Expected a dotted numeric release version')
    if 'apply' in spec and spec['apply'] not in ('install', 'sync'):
        raise ValueError('apply must be "install" or "sync"')
    if output != ARTIFACTS:
        # A local build describes the working tree, not published version history.
        catalog.pop(name, None)
    tool = catalog.setdefault(name, {'releases': []})
    record = {'version': version}
    if 'winget' in spec:
        package_id = spec['winget']
        if not isinstance(package_id, str) or not re.fullmatch(r'[A-Za-z0-9]+[A-Za-z0-9._+-]*', package_id):
            raise ValueError('Expected an exact WinGet package ID')
        if spec.keys() - {'name', 'version', 'description', 'winget', 'winget_version', 'winget_options', 'winget_scope', 'winget_source'}:
            raise ValueError('WinGet packages have no build, run, files or apply settings')
        for other, item in catalog.items():
            for release in item['releases']:
                existing_id = release.get('winget', '').lower()
                if other == name and existing_id != package_id.lower():
                    raise ValueError(f'Cannot change the provider or WinGet ID of {name}')
                if other != name and existing_id == package_id.lower():
                    raise ValueError('A WinGet ID and LeoHub name must have a stable one-to-one mapping')
        record['winget'] = package_id
        if 'winget_source' in spec:
            if spec['winget_source'] not in ('winget', 'msstore'):
                raise ValueError('winget_source must be winget or msstore')
            record['winget_source'] = spec['winget_source']
        if 'winget_scope' in spec:
            if spec['winget_scope'] not in ('user', 'machine', 'auto'):
                raise ValueError('winget_scope must be user, machine or auto')
            record['winget_scope'] = spec['winget_scope']
        if 'winget_version' in spec:
            target = spec['winget_version']
            if target != 'latest' and not re.fullmatch(version_format, target, re.ASCII):
                raise ValueError('winget_version must be latest or a dotted numeric version')
            record['winget_version'] = target
        if 'winget_options' in spec:
            validate_winget_options(spec['winget_options'])
            record['winget_options'] = spec['winget_options']
    else:
        if not isinstance(spec.get('short_launcher', False), bool):
            raise ValueError('short_launcher must be true or false')
        if spec.keys() & {'winget_version', 'winget_options', 'winget_scope', 'winget_source'}:
            raise ValueError('WinGet settings require a winget package ID')
        if any('winget' in release for release in tool['releases']):
            raise ValueError('Cannot change a WinGet tool into an archive tool')
        data = build(source, spec)
        archive = output / 'releases' / f'leohub-{name}-{version}.zip'
        if output == ARTIFACTS and archive.exists() and archive.read_bytes() != data:
            raise ValueError(f'{archive.name} already exists with different contents; bump the version')
        record['sha256'] = hashlib.sha256(data).hexdigest()
        if 'apply' in spec:
            record['apply'] = spec['apply']
    previous = next((r for r in tool['releases'] if r['version'] == version), None)
    if previous and previous != record:
        raise ValueError(f'{name}@{version} already exists with different contents; bump the version')
    tool['description'] = spec['description']
    if not previous:
        tool['releases'].append(record)
        tool['releases'].sort(key=lambda r: tuple(map(int, r['version'].split('.'))))
    if 'sha256' in record:
        archive.write_bytes(data)
    print(f'antenia:{name}@{version}: {record}')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--local', action='store_true', help='Write rebuildable outputs under dist/')
    parser.add_argument('package_dir', nargs='?', type=Path,
                        help='Package directory (default with --local: all packages)')
    args = parser.parse_args()
    if not args.local and not args.package_dir:
        parser.error('provide a package directory to publish, or use --local to build all packages')

    output = ROOT / 'dist' if args.local else ARTIFACTS
    (output / 'releases').mkdir(parents=True, exist_ok=True)
    index = output / 'catalog.json'
    if args.package_dir:
        catalog = {} if args.local and not index.exists() else json.loads(index.read_text(encoding='utf-8'))
        publish(args.package_dir, catalog, output)
    else:
        catalog = {}
        for manifest in sorted((ROOT / 'packages').glob('*/package.toml')):
            publish(manifest.parent, catalog, output)
    index.write_text(json.dumps(catalog, indent=2, sort_keys=True) + '\n', encoding='utf-8')
    if args.local:
        bundle_static_site(output, catalog)
