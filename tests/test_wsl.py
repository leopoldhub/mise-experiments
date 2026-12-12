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
    def test_existing_or_installing_ubuntu_is_left_alone(self):
        for encoding in ['utf-8-sig', 'utf-16-le']:
            listed = CompletedProcess([], 0, stdout='Debian\r\nUbuntu\r\n'.encode(encoding))
            with self.subTest(encoding=encoding), patch.object(wsl.subprocess, 'run', return_value=listed) as run:
                wsl.apply()
                self.assertEqual([call.args[0] for call in run.call_args_list], [['wsl.exe', '--list', '--all', '--quiet']])

    def test_store_detection_matches_only_unversioned_ubuntu(self):
        for package, expected in [(b'CanonicalGroupLimited.Ubuntu_79rhkp1fndgsc\r\n', True),
                                  (b'CanonicalGroupLimited.Ubuntu24.04LTS_79rhkp1fndgsc\r\n', False), (b'', False)]:
            with self.subTest(package=package), patch.object(wsl.subprocess, 'run', return_value=CompletedProcess([], 0, stdout=package)):
                self.assertEqual(wsl.ubuntu_app_installed(), expected)

    def test_store_install_waiting_for_first_launch_is_not_reinstalled(self):
        with patch.object(wsl, 'list_ubuntu', return_value=(False, 'empty')), patch.object(wsl, 'platform_ready', return_value=True), \
                patch.object(wsl, 'ubuntu_app_installed', side_effect=[False, True, True]), \
                patch.object(wsl.subprocess, 'run', return_value=CompletedProcess([], 0, stdout=b'')) as run:
            wsl.apply()
            wsl.apply()
            self.assertEqual([call.args[0] for call in run.call_args_list], [['wsl.exe', '--install', '--distribution', 'Ubuntu', '--no-launch']])

    def test_missing_platform_is_installed_before_user_distro(self):
        with patch.object(wsl, 'list_ubuntu', side_effect=[(False, ''), (False, ''), (True, 'Ubuntu')]), \
                patch.object(wsl, 'platform_ready', side_effect=[False, True]), patch.object(wsl, 'ubuntu_app_installed', return_value=False), \
                patch.object(wsl.subprocess, 'run', return_value=CompletedProcess([], 0, stdout=b'')) as run:
            wsl.apply()
            platform, distro = [call.args[0] for call in run.call_args_list]
            self.assertEqual(platform[0], 'powershell.exe')
            self.assertIn('-Verb RunAs -Wait -PassThru', platform[-1])
            self.assertIn("'--install','--no-distribution'", platform[-1])
            self.assertEqual(distro, ['wsl.exe', '--install', '--distribution', 'Ubuntu', '--no-launch'])

    def test_unavailable_platform_does_not_attempt_distro_install(self):
        for code in (0, 1, 3010):
            with self.subTest(code=code), patch.object(wsl, 'list_ubuntu', return_value=(False, 'empty')), \
                    patch.object(wsl, 'platform_ready', return_value=False), \
                    patch.object(wsl.subprocess, 'run', return_value=CompletedProcess([], code)) as run:
                with self.assertRaises(SystemExit):
                    wsl.apply()
                self.assertEqual(run.call_count, 1)

    def test_restart_and_failures_are_reported(self):
        with patch.object(wsl, 'list_ubuntu', return_value=(False, 'empty')), patch.object(wsl, 'platform_ready', return_value=True), \
                patch.object(wsl, 'ubuntu_app_installed', return_value=False):
            for code, exception in [(3010, SystemExit), (5, CalledProcessError), (0, SystemExit)]:
                with self.subTest(code=code), patch.object(wsl.subprocess, 'run', return_value=CompletedProcess([], code, stdout=b'')):
                    with self.assertRaises(exception):
                        wsl.apply()


if __name__ == '__main__':
    unittest.main()
