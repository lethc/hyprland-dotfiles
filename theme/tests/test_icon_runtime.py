"""Icon indexing follows theme directories and ignores unusable symlinks."""
import json
import os
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
import sys
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import icon_runtime
from icon_runtime import icon_map, selected_theme, managed_theme

class IconRuntimeTests(unittest.TestCase):
    def test_desktop_selection(self):
        with tempfile.TemporaryDirectory() as directory:
            state = Path(directory)
            self.assertEqual(selected_theme('current', 'light'), 'Nirvana-Light')
            self.assertEqual(selected_theme('current', 'dark'), 'Nirvana-Dark')
            self.assertEqual(selected_theme('kali', 'dark'), 'Flat-Remix-Blue-Dark')
            self.assertEqual(selected_theme('deepin', 'light'), 'Nirvana-Light')
            self.assertEqual(selected_theme('deepin', 'dark'), 'Nirvana-Dark')
            self.assertEqual(selected_theme('bottom', 'light'), 'Nirvana-Light')
            self.assertEqual(selected_theme('bottom', 'dark'), 'Nirvana-Dark')
            self.assertEqual(selected_theme('i3', 'dark'), 'Nirvana-Dark')
            self.assertEqual(selected_theme('i3', 'light'), 'Nirvana-Light')
            self.assertTrue(managed_theme('Nirvana-Dark'))

    def test_family_selection_per_style(self):
        self.assertEqual(selected_theme('current', 'dark', 'sevi'), 'SeviDDE-dark')
        self.assertEqual(selected_theme('i3', 'light', 'sevi'), 'SeviDDE')
        self.assertEqual(selected_theme('i3', 'light', 'whitesur'), 'WhiteSur-light')
        self.assertEqual(selected_theme('kali', 'dark', 'unknown'), 'Flat-Remix-Blue-Dark')
        self.assertEqual([icon_runtime.default_family(s) for s in ('current', 'bottom', 'deepin', 'kali', 'i3')],
                         ['nirvana', 'nirvana', 'nirvana', 'flat-remix', 'nirvana'])

    def test_a_chosen_family_needs_both_variants_installed(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            for name in ('Reversal', 'breeze', 'breeze-dark'):
                (root/name).mkdir()
                (root/name/'index.theme').write_text('[Icon Theme]\n')
            with patch('icon_runtime.icon_roots', return_value=[root]):
                self.assertEqual([f['id'] for f in icon_runtime.available_families()], ['breeze'])
                self.assertEqual(icon_runtime.family_for('i3', {'iconSets': {'i3': 'breeze'}}), 'breeze')
                self.assertEqual(icon_runtime.family_for('i3', {'iconSets': {'i3': 'reversal'}}), 'nirvana')
                self.assertEqual(icon_runtime.family_for('i3', {'iconSets': {'i3': 'nope'}}), 'nirvana')
                self.assertEqual(icon_runtime.family_for('i3', {'iconSets': 'bad'}), 'nirvana')

    def test_adaptive_folders_default_on_and_honour_both_switches(self):
        self.assertTrue(icon_runtime.adaptive_folders('current', {}))
        self.assertFalse(icon_runtime.adaptive_folders('current', {'folderColor': 'original'}))
        self.assertFalse(icon_runtime.adaptive_folders('current', {'adaptiveFolders': {'current': False}}))
        self.assertTrue(icon_runtime.adaptive_folders('current', {'adaptiveFolders': {'current': True}, 'folderColor': 'original'}))
        self.assertTrue(icon_runtime.adaptive_folders('deepin', {'adaptiveFolders': {'current': False}}))

    def test_inheritance_child_override_size_priority_and_cycle(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            for theme, parent in [('Child', 'Parent'), ('Parent', 'Child')]:
                base = root/'icons'/theme
                for size in (16, 256):
                    folder = base/'apps'/str(size)
                    folder.mkdir(parents=True)
                    (folder/'same.png').write_bytes(b'png')
                (base/'apps/16/inherited.png').write_bytes(b'png')
                (base/'index.theme').write_text('[Icon Theme]\nDirectories=apps/16,apps/256\n'
                    f'Inherits={parent}\n[apps/16]\nSize=16\n[apps/256]\nSize=256\n')
            (root/'icons/Child/apps/16/inherited.png').unlink()
            with patch.dict(os.environ, {'XDG_DATA_HOME': str(root)}):
                result = icon_map('Child')
            self.assertIn('/Child/apps/256/same.png', result['same'])
            self.assertIn('/Parent/apps/16/inherited.png', result['inherited'])

    def test_a_theme_in_several_roots_joins_them_all(self):
        # The user's hicolor hid the system one, where programs leave their own icon.
        with tempfile.TemporaryDirectory() as directory:
            roots = [Path(directory)/'user', Path(directory)/'system']
            for root, names in zip(roots, (('shared',), ('shared', 'opera-gx', 'tray-symbolic'))):
                (root/'hicolor/48/apps').mkdir(parents=True)
                (root/'hicolor/index.theme').write_text('[Icon Theme]\nDirectories=48/apps\n[48/apps]\nSize=48\nContext=Applications\n')
                for name in names:
                    (root/f'hicolor/48/apps/{name}.png').write_bytes(b'png')
            with patch('icon_runtime.icon_roots', return_value=roots):
                result = icon_map('hicolor')
                before = icon_runtime.icon_fingerprint('hicolor')
                self.assertIn('/system/hicolor/48/apps/opera-gx.png', result['opera-gx'])
                self.assertIn('/user/hicolor/48/apps/shared.png', result['shared'])
                self.assertNotIn('tray-symbolic', result)
                os.utime(roots[1]/'hicolor/48/apps', ns=(1, 1))
                self.assertNotEqual(icon_runtime.icon_fingerprint('hicolor'), before)

    def test_the_fingerprint_changes_only_when_the_icons_of_the_chain_change(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            for theme, parent in (('Child', 'Parent'), ('Parent', '')):
                base = root/'icons'/theme
                (base/'apps/16').mkdir(parents=True)
                (base/'apps/16/one.png').write_bytes(b'png')
                (base/'index.theme').write_text(f'[Icon Theme]\nDirectories=apps/16\nInherits={parent}\n[apps/16]\nSize=16\n')
            (root/'icons/Elsewhere/apps/16').mkdir(parents=True)
            (root/'icons/Elsewhere/index.theme').write_text('[Icon Theme]\nDirectories=apps/16\n')

            def stamp():
                with patch.dict(os.environ, {'XDG_DATA_HOME': str(root)}):
                    return icon_runtime.icon_fingerprint('Child')

            first = stamp()
            self.assertEqual(stamp(), first)
            # Reading an icon, or touching a theme outside the chain, changes nothing.
            (root/'icons/Child/apps/16/one.png').read_bytes()
            (root/'icons/Elsewhere/apps/16/x.png').write_bytes(b'png')
            self.assertEqual(stamp(), first)
            # An icon added to, or removed from, the theme or one it inherits does.
            seen = {first}
            for change in (lambda: (root/'icons/Child/apps/16/two.png').write_bytes(b'png'),
                           lambda: (root/'icons/Parent/apps/16/three.png').write_bytes(b'png'),
                           lambda: (root/'icons/Parent/apps/16/three.png').unlink(),
                           lambda: (root/'icons/Child/apps/16/link.png').symlink_to('one.png')):
                change()
                now = stamp()
                self.assertNotIn(now, seen)
                seen.add(now)
            # So does retargeting a link, and the theme file itself.
            (root/'icons/Child/apps/16/link.png').unlink()
            (root/'icons/Child/apps/16/link.png').symlink_to('two.png')
            self.assertNotIn(stamp(), seen)
            before = stamp()
            (root/'icons/Parent/index.theme').write_text('[Icon Theme]\nDirectories=apps/16\n[apps/16]\nSize=16\n')
            self.assertNotEqual(stamp(), before)
            # A theme that is not installed still gives a stamp (and another one once it is).
            with patch.dict(os.environ, {'XDG_DATA_HOME': str(root)}):
                self.assertNotEqual(icon_runtime.icon_fingerprint('Nowhere'), icon_runtime.icon_fingerprint('Child'))

    def test_kept_maps_match_a_walk_and_follow_the_installed_icons(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            for theme, parent in (('Child', 'Parent'), ('Parent', '')):
                base = root/'icons'/theme
                (base/'apps/16').mkdir(parents=True)
                for name in ('same', theme.lower()):
                    (base/f'apps/16/{name}.png').write_bytes(b'png')
                (base/'index.theme').write_text(f'[Icon Theme]\nDirectories=apps/16\nInherits={parent}\n[apps/16]\nSize=16\n')
            kept = root/'kept'
            with patch.dict(os.environ, {'XDG_DATA_HOME': str(root)}):
                self.assertEqual(icon_runtime.IconMaps(kept).get('Child'), icon_map('Child'))
                # The generated theme on top of the one it inherits from: its own icons win.
                self.assertEqual(icon_runtime.IconMaps(kept).get('Child', 'Parent'), icon_map('Child'))
                with patch('icon_runtime.icon_map') as walk:
                    self.assertEqual(set(icon_runtime.IconMaps(kept).get('Child')), {'same', 'child', 'parent'})
                    walk.assert_not_called()
                (root/'icons/Parent/apps/16/new.png').write_bytes(b'png')
                self.assertIn('new', icon_runtime.IconMaps(kept).get('Child'))
                # A damaged file is walked again, and so is everything once forgotten.
                for text in ('', '[]', '{"fingerprint": 1}'):
                    (kept/'Child.json').write_text(text)
                    self.assertEqual(icon_runtime.IconMaps(kept).get('Child'), icon_map('Child'))
                icon_runtime.IconMaps(kept).forget()
                self.assertEqual(list(kept.iterdir()), [])
                # Without a place to keep them they are only slower.
                (root/'file').write_text('')
                self.assertEqual(icon_runtime.IconMaps(root/'file/maps').get('Child'), icon_map('Child'))

    def test_index_priority_symlinks_and_previous_theme(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            theme = root/'icons/Test-Flat'
            for folder in ['apps/scalable','places/scalable']:
                (theme/folder).mkdir(parents=True)
                (theme/folder/'same.svg').write_text('<svg/>')
            (theme/'index.theme').write_text('[Icon Theme]\nDirectories=places/scalable,apps/scalable\n')
            (theme/'apps/scalable/alias.svg').symlink_to('same.svg')
            (theme/'apps/scalable/missing.svg').symlink_to('absent.svg')
            with patch.dict(os.environ, {'XDG_DATA_HOME':str(root)}):
                result = icon_map('Test-Flat')
            self.assertIn('/apps/scalable/same.svg', result['same'])
            self.assertIn('alias',result)
            self.assertEqual(result['alias'], result['same'])
            self.assertNotIn('missing',result)
