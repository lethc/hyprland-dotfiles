"""GTK title-bar buttons follow the same hover choice as Hyprbar."""
import importlib.util
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest
from unittest.mock import patch

THEME_DIR = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location('gtk_window_buttons', THEME_DIR / 'gtk_window_buttons.py')
buttons = importlib.util.module_from_spec(spec)
spec.loader.exec_module(buttons)


class StylesheetTests(unittest.TestCase):
    def test_group_hover_needs_no_override(self):
        for version in (3, 4):
            self.assertEqual(buttons.stylesheet(version, False), buttons.HEADER)

    def test_individual_hover_hides_the_buttons_not_pointed_at(self):
        for version, group in ((3, '.window-buttons-hover > '), (4, 'windowcontrols:hover > ')):
            css = buttons.stylesheet(version, True)
            self.assertEqual(css.count(group), 3)
            self.assertEqual(css.count(':not(:hover)'), 3)
            self.assertIn('color: transparent', css)

    def test_the_theme_shows_the_group_and_loads_the_override_last(self):
        for version, group in ((3, '.window-buttons-hover > button.close'), (4, 'windowcontrols:hover > button.close')):
            folder = buttons.THEME / f'gtk-{version}.0'
            self.assertIn(group, (folder / 'widgets.css').read_text())
            imports = [line for line in (folder / 'gtk.css').read_text().splitlines() if line.startswith('@import')]
            self.assertEqual(imports[-1], '@import url("window-buttons.css");')


class ApplyTests(unittest.TestCase):
    def test_writes_both_versions_and_builds_the_module(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            for version in (3, 4):
                (root / f'gtk-{version}.0').mkdir()
            with patch.dict(os.environ, {'XDG_DATA_HOME': str(root / 'data')}), patch.object(buttons, 'build_module') as build:
                buttons.apply(True, root)
                self.assertIn('transparent', (root / 'gtk-4.0/window-buttons.css').read_text())
                buttons.apply(False, root)
                self.assertEqual((root / 'gtk-3.0/window-buttons.css').read_text(), buttons.HEADER)
            build.assert_called_with(root / 'data/hypr-theme' / buttons.MODULE)

    def test_the_module_compiles_once(self):
        if not shutil.which('gcc') or subprocess.run(['pkg-config', '--exists', 'gtk+-3.0']).returncode:
            self.skipTest('GTK 3 build tools unavailable')
        with tempfile.TemporaryDirectory() as temporary:
            target = Path(temporary) / buttons.MODULE
            buttons.build_module(target)
            built = target.stat().st_mtime_ns
            buttons.build_module(target)
            self.assertEqual(target.stat().st_mtime_ns, built)


if __name__ == '__main__':
    unittest.main()
