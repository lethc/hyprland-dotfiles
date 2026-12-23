"""Folders follow the accent through a generated theme that inherits from the selected one."""
import colorsys
import importlib.util
import json
import os
from pathlib import Path
import re
import shutil
import sys
import tempfile
import unittest
from unittest.mock import patch

CORE = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(CORE))
# Import the source renderer first so its templates are found after a test's copy is gone.
import adapters
import folder_tint
from icon_runtime import icon_map

spec = importlib.util.spec_from_file_location('theme_manager_tint', CORE / 'theme-manager.py')
manager_module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(manager_module)

BLUE = '#3e75e0'
SKY = '#a6d3ff'


def svg(*colours):
    return '<svg xmlns="http://www.w3.org/2000/svg">' + ''.join(
        f'<stop stop-color="{colour}"/>' for colour in colours) + '</svg>'


def colours(text):
    return re.findall(r'#[0-9a-f]{6}', text)


def hls(colour):
    red, green, blue = (int(colour[i:i + 2], 16) / 255 for i in (1, 3, 5))
    hue, lightness, saturation = colorsys.rgb_to_hls(red, green, blue)
    return hue * 360, lightness, saturation


class TintTests(unittest.TestCase):
    def test_blues_follow_the_accent_and_other_colours_stay(self):
        rotation, factor = folder_tint.accent_shift('#ff3b2f')
        out = colours(folder_tint.tint_svg(svg(BLUE, SKY, '#ffffff', '#808080', '#e8a317'), rotation, factor))
        for tinted in out[:2]:
            hue = hls(tinted)[0]
            self.assertTrue(hue < 12 or hue > 350, tinted)
        self.assertEqual(out[2:], ['#ffffff', '#808080', '#e8a317'])
        # The perceived lightness is kept: the folder is no brighter than the blue it replaces.
        self.assertAlmostEqual(folder_tint.oklch(*(int(out[0][i:i + 2], 16) / 255 for i in (1, 3, 5)))[0],
                               folder_tint.oklch(*(int(BLUE[i:i + 2], 16) / 255 for i in (1, 3, 5)))[0], delta=0.02)

    def test_bright_hues_are_not_brighter_than_the_original_blue(self):
        reference = folder_tint.oklch(*(int(BLUE[i:i + 2], 16) / 255 for i in (1, 3, 5)))[0]
        for accent in ('#7ddc3f', '#e7d24a', '#3fd0b4', '#f08a3c', '#b45be8', '#e76a85'):
            rotation, factor = folder_tint.accent_shift(accent)
            tinted = colours(folder_tint.tint_svg(svg(BLUE), rotation, factor))[0]
            lightness = folder_tint.oklch(*(int(tinted[i:i + 2], 16) / 255 for i in (1, 3, 5)))[0]
            self.assertAlmostEqual(lightness, reference, delta=0.03, msg=accent)

    def test_an_accent_close_to_the_original_blue_leaves_the_svg_untouched(self):
        rotation, factor = folder_tint.accent_shift('#1f6ee7')
        text = svg(BLUE, SKY.upper())
        self.assertEqual(folder_tint.tint_svg(text, rotation, factor), text)

    def test_a_muted_accent_mutes_the_folder(self):
        rotation, factor = folder_tint.accent_shift('#6fc7c3')
        self.assertLess(factor, 0.7)
        out = colours(folder_tint.tint_svg(svg(BLUE), rotation, factor))
        self.assertLess(hls(out[0])[2], hls(BLUE)[2])
        self.assertGreater(hls(out[0])[2], 0.2)


SYMBOL = ('<svg xmlns="http://www.w3.org/2000/svg" width="16" height="16" color="#e8edf5"><defs>\n'
          '<style id="current-color-scheme" type="text/css">.ColorScheme-Text { color:#e8edf5; } '
          '.ColorScheme-Highlight { color:#ffffff; }</style></defs>\n'
          '<path style="fill:currentColor" class="ColorScheme-Text" d="M0 0h4v4z" fill="#e8edf5"/></svg>')


