import argparse
import hashlib
import os
from pathlib import Path
import re
import shutil
import ssl
import stat
import subprocess

from tomcat import server_configs, update_connectors

APP = Path(__file__).resolve().parent
SSL_DIR = Path(r'C:\SSL')
TRUST_OPTIONS = (r'-Djavax.net.ssl.trustStore="C:\SSL\java-trust.jks" '
                 '-Djavax.net.ssl.trustStoreType=JKS -Djavax.net.ssl.trustStorePassword=changeit')


def merge_java_options(old):
    tokens = re.findall(r'''(?:[^\s"']+|"[^"]*"|'[^']*')+''', old)
    managed = re.compile(r'^-Djavax\.net\.ssl\.(trustStore|trustStoreType|trustStorePassword)=')
    return ' '.join([t for t in tokens if not managed.match(t.strip('"\''))] + [TRUST_OPTIONS])


def update_java_environment():
    import winreg
    from windows_api import notify_environment_change
    with winreg.CreateKeyEx(winreg.HKEY_CURRENT_USER, 'Environment', 0,
                            winreg.KEY_QUERY_VALUE | winreg.KEY_SET_VALUE) as key:
        try:
            old, kind = winreg.QueryValueEx(key, 'JAVA_TOOL_OPTIONS')
        except FileNotFoundError:
            old, kind = '', winreg.REG_SZ
        new = merge_java_options(old)
        if new == old:
            return
        winreg.SetValueEx(key, 'JAVA_TOOL_OPTIONS', 0, kind, new)
    notify_environment_change()


def trust_ca(path):
    der = ssl.PEM_cert_to_DER_cert(path.read_text(encoding='ascii'))
    thumbprint = hashlib.sha1(der, usedforsecurity=False).hexdigest()
    # certutil -user targets the current user's store, never the machine root store.
    if subprocess.run(['certutil.exe', '-user', '-store', 'Root', thumbprint],
                      stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL).returncode:
        subprocess.run(['certutil.exe', '-user', '-addstore', 'Root', str(path)], check=True)


def require_plain(path):
    if path.lstat().st_file_attributes & stat.FILE_ATTRIBUTE_REPARSE_POINT:
        raise ValueError(f'Refusing to write through a reparse point: {path}')


def check_contents(directory):
    for child in directory.iterdir():
        require_plain(child)
        if child.is_dir():
            check_contents(child)


def remove_readonly(function, path, error):
    if not isinstance(error, PermissionError):
        raise error
    os.chmod(path, stat.S_IWRITE)
    function(path)


def apply():
    from windows_api import apply_lock, protect_directory
    with apply_lock():
        SSL_DIR.mkdir(exist_ok=True)
        require_plain(SSL_DIR)
        protect_directory(SSL_DIR)
        check_contents(SSL_DIR)
        marker = SSL_DIR / '.generated'
        if not marker.is_file():
            for child in SSL_DIR.iterdir():
                if child.is_dir():
                    shutil.rmtree(child, onexc=remove_readonly)
                else:
                    child.chmod(stat.S_IWRITE)
                    child.unlink()
        subprocess.run(['java', str(APP / 'HttpsMaterials.java'), str(SSL_DIR)], check=True)
        if not marker.exists():
            marker.touch(exist_ok=False)
        trust_ca(SSL_DIR / 'rootCA.pem')
        update_java_environment()
        for path in server_configs():
            update_connectors(path)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description='Apply Windows development HTTPS settings')
    parser.add_argument('action', nargs='?', default='apply', choices=['apply'])
    parser.parse_args()
    if os.name != 'nt':
        parser.error('This package requires Windows')
    apply()
