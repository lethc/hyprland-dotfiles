"""Root deployment uses owned copies, backups and fixed colours."""
import importlib.util
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
spec = importlib.util.spec_from_file_location('root_prompt_install', ROOT / 'theme/install-zsh-root.py')
installer = importlib.util.module_from_spec(spec)
spec.loader.exec_module(installer)


class RootPromptTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        base = Path(self.temp.name)
        self.home = base / 'root'
        self.home.mkdir()
        self.shared = base / 'share'
        self.source = ROOT / 'dots/zsh/kali-prompt.zsh'

    def install(self):
        return installer.install(self.home, self.shared, self.source, owner=os.getuid())

    def test_install_is_repeatable_and_preserves_existing_root_configuration(self):
        rc = self.home / '.zshrc'
        rc.write_text('export EDITOR=nvim\n')
        rc.chmod(0o600)
        self.install()
        first = rc.read_text()
        self.install()
        self.assertEqual(first, rc.read_text())
        self.assertEqual(first.count(installer.BEGIN), 1)
        self.assertIn('export EDITOR=nvim', first)
        self.assertEqual((self.home / '.zshrc.before-hypr-kali').read_text(), 'export EDITOR=nvim\n')
        theme = self.shared / 'kali-prompt.zsh'
        self.assertFalse(theme.is_symlink())
        self.assertEqual(theme.read_text(), self.source.read_text())
        self.assertEqual(theme.stat().st_mode & 0o777, 0o644)
        self.assertEqual(rc.stat().st_mode & 0o777, 0o600)

    def test_user_writable_symlink_is_preserved_but_not_sourced_as_root(self):
        user_rc = self.home.parent / 'user-rc'
        user_rc.write_text('print SHOULD_NOT_RUN\n')
        (self.home / '.zshrc').symlink_to(user_rc)
        self.install()
        self.assertFalse((self.home / '.zshrc').is_symlink())
        self.assertTrue((self.home / '.zshrc.before-hypr-kali').is_symlink())
        self.assertNotIn('SHOULD_NOT_RUN', (self.home / '.zshrc').read_text())
        self.assertEqual(user_rc.read_text(), 'print SHOULD_NOT_RUN\n')

    def test_refuses_symlinked_system_destination(self):
        real = self.home.parent / 'elsewhere'
        real.mkdir()
        self.shared.symlink_to(real)
        with self.assertRaises(ValueError):
            self.install()
        self.assertEqual(list(real.iterdir()), [])

    @unittest.skipUnless(shutil.which('zsh'), 'Zsh unavailable')
    def test_copied_theme_contains_fixed_root_palette(self):
        self.install()
        result = subprocess.run(['zsh', '-dfc', '''source "$1"
_hypr_kali_root_colours
print -r -- "$_hypr_kali_accent $_hypr_kali_error $_hypr_kali_frame $_hypr_kali_path_style"
''', 'test', str(self.shared / 'kali-prompt.zsh')], capture_output=True, text=True, check=True)
        self.assertEqual(result.stdout.strip(), '#d01020 #d01020 #3d68b2 %F{#ffffff}')
        subprocess.run(['zsh', '-n', str(self.home / '.zshrc')], check=True)


if __name__ == '__main__':
    unittest.main()
