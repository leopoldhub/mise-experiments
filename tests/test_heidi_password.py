import contextlib
import importlib.util
import io
from pathlib import Path
import sys
import unittest
from unittest.mock import patch
from uuid import uuid4

source = Path(__file__).resolve().parents[1] / 'packages/leohub-replace-password-heidi/replace_password_heidi.py'
spec = importlib.util.spec_from_file_location('heidi_password', source)
cli = importlib.util.module_from_spec(spec)
spec.loader.exec_module(cli)


class HeidiPasswords(unittest.TestCase):
    def test_heidisql_formats(self):
        self.assertEqual(cli.encode_password('P@ss!', 7), '57477A7A287')
        self.assertEqual(cli.encode_password('\tþ', 3), '0C023')
        self.assertEqual(cli.encode_password('ÿ', 1), '010010')
        self.assertEqual(cli.encode_password('雪😀', 1), '96EBD83EDE0110')

    def test_legacy_and_long_options(self):
        args = cli.parser().parse_args(['-user', 'alice', '--dry-run', '-shift', '9', '-non-interactive'])
        self.assertTrue(args.dry_run and args.non_interactive)
        self.assertEqual((args.user, args.shift), ('alice', 9))

    @unittest.skipUnless(sys.platform == 'win32', 'requires Windows registry')
    def test_nested_sessions_and_confirmation(self):
        import winreg as reg
        root = 'Software\\LeoHub-test-' + uuid4().hex
        keys = [root, root + r'\group', root + r'\group\db', root + r'\other']
        try:
            for path, username in zip(keys, ('Alice', None, ' ALICE ', 'bob')):
                with reg.CreateKey(reg.HKEY_CURRENT_USER, path) as key:
                    if username:
                        reg.SetValueEx(key, 'User', 0, reg.REG_SZ, username)
            with reg.OpenKey(reg.HKEY_CURRENT_USER, keys[2], 0, reg.KEY_SET_VALUE) as key:
                reg.SetValueEx(key, 'Password', 0, reg.REG_SZ, 'old')
            args = ['-target', 'HKCU:\\' + root, '-user', 'alice', '-password', 'example', '-shift', '3']
            with contextlib.redirect_stdout(io.StringIO()) as out:
                self.assertEqual(cli.run(reg, args + ['-dry-run']), 0)
                self.assertIn('would change: 2', out.getvalue())
                with patch.object(sys.stdin, 'isatty', return_value=True), patch('builtins.input', side_effect=['', 'n', 'n']), patch.object(cli.getpass, 'getpass', return_value=''):
                    self.assertEqual(cli.run(reg, args + ['-interactive']), 1)
                with reg.OpenKey(reg.HKEY_CURRENT_USER, root) as key:
                    with self.assertRaises(FileNotFoundError):
                        reg.QueryValueEx(key, 'Password')
                with reg.OpenKey(reg.HKEY_CURRENT_USER, keys[2]) as key:
                    self.assertEqual(reg.QueryValueEx(key, 'Password')[0], 'old')
                self.assertEqual(cli.run(reg, args + ['-non-interactive']), 0)
                self.assertEqual(cli.run(reg, args), 0)
                self.assertIn('Sessions updated: 0', out.getvalue())
                self.assertNotIn('example', out.getvalue())
            for path in (root, keys[2]):
                with reg.OpenKey(reg.HKEY_CURRENT_USER, path) as key:
                    self.assertEqual(reg.QueryValueEx(key, 'Password'), (cli.encode_password('example', 3), reg.REG_SZ))
            with reg.OpenKey(reg.HKEY_CURRENT_USER, keys[3]) as key:
                with self.assertRaises(FileNotFoundError):
                    reg.QueryValueEx(key, 'Password')
        finally:
            for path in reversed(keys):
                with contextlib.suppress(FileNotFoundError):
                    reg.DeleteKey(reg.HKEY_CURRENT_USER, path)
