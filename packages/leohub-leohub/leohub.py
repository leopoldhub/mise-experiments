"""Manage profiles and updates for an enrolled LeoHub workstation."""

import argparse
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tomllib


def enrollment():
    info = subprocess.check_output(['mise', '--no-config', 'doctor', '--json'], cwd=Path.home())
    config = Path(json.loads(info)['dirs']['config'])
    fragment = config / 'conf.d' / '00-leohub-defaults.toml'
    if not fragment.is_file():
        raise ValueError(f'No LeoHub enrollment found in {config}. Enroll with mise bootstrap --from first.')
    text = fragment.read_text(encoding='utf-8-sig')
    if not text.startswith('# Managed by LeoHub enrollment.\n'):
        raise ValueError(f'{fragment} is not a managed LeoHub enrollment.')
    settings = tomllib.loads(text).get('vars', {})
    if not all(settings.get(key) for key in ('leohub_checkout', 'leohub_origin')):
        raise ValueError(f'Missing checkout or origin in {fragment}. Re-run the mise enrollment command.')
    return config, settings


def main():
    cli = argparse.ArgumentParser(prog='leohub', description=__doc__)
    commands = cli.add_subparsers(dest='command', required=True)
    commands.add_parser('list', help='list available profiles and show the current selection')
    join = commands.add_parser('join', help='select a workstation profile')
    join.add_argument('profile', metavar='PROFILE')
    commands.add_parser('leave', help='return to common defaults without a profile')
    commands.add_parser('update', help='update mise and sync the enrolled workstation')
    args = cli.parse_args()

    config, settings = enrollment()
    checkout = Path(settings['leohub_checkout'])
    current = settings.get('leohub_profile', '')
    if not checkout.is_dir():
        raise ValueError(f'Enrollment checkout not found: {checkout}')
    if args.command == 'update':
        script = checkout / 'scripts' / 'sync-workstation.ps1'
        subprocess.run(['powershell.exe', '-NoProfile', '-NonInteractive', '-File', str(script),
                        '-ConfigDir', str(config)], cwd=Path.home(), check=True)
        return 0
    profiles = sorted(p.stem for p in (checkout / 'profiles').glob('*.toml')
                      if p.is_file() and re.fullmatch(r'[a-z0-9][a-z0-9-]*', p.stem))
    if args.command == 'list':
        print(f'Current profile: {current or "(none)"}')
        print('Available profiles:', ', '.join(profiles) or '(none)')
        return 0

    profile = args.profile if args.command == 'join' else ''
    if args.command == 'join' and profile not in profiles:
        cli.error(f'unknown profile {profile!r}; use "leohub list" to see available profiles')
    # Use the same checkout and origin as enrollment; never edit personal configs.
    # An explicit empty selection must win even if mise has a saved environment.
    env = dict(os.environ, LEOHUB_NO_PROFILE='0' if profile else '1')
    command = ['mise', '-E', profile] if profile else ['mise']
    command += ['bootstrap', '--from', settings['leohub_origin'], '--from-dir', str(checkout), '--update', '--yes']
    subprocess.run(command, cwd=Path.home(), env=env, check=True)
    print(f'Current profile: {profile or "(none)"}')
    return 0


if __name__ == '__main__':
    try:
        sys.exit(main())
    except subprocess.CalledProcessError as error:
        sys.exit(error.returncode)
    except (OSError, ValueError) as error:
        sys.exit(f'leohub: {error}')
