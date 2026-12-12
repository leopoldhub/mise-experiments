import importlib.util
from pathlib import Path
from subprocess import CalledProcessError, CompletedProcess
import unittest
from unittest.mock import patch

source = Path(__file__).resolve().parents[1] / 'packages/leohub-wsl/apply.py'
spec = importlib.util.spec_from_file_location('wsl_apply', source)
wsl = importlib.util.module_from_spec(spec)
spec.loader.exec_module(wsl)


class WslTests(unittest.TestCase):
    def test_existing_ubuntu_is_left_alone(self):
        for encoding in ['utf-8-sig', 'utf-16-le']:
            listed = CompletedProcess([], 0, stdout='Debian\r\nUbuntu\r\n'.encode(encoding))
            with self.subTest(encoding=encoding), patch.object(wsl.subprocess, 'run', return_value=listed) as run:
                wsl.apply()
                self.assertEqual([call.args[0] for call in run.call_args_list], [['wsl.exe', '--list', '--quiet']])

    def test_installs_exact_distribution_without_launching(self):
        for before in [CompletedProcess([], 1), CompletedProcess([], 0, stdout=b'Ubuntu-24.04\r\nDebian\r\n')]:
            with self.subTest(before=before), patch.object(wsl.subprocess, 'run', side_effect=[
                before, CompletedProcess([], 0), CompletedProcess([], 0, stdout=b'Ubuntu\r\n')
            ]) as run:
                wsl.apply()
                self.assertEqual([call.args[0] for call in run.call_args_list], [
                    ['wsl.exe', '--list', '--quiet'],
                    ['wsl.exe', '--install', '--distribution', 'Ubuntu', '--no-launch'],
                    ['wsl.exe', '--list', '--quiet'],
                ])

    def test_restart_and_failures_are_reported(self):
        with patch.object(wsl, 'ubuntu_registered', return_value=False):
            for code, exception in [(3010, SystemExit), (5, CalledProcessError), (0, SystemExit)]:
                with self.subTest(code=code), patch.object(wsl.subprocess, 'run', return_value=CompletedProcess([], code)):
                    with self.assertRaises(exception):
                        wsl.apply()


if __name__ == '__main__':
    unittest.main()
