"""Enable the Windows Subsystem for Linux platform without managing distributions."""

import argparse
import os
import subprocess
import sys


def apply():
    # The platform installer checks its Windows feature prerequisites even when
    # the runtime is present. Never ask it to install the default distribution.
    command = ['wsl.exe', '--install', '--no-distribution']
    probe = subprocess.run(['wsl.exe', '--version'], stdin=subprocess.DEVNULL,
                           stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    if probe.returncode:
        elevate = ("$ErrorActionPreference = 'Stop'; "
                   "$p = Start-Process -FilePath wsl.exe -ArgumentList '--install','--no-distribution' "
                   "-Verb RunAs -Wait -PassThru; exit $p.ExitCode")
        command = ['powershell.exe', '-NoProfile', '-NonInteractive', '-Command', elevate]
    result = subprocess.run(command)
    if result.returncode == 3010:  # ERROR_SUCCESS_REBOOT_REQUIRED
        print('WSL activation succeeded. Restart Windows to finish enabling it.', file=sys.stderr)
    else:
        result.check_returncode()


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