class ThemeFixture:
    def make_theme(self, root, name='Base'):
        theme = root / 'icons' / name
        scalable = theme / 'places/scalable'
        scalable.mkdir(parents=True)
        (theme / 'index.theme').write_text(
            '[Icon Theme]\nName=' + name + '\nDirectories=places/scalable,apps/scalable\n\n'
            '[places/scalable]\nSize=48\nContext=Places\nType=Scalable\nMinSize=12\nMaxSize=512\n\n'
            '[apps/scalable]\nSize=48\nContext=Applications\nType=Scalable\nMinSize=12\nMaxSize=512\n')
        apps = theme / 'apps/scalable'
        apps.mkdir(parents=True)
        (apps / 'dde-file-manager.svg').write_text(svg(BLUE, SKY))
        (apps / 'org.kde.dolphin.svg').symlink_to('dde-file-manager.svg')
        (apps / 'firefox.svg').write_text(svg(BLUE, '#ff7700'))
        (scalable / 'folder.svg').write_text(svg(BLUE, SKY))
        (scalable / 'inode-directory.svg').symlink_to('folder.svg')
        (scalable / 'folder-documents.svg').write_text(svg(BLUE, '#ffffff'))
        (scalable / 'folder-red.svg').write_text(svg('#d62d2d'))
        (scalable / 'folder-blue.svg').symlink_to('folder.svg')
        (scalable / 'folder-symbolic.svg').write_text(svg(BLUE))
        (scalable / 'user-trash.svg').write_text(svg(BLUE))
        for symbol in ('user-home-symbolic', 'folder-downloads-symbolic', 'user-trash-symbolic'):
            (scalable / (symbol + '.svg')).write_text(SYMBOL)
        return theme

    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.icons = self.root / 'icons'
        self.make_theme(self.root)
        patcher = patch.dict(os.environ, {'XDG_DATA_HOME': str(self.root)})
        patcher.start()
        self.addCleanup(patcher.stop)


