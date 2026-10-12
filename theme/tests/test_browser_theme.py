"""Verify native theme notification ownership without touching a live session."""
import importlib.util
import os
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch

CORE = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location('browser_gtk_runtime', CORE / 'gtk_runtime.py')
runtime = importlib.util.module_from_spec(spec)
spec.loader.exec_module(runtime)


class BrowserThemeTest(unittest.TestCase):
    def test_aliases_reference_complete_base_and_remain_idempotent(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            base = root / 'base'
            (base / 'gtk-3.0').mkdir(parents=True)
            (base / 'gtk-3.0/gtk.css').write_text('/* complete base */')
            data = root / 'data'
            self.assertEqual(runtime.ensure_theme_aliases(base, data), [])
            stamps = [(data / 'themes' / name).lstat().st_mtime_ns for name in runtime.GTK_THEME_ALIASES]
            self.assertEqual(runtime.ensure_theme_aliases(base, data), [])
            for name, stamp in zip(runtime.GTK_THEME_ALIASES, stamps):
                alias = data / 'themes' / name
                self.assertEqual(alias.resolve(), base.resolve())
                self.assertEqual(alias.lstat().st_mtime_ns, stamp)
                self.assertFalse((alias / 'gtk-3.0/settings.ini').exists())

    def test_existing_unrelated_theme_is_preserved(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            base = root / 'base'
            (base / 'gtk-3.0').mkdir(parents=True)
            (base / 'gtk-3.0/gtk.css').write_text('/* base */')
            alias = root / 'data/themes/RoseMidnight-A'
            alias.mkdir(parents=True)
            (alias / 'personal.txt').write_text('preserved')
            self.assertTrue(runtime.ensure_theme_aliases(base, root / 'data'))
            self.assertEqual((alias / 'personal.txt').read_text(), 'preserved')
            self.assertFalse(alias.is_symlink())

    def test_runtime_selection_uses_actual_setting_after_manual_changes(self):
        with patch.object(runtime, 'ensure_theme_aliases', return_value=[]), \
             patch.object(runtime.shutil, 'which', return_value='/usr/bin/gsettings'), \
             patch.object(runtime.subprocess, 'run', return_value=subprocess.CompletedProcess([], 0, "'RoseMidnight-B'\n", '')) as run:
            # The saved alias says A, but the actual theme was manually set B.
            self.assertEqual(runtime.refresh_theme_name(Path('/fixture'), 'RoseMidnight-A'), ('RoseMidnight-A', []))
            self.assertEqual(run.call_args.args[0], ['gsettings', 'get', 'org.gnome.desktop.interface', 'gtk-theme'])

    def test_failed_registration_uses_existing_base_name(self):
        with patch.object(runtime, 'ensure_theme_aliases', return_value=['registration blocked']), \
             patch.object(runtime.subprocess, 'run') as run:
            self.assertEqual(runtime.refresh_theme_name(Path('/fixture')), ('RoseMidnight', ['registration blocked']))
            run.assert_not_called()

    def test_only_two_names_are_reused(self):
        names = []
        current = 'RoseMidnight'
        for _ in range(10):
            current = runtime.next_theme_name(current)
            names.append(current)
        self.assertEqual(set(names), set(runtime.GTK_THEME_ALIASES))
        self.assertTrue(all(first != second for first, second in zip(names, names[1:])))


if __name__ == '__main__':
    unittest.main()
