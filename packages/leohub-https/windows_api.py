"""Windows APIs needed to protect the development CA and notify desktop apps."""

from contextlib import contextmanager
import csv
import ctypes as C
from ctypes import wintypes as W
import subprocess


def api(library, name, result, *parameters):
    function = getattr(library, name)
    function.restype = result
    function.argtypes = parameters
    return function


kernel = C.WinDLL('kernel32', use_last_error=True)
security = C.WinDLL('advapi32', use_last_error=True)
free = api(kernel, 'LocalFree', W.HLOCAL, W.HLOCAL)


@contextmanager
def apply_lock():
    create = api(kernel, 'CreateMutexW', W.HANDLE, W.LPVOID, W.BOOL, W.LPCWSTR)
    wait = api(kernel, 'WaitForSingleObject', W.DWORD, W.HANDLE, W.DWORD)
    release = api(kernel, 'ReleaseMutex', W.BOOL, W.HANDLE)
    close = api(kernel, 'CloseHandle', W.BOOL, W.HANDLE)
    handle = create(None, False, r'Local\LeoHub.DevelopmentHttps')
    if not handle:
        raise C.WinError(C.get_last_error())
    try:
        status = wait(handle, 300_000)
        if status == 258:  # WAIT_TIMEOUT
            raise TimeoutError('Timed out waiting for HTTPS setup')
        if status not in (0, 0x80):  # WAIT_OBJECT_0 or WAIT_ABANDONED
            raise C.WinError(C.get_last_error())
        try:
            yield
        finally:
            release(handle)
    finally:
        close(handle)


def protect_directory(path):
    """Require the current owner, then replace inherited access with inheritable full-control ACEs."""
    ptr = W.LPVOID
    out = C.POINTER(ptr)
    get_info = api(security, 'GetNamedSecurityInfoW', W.DWORD, W.LPCWSTR, W.DWORD, W.DWORD,
                   out, out, out, out, out)
    sid_string = api(security, 'ConvertSidToStringSidW', W.BOOL, ptr, C.POINTER(W.LPWSTR))
    from_sddl = api(security, 'ConvertStringSecurityDescriptorToSecurityDescriptorW', W.BOOL,
                    W.LPCWSTR, W.DWORD, out, C.POINTER(W.DWORD))
    get_dacl = api(security, 'GetSecurityDescriptorDacl', W.BOOL, ptr, C.POINTER(W.BOOL), out, C.POINTER(W.BOOL))
    set_info = api(security, 'SetNamedSecurityInfoW', W.DWORD, W.LPCWSTR, W.DWORD, W.DWORD, ptr, ptr, ptr, ptr)
    row, = csv.reader(subprocess.check_output(['whoami.exe', '/user', '/fo', 'csv', '/nh']).decode('oem').splitlines())
    user_sid = row[1]
    owner, original = ptr(), ptr()
    error = get_info(str(path), 1, 1, C.byref(owner), None, None, None, C.byref(original))
    if error:
        raise C.WinError(error)
    owner_text = W.LPWSTR()
    try:
        if not sid_string(owner, C.byref(owner_text)):
            raise C.WinError(C.get_last_error())
        if owner_text.value != user_sid:
            raise PermissionError(f'The enrolled user must own {path} before it can hold a trusted CA private key')
    finally:
        free(owner_text)
        free(original)

    descriptor, acl = ptr(), ptr()
    sddl = f'D:P(A;OICI;FA;;;{user_sid})(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)'
    if not from_sddl(sddl, 1, C.byref(descriptor), None):
        raise C.WinError(C.get_last_error())
    try:
        present, defaulted = W.BOOL(), W.BOOL()
        if not get_dacl(descriptor, C.byref(present), C.byref(acl), C.byref(defaulted)):
            raise C.WinError(C.get_last_error())
        if not present or not acl:
            raise ValueError('Missing private directory ACL')
        # SE_FILE_OBJECT; PROTECTED_DACL_SECURITY_INFORMATION | DACL_SECURITY_INFORMATION
        error = set_info(str(path), 1, 0x80000004, None, None, acl, None)
        if error:
            raise C.WinError(error)
    finally:
        free(descriptor)


def notify_environment_change():
    user32 = C.WinDLL('user32', use_last_error=True)
    send = api(user32, 'SendMessageTimeoutW', C.c_ssize_t, W.HWND, W.UINT, W.WPARAM,
               W.LPCWSTR, W.UINT, W.UINT, C.POINTER(C.c_size_t))
    # HWND_BROADCAST, WM_SETTINGCHANGE, SMTO_ABORTIFHUNG. Existing shells keep their environment.
    send(0xffff, 0x001a, 0, 'Environment', 2, 1000, None)


def replace_file(original, replacement):
    # Replace atomically while retaining the original server.xml ACL.
    replace = api(kernel, 'ReplaceFileW', W.BOOL, W.LPCWSTR, W.LPCWSTR, W.LPCWSTR, W.DWORD, W.LPVOID, W.LPVOID)
    if not replace(str(original), str(replacement), None, 0, None, None):
        raise C.WinError(C.get_last_error())