class GeneratedThemeTests(ThemeFixture, unittest.TestCase):
    def test_folders_are_copied_recoloured_and_aliases_stay_links(self):
        name = folder_tint.ensure('Base', '#ff3b2f')
        self.assertEqual(name, 'Nirvana-Accent-A')
        theme = self.icons / name
        files = sorted(path.name for path in (theme / 'places/scalable').iterdir())
        self.assertEqual(files, ['folder-blue.svg', 'folder-documents.svg', 'folder-downloads-symbolic.svg', 'folder-red.svg', 'folder.svg', 'inode-directory.svg', 'user-home-symbolic.svg', 'user-trash-classic.svg', 'user-trash-symbolic.svg', 'user-trash.svg'])
        self.assertTrue((theme / 'places/scalable/inode-directory.svg').is_symlink())
        self.assertNotEqual((theme / 'places/scalable/folder.svg').read_text(), svg(BLUE, SKY))
        index = (theme / 'index.theme').read_text()
        self.assertIn('Inherits=Base', index)
        self.assertIn('Hidden=true', index)
        self.assertTrue((theme / folder_tint.MARKER).is_file())
        # The original theme is never edited.
        self.assertEqual((self.icons / 'Base/places/scalable/folder.svg').read_text(), svg(BLUE, SKY))

    def test_a_folder_with_its_own_colour_keeps_it(self):
        base = self.icons / 'Base/places'
        (base / 'scalable/folder-cyan.svg').write_text(svg('#22b8cf'))
        (base / '16').mkdir()
        (base / '16/folder-green.svg').write_text(SYMBOL)
        index = self.icons / 'Base/index.theme'
        index.write_text(index.read_text().replace('apps/scalable\n\n', 'apps/scalable,places/16\n\n', 1) + '[places/16]\nSize=16\nContext=Places\n')
        name = folder_tint.ensure('Base', '#ff3b2f')
        places = self.icons / name / 'places/scalable'
        self.assertEqual((places / 'folder-cyan.svg').read_text(), svg('#22b8cf'))
        self.assertEqual((places / 'folder-red.svg').read_text(), svg('#d62d2d'))
        # The blue one is a link to the plain folder there, but not to the tinted one here.
        self.assertFalse((places / 'folder-blue.svg').is_symlink())
        self.assertEqual((places / 'folder-blue.svg').read_text(), svg(BLUE, SKY))
        self.assertNotEqual((places / 'folder.svg').read_text(), svg(BLUE, SKY))
        # A small outline is not a coloured folder.
        self.assertFalse((places / 'folder-green.svg').exists())

    def test_sidebar_symbols_stay_monochrome_and_take_the_accent(self):
        name = folder_tint.ensure('Base', '#ff3b2f')
        places = self.icons / name / 'places/scalable'
        for symbol in ('user-home-symbolic', 'folder-downloads-symbolic'):
            text = (places / (symbol + '.svg')).read_text()
            self.assertIn('#ff3b2f', text)
            for leftover in ('#e8edf5', 'currentColor', 'current-color-scheme', 'ColorScheme'):
                self.assertNotIn(leftover, text)
        # The plain trash name (Dolphin's) matches the other symbols; the base theme keeps its own.
        self.assertEqual((places / 'user-trash.svg').read_text(), (places / 'user-trash-symbolic.svg').read_text())
        self.assertEqual((self.icons / 'Base/places/scalable/user-trash.svg').read_text(), svg(BLUE))
        # Not offered by the base theme, so not invented.
        self.assertFalse((places / 'user-trash-full.svg').exists())
        self.assertEqual((self.icons / 'Base/places/scalable/user-home-symbolic.svg').read_text(), SYMBOL)
        self.assertIn(name + '/places/scalable/user-home-symbolic.svg', icon_map(name)['user-home-symbolic'])

    def test_the_calendar_and_device_symbols_of_the_sidebar_take_the_accent_too(self):
        scalable = self.icons / 'Base/places/scalable'
        names = ('go-jump-today', 'view-calendar-day', 'drive-harddisk-symbolic')
        for symbol in names:
            (scalable / (symbol + '.svg')).write_text(SYMBOL)
        (scalable / 'drive-harddisk.svg').write_text(svg('#d62d2d'))
        name = folder_tint.ensure('Base', '#ff3b2f')
        places = self.icons / name / 'places/scalable'
        for symbol in names:
            self.assertIn('#ff3b2f', (places / (symbol + '.svg')).read_text(), symbol)
        # The full-colour drive artwork is not replaced.
        self.assertFalse((places / 'drive-harddisk.svg').exists())

    def test_small_drive_symbols_take_the_accent_and_large_artwork_stays(self):
        base = self.icons / 'Base'
        (base / 'devices/22').mkdir(parents=True)
        (base / 'devices/scalable').mkdir(parents=True)
        (base / 'devices/22/drive-harddisk-root.svg').write_text(SYMBOL)
        (base / 'devices/22/drive-harddisk.svg').write_text(svg('#d62d2d'))  # not a symbol
        (base / 'devices/scalable/drive-harddisk-root.svg').write_text(svg('#d62d2d'))
        index = (base / 'index.theme').read_text().replace(
            'apps/scalable\n\n', 'apps/scalable,devices/22,devices/scalable\n\n', 1)
        (base / 'index.theme').write_text(
            index + '[devices/22]\nSize=22\nContext=Devices\n[devices/scalable]\nSize=48\nContext=Devices\nType=Scalable\n')
        name = folder_tint.ensure('Base', '#ff3b2f')
        devices = self.icons / name / 'devices'
        self.assertIn('#ff3b2f', (devices / '22/drive-harddisk-root.svg').read_text())
        self.assertFalse((devices / '22/drive-harddisk.svg').exists())
        self.assertEqual((devices / 'scalable/drive-harddisk-root.svg').resolve(),
                         base / 'devices/scalable/drive-harddisk-root.svg')
        generated = (self.icons / name / 'index.theme').read_text()
        self.assertIn('devices/22,devices/scalable', generated)
        self.assertIn('[devices/22]\nSize=22', generated)
        # Large requests (this lookup prefers scalable) still get the original drawing.
        self.assertIn('Base/devices/scalable/drive-harddisk-root.svg', icon_map(name)['drive-harddisk-root'])

    def test_the_themes_own_bin_stays_available_as_classic(self):
        scalable = self.icons / 'Base/places/scalable'
        (scalable / 'user-trash-symbolic.svg').write_text(SYMBOL)
        name = folder_tint.ensure('Base', '#ff3b2f')
        places = self.icons / name / 'places/scalable'
        self.assertIn('#ff3b2f', (places / 'user-trash.svg').read_text())
        classic = places / 'user-trash-classic.svg'
        self.assertEqual(classic.read_text(), svg(BLUE))
        # The shell looks icons up again by file name, so it must not resolve to `user-trash.svg`.
        self.assertTrue(icon_map(name)['user-trash-classic'].endswith('/user-trash-classic.svg'))
        # Only the names that were taken over get a classic twin.
        self.assertFalse((places / 'user-trash-full-classic.svg').exists())

    def test_the_file_managers_follow_the_accent_but_other_apps_do_not(self):
        name = folder_tint.ensure('Base', '#ff3b2f')
        apps = self.icons / name / 'apps/scalable'
        self.assertEqual(sorted(path.name for path in apps.iterdir()), ['dde-file-manager.svg', 'org.kde.dolphin.svg'])
        self.assertTrue((apps / 'org.kde.dolphin.svg').is_symlink())
        self.assertEqual((apps / 'org.kde.dolphin.svg').resolve(), (apps / 'dde-file-manager.svg').resolve())
        self.assertNotEqual((apps / 'dde-file-manager.svg').read_text(), svg(BLUE, SKY))
        self.assertIn('[apps/scalable]', (self.icons / name / 'index.theme').read_text())
        self.assertEqual((self.icons / 'Base/apps/scalable/dde-file-manager.svg').read_text(), svg(BLUE, SKY))
        found = icon_map(name)
        self.assertIn(name + '/apps/scalable/dde-file-manager.svg', found['dde-file-manager'])
        self.assertIn(name + '/apps/scalable/dde-file-manager.svg', found['org.kde.dolphin'])
        self.assertIn('Base/apps/scalable/firefox.svg', found['firefox'])

    def test_icon_lookup_finds_the_new_folders_and_inherits_the_rest(self):
        name = folder_tint.ensure('Base', '#ff3b2f')
        found = icon_map(name)
        self.assertIn(name + '/places/scalable/folder.svg', found['folder'])
        self.assertIn(name + '/places/scalable/folder-red.svg', found['folder-red'])
        self.assertIn('Base/apps/scalable/firefox.svg', found['firefox'])
        self.assertIn(name + '/places/scalable/user-trash.svg', found['user-trash'])

    def test_installing_the_icons_again_brings_their_new_drawings(self):
        base = self.icons / 'Base'
        first = folder_tint.ensure('Base', '#ff3b2f')
        away = self.icons / 'being-replaced'
        base.rename(away)
        self.assertEqual(folder_tint.ensure('Base', '#ff3b2f', current=first), first)
        shutil.copytree(away, base, symlinks=True)
        (base / 'places/scalable/folder-cyan.svg').write_text(svg('#22b8cf'))
        second = folder_tint.ensure('Base', '#ff3b2f', current=first)
        self.assertNotEqual(second, first)
        self.assertTrue((self.icons / second / 'places/scalable/folder-cyan.svg').is_file())

    def test_the_same_accent_keeps_its_name_and_is_not_rewritten(self):
        first = folder_tint.ensure('Base', '#ff3b2f')
        index = self.icons / first / 'index.theme'
        before = index.stat().st_ino
        self.assertEqual(folder_tint.ensure('Base', '#FF3B2F', current=first), first)
        self.assertEqual(index.stat().st_ino, before)

    def test_a_new_accent_goes_to_the_unused_name_so_apps_reload(self):
        first = folder_tint.ensure('Base', '#ff3b2f')
        second = folder_tint.ensure('Base', '#2fbf4b', current=first)
        self.assertEqual((first, second), ('Nirvana-Accent-A', 'Nirvana-Accent-B'))
        self.assertEqual(folder_tint.ensure('Base', '#c000c0', current=second), 'Nirvana-Accent-A')
        # An accent that still has its slot is reused as it is.
        self.assertEqual(folder_tint.ensure('Base', '#2fbf4b', current='Nirvana-Accent-A'), second)

    def test_a_theme_without_blue_folders_is_left_alone(self):
        for path in (self.icons / 'Base/places/scalable').glob('folder*'):
            path.unlink()
        (self.icons / 'Base/places/scalable/inode-directory.svg').unlink(missing_ok=True)
        (self.icons / 'Base/apps/scalable/dde-file-manager.svg').unlink()
        (self.icons / 'Base/apps/scalable/org.kde.dolphin.svg').unlink()
        self.assertEqual(folder_tint.ensure('Base', '#ff3b2f'), 'Base')
        self.assertFalse((self.icons / 'Nirvana-Accent-A').exists())

    def test_an_accent_like_the_original_blue_keeps_the_original_theme(self):
        self.assertEqual(folder_tint.ensure('Base', '#1f6ee7'), 'Base')

    def test_a_folder_that_is_not_ours_is_never_replaced(self):
        mine = self.icons / 'Nirvana-Accent-A'
        mine.mkdir()
        (mine / 'keep.txt').write_text('mine')
        self.assertEqual(folder_tint.ensure('Base', '#ff3b2f'), 'Base')
        self.assertEqual((mine / 'keep.txt').read_text(), 'mine')


