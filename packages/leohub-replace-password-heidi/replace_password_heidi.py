"""Update saved HeidiSQL session passwords for a database user on Windows."""

import argparse
import getpass
import secrets
import struct
import sys

DEFAULT_TARGET = r'HKCU:\Software\HeidiSQL\Servers'


def encode_password(password, shift):
    # HeidiSQL's apphelpers.pas uses UTF-16 code units for the four-digit format.
    # U+00FF also needs this path: the legacy modulo-255 format maps it to NUL.
    if any(ord(char) >= 255 for char in password):
        units = struct.iter_unpack('<H', password.encode('utf-16-le'))
        return ''.join(f'{(unit + shift) % 65536:04X}' for unit, in units) + f'{shift}0'
    values = (ord(char) + shift for char in password)
    return ''.join(f'{n if n <= 255 else n - 255:02X}' for n in values) + str(shift)


def registry_target(reg, target):
    hive, separator, path = target.replace('/', '\\').partition('\\')
    hives = {'HKCU': 'HKEY_CURRENT_USER', 'HKU': 'HKEY_USERS', 'HKLM': 'HKEY_LOCAL_MACHINE'}
    hive = hive.rstrip(':').upper()
    hive = hives.get(hive, hive)
    if hive not in hives.values() or not separator or not path.strip('\\'):
        raise ValueError(f'Expected a registry key path such as {DEFAULT_TARGET}')
    return getattr(reg, hive), path.rstrip('\\')


def matches_user(reg, key, user):
    try:
        value, _ = reg.QueryValueEx(key, 'User')
    except FileNotFoundError:
        return False
    return isinstance(value, str) and value.strip().casefold() == user.casefold()


def matching_sessions(reg, hive, root, user):
    matches = []
    pending = [root]
    while pending:
        path = pending.pop()
        with reg.OpenKey(hive, path) as key:
            if matches_user(reg, key, user):
                matches.append(path)
            count, _, _ = reg.QueryInfoKey(key)
            for i in range(count):
                pending.append(path + '\\' + reg.EnumKey(key, i))
    return sorted(matches)


def update_sessions(reg, hive, paths, user, encoded, dry_run):
    changed = 0
    access = reg.KEY_QUERY_VALUE if dry_run else reg.KEY_QUERY_VALUE | reg.KEY_SET_VALUE
    for path in paths:
        with reg.OpenKey(hive, path, 0, access) as key:
            # The session may have changed since scanning or confirmation.
            if not matches_user(reg, key, user):
                continue
            try:
                current, kind = reg.QueryValueEx(key, 'Password')
            except FileNotFoundError:
                current, kind = None, None
            if kind == reg.REG_SZ and current == encoded:
                continue
            if dry_run:
                action = 'created' if kind is None else 'replaced'
                print(f'[DRY-RUN] {path}: Password would be {action}')
            else:
                reg.SetValueEx(key, 'Password', 0, reg.REG_SZ, encoded)
                print(f'[UPDATED] {path}')
            changed += 1
    return changed


def parser():
    cli = argparse.ArgumentParser(prog='replace-password-heidi', description=__doc__, allow_abbrev=False)
    cli.add_argument('registry_path', nargs='?', help='alternate registry root (positional form of --target)')
    cli.add_argument('-target', '--target', help=f'registry root (default: {DEFAULT_TARGET})')
    cli.add_argument('-user', '--user', help='database username to match, ignoring case')
    cli.add_argument('-password', '--password', help='replacement password (omit for a hidden prompt)')
    cli.add_argument('-shift', '--shift', type=int, choices=range(1, 10), help='encoding shift (default: random)')
    cli.add_argument('-dry-run', '--dry-run', action='store_true', help='preview without changing the registry')
    cli.add_argument('-yes', '--yes', action='store_true', help='skip interactive confirmation')
    mode = cli.add_mutually_exclusive_group()
    mode.add_argument('-interactive', '--interactive', action='store_true', help='review inputs interactively')
    mode.add_argument('-non-interactive', '--non-interactive', action='store_true', help='never prompt')
    return cli


def run(reg, argv):
    cli = parser()
    args = cli.parse_args(argv)
    if reg is None:
        cli.error('this command requires the Windows registry')
    if args.target and args.registry_path:
        cli.error('specify the target only once')
    hive, root = registry_target(reg, args.target or args.registry_path or DEFAULT_TARGET)
    user = (args.user or '').strip()
    password = args.password
    review = args.interactive or not argv
    prompting = review or not user or not password
    if prompting:
        if args.non_interactive or not sys.stdin.isatty():
            cli.error('supply --user and --password when running without prompts')
        if review and user:
            user = input(f'Username to update [{user}]: ').strip() or user
        while not user:
            user = input('Username to update: ').strip()
        if review and password:
            password = getpass.getpass('New password [Enter to keep supplied value]: ') or password
        while not password:
            password = getpass.getpass('New password: ')
        if review:
            default = 'Y/n' if args.dry_run else 'y/N'
            answer = input(f'Dry run only? [{default}] ').strip().lower()
            if answer:
                if answer not in ('y', 'yes', 'n', 'no'):
                    raise ValueError('Expected yes or no; no changes made.')
                args.dry_run = answer in ('y', 'yes')
    paths = matching_sessions(reg, hive, root, user)
    if not paths:
        print(f'No HeidiSQL sessions found for user {user!r}.')
        return 0
    print(f'Found {len(paths)} matching session(s) for user {user!r}.')
    if prompting and not args.dry_run and not args.yes:
        if input('Update the saved passwords? [y/N] ').strip().lower() not in ('y', 'yes'):
            print('Cancelled.')
            return 1
    encoded = encode_password(password, args.shift or secrets.randbelow(9) + 1)
    changed = update_sessions(reg, hive, paths, user, encoded, args.dry_run)
    print(f'Sessions that would change: {changed}.' if args.dry_run else f'Sessions updated: {changed}.')
    return 0


if __name__ == '__main__':
    if sys.platform == 'win32':
        import winreg
    else:
        winreg = None
    try:
        sys.exit(run(winreg, sys.argv[1:]))
    except (OSError, ValueError, EOFError, KeyboardInterrupt) as error:
        sys.exit(f'Update stopped: {error or "input cancelled"}')
