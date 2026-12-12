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
                before, CompletedProcess([], 0), CompletedProcess([], 0), CompletedProcess([], 0, stdout=b'Ubuntu\r\n')
            ]) as run:
                wsl.apply()
                self.assertEqual([call.args[0] for call in run.call_args_list], [
                    ['wsl.exe', '--list', '--quiet'],
                    ['wsl.exe', '--version'],
                    ['wsl.exe', '--install', '--distribution', 'Ubuntu', '--no-launch'],
                    ['wsl.exe', '--list', '--quiet'],
                ])

    def test_missing_platform_is_installed_before_user_distro(self):
        with patch.object(wsl, 'ubuntu_registered', side_effect=[False, False, True]), \
                patch.object(wsl, 'platform_ready', side_effect=[False, True]), \
                patch.object(wsl.subprocess, 'run', return_value=CompletedProcess([], 0)) as run:
            wsl.apply()
            platform, distro = [call.args[0] for call in run.call_args_list]
            self.assertEqual(platform[0], 'powershell.exe')
            self.assertIn('-Verb RunAs -Wait -PassThru', platform[-1])
            self.assertIn("'--install','--no-distribution'", platform[-1])
            self.assertEqual(distro, ['wsl.exe', '--install', '--distribution', 'Ubuntu', '--no-launch'])

    def test_unavailable_platform_does_not_attempt_distro_install(self):
        for code in (0, 1, 3010):
            with self.subTest(code=code), patch.object(wsl, 'ubuntu_registered', return_value=False), \
                    patch.object(wsl, 'platform_ready', return_value=False), \
                    patch.object(wsl.subprocess, 'run', return_value=CompletedProcess([], code)) as run:
                with self.assertRaises(SystemExit):
                    wsl.apply()
                self.assertEqual(run.call_count, 1)

    def test_restart_and_failures_are_reported(self):
        with patch.object(wsl, 'ubuntu_registered', return_value=False), patch.object(wsl, 'platform_ready', return_value=True):
            for code, exception in [(3010, SystemExit), (5, CalledProcessError), (0, SystemExit)]:
                with self.subTest(code=code), patch.object(wsl.subprocess, 'run', return_value=CompletedProcess([], code)):
                    with self.assertRaises(exception):
                        wsl.apply()


if __name__ == '__main__':
    unittest.main()