class ManagerFixture(ThemeFixture):
    def setUp(self):
        super().setUp()
        for name in ('Nirvana-Dark', 'Nirvana-Light'):
            self.make_theme(self.root, name)
        config = self.root / 'source'
        shutil.copytree(CORE, config, ignore=shutil.ignore_patterns('__pycache__', 'tests', 'wallpaper.json'))
        self.state = self.root / 'state'
        self.manager = manager_module.Manager(config, self.state, no_runtime=True)
        self.manager.no_runtime = False
        patcher = patch.object(self.manager, 'reload_apps', return_value=([], 'HyprDynamic-A', 'gtk'))
        patcher.start()
        self.addCleanup(patcher.stop)
        # These tests run the real runtime path: they must not touch the live pointer.
        sys.path.insert(0, str(CORE))
        import busy_cursor
        cursor = patch.object(busy_cursor, 'current_cursor', return_value=(None, None))
        cursor.start()
        self.addCleanup(cursor.stop)
        self.preferences = config.parent / 'dots/quickshell/state/appearance.json'


class ManagerTests(ManagerFixture, unittest.TestCase):
    def test_the_selected_theme_is_the_generated_one_everywhere(self):
        result = self.manager.change('set', 'revolution-dark')
        self.assertEqual(result['iconTheme'], 'Nirvana-Accent-A')
        self.assertIn('Inherits=Nirvana-Dark', (self.icons / 'Nirvana-Accent-A/index.theme').read_text())
        self.assertIn('gtk-icon-theme-name=Nirvana-Accent-A', (self.state / 'generated/gtk3-settings.ini').read_text())
        self.assertIn('Nirvana-Accent-A/places/scalable/folder.svg',
                      (self.state / 'generated/icon-map.json').read_text())
        # Another accent selects the other name; the same palette again changes nothing.
        self.assertEqual(self.manager.change('set', 'rose-dawn')['iconTheme'], 'Nirvana-Accent-B')
        self.assertIn('Inherits=Nirvana-Light', (self.icons / 'Nirvana-Accent-B/index.theme').read_text())

    def test_a_tick_that_changes_nothing_does_not_walk_the_icon_theme_again(self):
        import icon_runtime

        def full(walk):  # leaving out the few icons of the generated theme
            return sum(call.kwargs.get('inherited', True) for call in walk.call_args_list)

        self.manager.change('set', 'revolution-dark')
        generated = self.state / 'generated/icon-map.json'
        first = generated.read_text()
        with patch('icon_runtime.icon_map', wraps=icon_runtime.icon_map) as walk:
            for _ in range(3):
                self.manager.change('tick')
            self.assertEqual(full(walk), 0)
            self.assertEqual(generated.read_text(), first)
            # An icon that appears in the theme in use is picked up by the next tick, once.
            (self.icons / 'Nirvana-Dark/places/scalable/brand-new.svg').write_text('<svg/>')
            self.manager.change('tick')
            self.assertEqual(full(walk), 1)
            self.assertIn('"brand-new"', generated.read_text())
            self.manager.change('tick')
            self.assertEqual(full(walk), 1)
            # A missing map is written again from the kept one; a refresh walks the theme again.
            whole = generated.read_text()
            generated.unlink()
            self.manager.change('tick')
            self.assertEqual((full(walk), generated.read_text()), (1, whole))
            self.manager.change('set', 'revolution-dark', force=True)
            self.assertEqual((full(walk), generated.read_text()), (2, whole))
            before = full(walk)
            self.manager.change('set', 'rose-dawn')
            self.assertGreater(full(walk), before)
            self.assertIn('Nirvana-Accent', json.loads(generated.read_text())['folder'])

    def test_a_stamp_from_another_icon_theme_never_keeps_the_map(self):
        import icon_runtime
        self.manager.change('set', 'revolution-dark')
        stamp = self.state / 'icon-map-stamp.json'
        manager_module.json_write(stamp, {'theme': 'Something-Else', 'fingerprint': 'x'})
        generated = self.state / 'generated/icon-map.json'
        right = generated.read_text()
        generated.write_text('{}')
        self.manager.change('tick')
        self.assertEqual(generated.read_text(), right)
        self.assertEqual(manager_module.read_json(stamp)['theme'], self.manager.status()['iconTheme'])

    def test_a_new_accent_walks_only_the_icons_of_the_generated_theme(self):
        import icon_runtime
        for theme in ('revolution-dark', 'rose-dawn'):  # each mode's icons, once
            self.manager.change('set', theme)
        with patch('icon_runtime.icon_map', wraps=icon_runtime.icon_map) as walk:
            for theme in ('rose-midnight', 'ocean', 'revolution-dark', 'rose-dawn'):
                result = self.manager.change('set', theme)
                self.assertTrue(result['iconTheme'].startswith('Nirvana-Accent-'))
                self.assertEqual(json.loads((self.state / 'generated/icon-map.json').read_text()), icon_map(result['iconTheme']))
        self.assertTrue(walk.call_args_list)
        for call in walk.call_args_list:
            self.assertTrue(call.args[0].startswith('Nirvana-Accent-'), call)
            self.assertEqual(call.kwargs, {'inherited': False})

    def test_the_original_blue_palettes_keep_the_plain_theme(self):
        self.assertEqual(self.manager.change('set', 'deepin-dark')['iconTheme'], 'Nirvana-Dark')

    def test_the_preference_keeps_the_folders_as_drawn(self):
        manager_module.json_write(self.preferences, {'desktopStyle': 'current', 'adaptiveFolders': {'current': False}})
        self.assertEqual(self.manager.change('set', 'revolution-dark')['iconTheme'], 'Nirvana-Dark')
        self.assertFalse((self.icons / 'Nirvana-Accent-A').exists())

    def test_the_old_global_switch_still_keeps_the_folders_as_drawn(self):
        manager_module.json_write(self.preferences, {'desktopStyle': 'current', 'folderColor': 'original'})
        self.assertEqual(self.manager.change('set', 'revolution-dark')['iconTheme'], 'Nirvana-Dark')

    def test_other_desktop_styles_are_not_touched(self):
        manager_module.json_write(self.preferences, {'desktopStyle': 'kali'})
        result = self.manager.change('set', 'revolution-dark')
        self.assertEqual(result['iconTheme'], 'Flat-Remix-Blue-Dark')


