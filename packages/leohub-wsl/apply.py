"""Ensure WSL and the Ubuntu distribution are installed; never remove them."""

import argparse
import os
import subprocess
import sys


def ubuntu_registered():
    result = subprocess.run(['wsl.exe', '--list', '--quiet'], stdin=subprocess.DEVNULL,
                            stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
                            env={**os.environ, 'WSL_UTF8': '1'})
    if result.returncode:
        return False  # A fresh Windows install may not be able to list distributions yet.
    output = result.stdout
    # Older wsl.exe versions ignore WSL_UTF8 and emit UTF-16LE when redirected.
    encoding = 'utf-16-le' if b'\x00' in output else 'utf-8-sig'
    names = output.decode(encoding).lstrip('\ufeff').splitlines()
    return any(name.strip().casefold() == 'ubuntu' for name in names)


def platform_ready():
    return subprocess.run(['wsl.exe', '--version'], stdin=subprocess.DEVNULL,
                          stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL).returncode == 0


def require_success(result):
    if result.returncode == 3010:  # ERROR_SUCCESS_REBOOT_REQUIRED
        raise SystemExit('WSL activation requires a Windows restart. Restart, then retry installation.')
    result.check_returncode()


def apply():
    if ubuntu_registered():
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
        if ubuntu_registered():
            return
    result = subprocess.run(['wsl.exe', '--install', '--distribution', 'Ubuntu', '--no-launch'])
    require_success(result)
    if not ubuntu_registered():
        raise SystemExit('Ubuntu is not registered yet. If Windows requested a restart, restart and retry installation.')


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
