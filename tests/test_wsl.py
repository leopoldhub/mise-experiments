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
    def test_only_requests_activation_without_a_distribution(self):
        with patch.object(wsl.subprocess, 'run', return_value=CompletedProcess([], 0)) as run:
            wsl.apply()
            run.assert_called_once_with(['wsl.exe', '--install', '--no-distribution'])

    def test_restart_and_failures_are_reported(self):
        with patch.object(wsl.subprocess, 'run', return_value=CompletedProcess([], 3010)):
            with self.assertRaisesRegex(SystemExit, 'restart'):
                wsl.apply()
        with patch.object(wsl.subprocess, 'run', return_value=CompletedProcess([], 5)):
            with self.assertRaises(CalledProcessError):
                wsl.apply()


if __name__ == '__main__':
    unittest.main()