class IconChoiceTests(ManagerFixture, unittest.TestCase):
    """Each desktop style can use another icon family and decide whether folders follow the accent."""
    def setUp(self):
        super().setUp()
        for name in ('SeviDDE', 'SeviDDE-dark'):
            self.make_theme(self.root, name)
        self.manager.change('set', 'revolution-dark')

    def stored(self):
        return manager_module.read_json(self.preferences)

    def test_the_snapshot_describes_the_style_icons_for_the_settings_page(self):
        result = self.manager.status()
        self.assertEqual((result['iconFamily'], result['iconDefault'], result['adaptiveFolders']), ('nirvana', 'nirvana', True))
        self.assertEqual([item['id'] for item in result['iconFamilies']][:2], ['nirvana', 'sevi'])

    def test_choosing_a_family_applies_it_and_stores_it_for_that_style(self):
        manager_module.json_write(self.preferences, {'desktopStyle': 'current'})
        result = self.manager.desktop_icons('current', family='sevi')
        self.assertEqual((result['iconTheme'], result['iconFamily']), ('SeviDDE-dark', 'sevi'))
        self.assertEqual(self.stored()['iconSets'], {'current': 'sevi'})
        self.assertIn('gtk-icon-theme-name=SeviDDE-dark', (self.state / 'generated/gtk3-settings.ini').read_text())
        self.assertEqual((self.state / 'generated/icon-map.json').read_text().strip(), '{}')

    def test_the_default_family_is_not_stored(self):
        manager_module.json_write(self.preferences, {'desktopStyle': 'current', 'iconSets': {'current': 'sevi'}})
        result = self.manager.desktop_icons('current', family='nirvana')
        self.assertEqual(result['iconFamily'], 'nirvana')
        self.assertNotIn('iconSets', self.stored())

    def test_another_style_is_stored_without_changing_the_icons_in_use(self):
        manager_module.json_write(self.preferences, {'desktopStyle': 'current'})
        before = self.manager.status()['iconTheme']
        self.manager.desktop_icons('deepin', family='sevi')
        self.assertEqual(self.manager.status()['iconTheme'], before)
        self.assertEqual(self.manager.desktop_style('deepin')['iconTheme'], 'SeviDDE-dark')
        self.assertEqual(self.manager.desktop_style('current')['iconTheme'], before)

    def test_switching_to_a_style_with_another_folder_choice_reapplies_the_icons(self):
        manager_module.json_write(self.preferences, {'desktopStyle': 'current'})
        self.manager.desktop_icons('deepin', adaptive=False)
        self.assertEqual(self.manager.desktop_style('deepin')['iconTheme'], 'Nirvana-Dark')
        self.assertTrue(self.manager.desktop_style('current')['iconTheme'].startswith('Nirvana-Accent-'))

    def test_folders_can_be_switched_off_and_on_for_the_active_style(self):
        manager_module.json_write(self.preferences, {'desktopStyle': 'current'})
        self.assertEqual(self.manager.desktop_icons('current', adaptive=False)['iconTheme'], 'Nirvana-Dark')
        self.assertEqual(self.stored()['adaptiveFolders'], {'current': False})
        self.assertTrue(self.manager.desktop_icons('current', adaptive=True)['iconTheme'].startswith('Nirvana-Accent-'))

    def test_an_uninstalled_or_unknown_family_is_refused_without_writing(self):
        manager_module.json_write(self.preferences, {'desktopStyle': 'current'})
        before = self.preferences.read_text()
        for family in ('papirus', 'whitesur'):
            with patch('icon_runtime.icon_roots', return_value=[self.icons]), self.assertRaises(ValueError):
                self.manager.desktop_icons('current', family=family)
        with self.assertRaises(ValueError):
            self.manager.desktop_icons('untrusted', family='sevi')
        self.assertEqual(self.preferences.read_text(), before)

    def test_a_failed_apply_restores_the_preferences(self):
        manager_module.json_write(self.preferences, {'desktopStyle': 'current'})
        before = self.stored()
        with patch.object(self.manager, 'apply', side_effect=OSError('disk')), self.assertRaises(OSError):
            self.manager.desktop_icons('current', family='sevi')
        self.assertEqual(self.stored(), before)

    def test_a_family_that_disappeared_falls_back_to_the_style_default(self):
        manager_module.json_write(self.preferences, {'desktopStyle': 'current', 'iconSets': {'current': 'whitesur'}})
        with patch('icon_runtime.icon_roots', return_value=[self.icons]):
            self.assertEqual(self.manager.change('refresh')['iconFamily'], 'nirvana')


