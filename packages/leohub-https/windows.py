"""Small adapters for Windows operations not exposed by pathlib or winreg."""

from contextlib import contextmanager
import errno
import os
from pathlib import Path
import subprocess
import time


def powershell(command, **values):
    # Pass paths and values as data rather than interpolating them into the script.
    subprocess.run(['powershell.exe', '-NoProfile', '-NonInteractive', '-Command',
                    "$ErrorActionPreference = 'Stop'; " + command],
                   env={**os.environ, **values}, check=True)


@contextmanager
def apply_lock():
    import msvcrt
    # Outside C:\SSL so a first-run reset cannot remove the lock. Windows releases
    # the byte-range lock when the handle closes, even if the process crashes.
    path = Path(os.environ['LOCALAPPDATA']) / 'LeoHub' / 'https.lock'
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open('a+b') as handle:
        handle.seek(0)
        deadline = time.monotonic() + 300
        while True:
            try:
                msvcrt.locking(handle.fileno(), msvcrt.LK_NBLCK, 1)
                break
            except OSError as error:
                if error.errno != errno.EACCES:
                    raise
                if time.monotonic() >= deadline:
                    raise TimeoutError('Timed out waiting for HTTPS setup') from error
                time.sleep(1)
        yield


def protect_directory(path):
    powershell('''
        $acl = Get-Acl -LiteralPath $env:LEOHUB_SSL_DIR
        $user = [Security.Principal.WindowsIdentity]::GetCurrent().User
        if ($acl.GetOwner([Security.Principal.SecurityIdentifier]) -ne $user) {
            throw "The enrolled user must own $env:LEOHUB_SSL_DIR"
        }
        # Protected, inheritable full control for the owner, SYSTEM and local admins only.
        $before = $acl.Sddl
        $acl.SetSecurityDescriptorSddlForm("D:P(A;OICI;FA;;;$user)(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)", 'Access')
        if ($acl.Sddl -ne $before) { Set-Acl -LiteralPath $env:LEOHUB_SSL_DIR -AclObject $acl }
    ''', LEOHUB_SSL_DIR=str(path))
