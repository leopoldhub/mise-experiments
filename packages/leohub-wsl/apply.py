"""Ensure WSL and the Ubuntu distribution are installed; never remove them."""

import argparse
import os
import subprocess
import sys


def wsl_output(data):
    # Older wsl.exe versions ignore WSL_UTF8 when output is redirected.
    encoding = 'utf-16-le' if b'\x00' in data else 'utf-8-sig'
    return data.decode(encoding, errors='replace').lstrip('\ufeff').strip()


def list_ubuntu():
    result = subprocess.run(['wsl.exe', '--list', '--all', '--quiet'], stdin=subprocess.DEVNULL,
                            stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                            env={**os.environ, 'WSL_UTF8': '1'})
    names = wsl_output(result.stdout)
    listed = result.returncode == 0 and any(name.strip().casefold() == 'ubuntu' for name in names.splitlines())
    return listed, f'wsl --list --all --quiet (exit {result.returncode}): {names or wsl_output(result.stderr) or "(empty)"}'


def ubuntu_app_installed():
    # The legacy Ubuntu Store launcher registers its distro on first interactive launch.
    # Match the exact unversioned package family for this user, not any Ubuntu release.
    query = ("$ErrorActionPreference = 'Stop'; "
             "Get-AppxPackage -Name CanonicalGroupLimited.Ubuntu | "
             "Select-Object -ExpandProperty PackageFamilyName")
    result = subprocess.run(['powershell.exe', '-NoProfile', '-NonInteractive', '-Command', query],
                            stdout=subprocess.PIPE, check=True)
    return b'canonicalgrouplimited.ubuntu_79rhkp1fndgsc' in result.stdout.lower().splitlines()


def platform_ready():
    return subprocess.run(['wsl.exe', '--version'], stdin=subprocess.DEVNULL,
                          stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL).returncode == 0


def require_success(result):
    if result.returncode == 3010:  # ERROR_SUCCESS_REBOOT_REQUIRED
        raise SystemExit('WSL activation requires a Windows restart. Restart, then retry installation.')
    result.check_returncode()


def apply():
    if list_ubuntu()[0]:
        return
    if not platform_ready():
        # Elevate the machine prerequisite only. Registering Ubuntu in that process
        # could install it for a different account if UAC requests admin credentials.
        elevate = ("$ErrorActionPreference = 'Stop'; "
                   "$p = Start-Process -FilePath wsl.exe -ArgumentList '--install','--no-distribution' "
                   "-Verb RunAs -Wait -PassThru; exit $p.ExitCode")
        result = subprocess.run(['powershell.exe', '-NoProfile', '-NonInteractive', '-Command', elevate])
        if result.returncode not in (0, 3010):
            raise SystemExit(f'WSL platform setup failed (exit {result.returncode}). In an administrator '
                             'PowerShell run wsl.exe --install --no-distribution, restart if prompted, '
                             'then retry mise as the enrolled user.')
        require_success(result)
        if not platform_ready():
            raise SystemExit('WSL is not ready after platform setup. Restart Windows, then retry installation.')
        if list_ubuntu()[0]:
            return
    if ubuntu_app_installed():
        print('Ubuntu is installed for this user. Open Ubuntu from Start to complete first-run setup.')
        return
    result = subprocess.run(['wsl.exe', '--install', '--distribution', 'Ubuntu', '--no-launch'],
                            stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                            env={**os.environ, 'WSL_UTF8': '1'})
    output = wsl_output(result.stdout)
    if output:
        print(output, file=sys.stderr)
    require_success(result)
    listed, diagnostic = list_ubuntu()
    if not listed and not ubuntu_app_installed():
        raise SystemExit('WSL returned success, but Ubuntu is neither listed nor installed as a Store app '
                         'for this user. If Windows requested a restart, restart before retrying.\n' + diagnostic)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('action', nargs='?', default='apply', choices=['apply'])
    parser.parse_args()
    if os.name != 'nt':
        parser.error('WSL activation requires Windows')
    try:
        apply()
    except (OSError, subprocess.CalledProcessError) as error:
        sys.exit(f'Could not enable WSL: {error}')