class BusyCursorTests(ManagerFixture, unittest.TestCase):
    """The busy pointer covers a palette change, not the scheduler's no-op ticks."""
    def setUp(self):
        super().setUp()
        import busy_cursor
        self.calls = []
        for patcher in (patch.object(busy_cursor, 'current_cursor', return_value=('Bloom', 24)),
                        patch.object(busy_cursor, 'build_theme', return_value='HyprBusy'),
                        patch.object(busy_cursor, 'set_cursor',
                                     side_effect=lambda theme, size, run=None: self.calls.append((theme, size)) or True)):
            patcher.start()
            self.addCleanup(patcher.stop)

    def test_a_palette_change_shows_the_busy_cursor_and_restores_it(self):
        self.manager.change('set', 'revolution-dark')
        self.assertEqual(self.calls, [('HyprBusy', 24), ('Bloom', 24)])
        self.assertFalse((self.state / 'busy-cursor.json').exists())

    def test_a_tick_with_nothing_to_change_leaves_the_cursor_alone(self):
        self.manager.change('set', 'revolution-dark')
        self.calls.clear()
        self.manager.change('tick')
        self.assertEqual(self.calls, [])

    def test_a_failed_apply_still_restores_the_cursor(self):
        with patch.object(self.manager, 'reload_apps', side_effect=OSError('boom')), self.assertRaises(OSError):
            self.manager.change('set', 'revolution-dark')
        self.assertEqual(self.calls[-1], ('Bloom', 24))

    def test_the_preference_turns_it_off(self):
        manager_module.json_write(self.preferences, {'desktopStyle': 'current', 'busyCursor': False})
        self.manager.change('set', 'revolution-dark')
        self.assertEqual(self.calls, [])


if __name__ == '__main__':
    unittest.main()
