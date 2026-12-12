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
    def test_platform_only_activation(self):
        for probe in (0, 1):
            for outcome in (0, 3010, 5):
                with self.subTest(probe=probe, outcome=outcome), patch.object(wsl.subprocess, 'run', side_effect=[
                    CompletedProcess([], probe), CompletedProcess([], outcome),
                ]) as run:
                    if outcome == 5:
                        with self.assertRaises(CalledProcessError):
                            wsl.apply()
                    else:
                        wsl.apply()
                    check, activate = [call.args[0] for call in run.call_args_list]
                    self.assertEqual(check, ['wsl.exe', '--version'])
                    if probe == 0:
                        self.assertEqual(activate, ['wsl.exe', '--install', '--no-distribution'])
                    else:
                        self.assertEqual(activate[0], 'powershell.exe')
                        self.assertIn("-ArgumentList '--install','--no-distribution'", activate[-1])
                        self.assertIn('-Verb RunAs -Wait -PassThru', activate[-1])


if __name__ == '__main__':
    unittest.main()
