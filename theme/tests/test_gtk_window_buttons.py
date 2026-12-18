"""GTK title-bar buttons follow the same size, hover and glossy choices as Hyprbar."""
import importlib.util
import os
from pathlib import Path
import re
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

    def test_glossy_buttons_get_hyprbars_face_in_every_state(self):
        for version in (3, 4):
            css = buttons.stylesheet(version, False, True)
            self.assertTrue(css.startswith(buttons.HEADER))
            # three buttons x normal/hover/pressed, each a lit gradient plus a thin ring
            self.assertEqual(css.count('radial-gradient'), 9)
            self.assertEqual(css.count(f'inset 0 0 0 {buttons.RING}'), 9)
            # Half a pixel: a full-pixel ring makes a 14 px circle look jagged on a low-resolution screen.
            self.assertEqual(buttons.RING, '0.5px')
            self.assertEqual(css.count(':hover'), 3)
            self.assertEqual(css.count(':active'), 3)
            self.assertNotIn('transparent', css)
            self.assertEqual(buttons.stylesheet(version, False, False), buttons.HEADER)

    def test_glossy_and_individual_hover_combine(self):
        css = buttons.stylesheet(4, True, True)
        self.assertEqual(css.count('radial-gradient'), 9)
        self.assertIn('color: transparent', css)

    def test_the_theme_sizes_the_buttons_like_hyprbar(self):
        lua = (THEME_DIR.parent / 'config/plugin/bar.lua').read_text()
        sizes = set(re.findall(r'^\s+size = (\d+),', lua, re.M))
        self.assertEqual(len(sizes), 1)  # all three buttons share one size
        size = sizes.pop()
        padding = re.search(r'^\s+bar_button_padding = (\d+)', lua, re.M)[1]
        for version in (3, 4):
            css = (buttons.THEME / f'gtk-{version}.0/widgets.css').read_text()
            block = css[css.index("Match Hyprbar's buttons"):][:600]
            self.assertIn(f'min-width: {size}px;', block)
            self.assertIn(f'{size}px circles, {padding}px apart', block)
        gtk4 = (buttons.THEME / 'gtk-4.0/widgets.css').read_text()
        self.assertIn(f'border-spacing: {padding}px;', gtk4)
        self.assertIn(f'-gtk-icon-size: {int(size) - 2}px;', gtk4)  # plus 1px of padding on each side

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
                buttons.apply(False, root, glossy=True)
                self.assertIn('radial-gradient', (root / 'gtk-3.0/window-buttons.css').read_text())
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
