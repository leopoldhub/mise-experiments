"""Ensure modern WSL and its WSL 2 prerequisites are installed; never remove them."""

import argparse
import os
import subprocess
import sys


def apply():
    # WSL's installer checks which optional components are missing. A successful
    # `wsl --status` alone does not mean Virtual Machine Platform is enabled.
    result = subprocess.run(['wsl.exe', '--install', '--no-distribution'])
    if result.returncode == 3010:  # ERROR_SUCCESS_REBOOT_REQUIRED
        raise SystemExit('WSL activation requires a Windows restart. Restart, then rerun bootstrap.')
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
