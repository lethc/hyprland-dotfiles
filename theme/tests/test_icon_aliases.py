"""The runtime icon map follows the alias links that Nirvana installs."""
import os
from pathlib import Path
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from icon_runtime import icon_map


class IconAliasMapTest(unittest.TestCase):
    def test_application_alias_resolves_to_the_original_in_both_modes(self):
        with tempfile.TemporaryDirectory() as temporary:
            data = Path(temporary)
            themes = data/'icons'
            original = themes/'Nirvana/apps/512/uos-com.tick-tick.png'
            original.parent.mkdir(parents=True)
            original.write_bytes(b'original artwork')
            for name in ('Nirvana', 'Nirvana-Light', 'Nirvana-Dark'):
                root = themes/name
                root.mkdir(exist_ok=True)
                (root/'index.theme').write_text(
                    '[Icon Theme]\nDirectories=apps/512\n'
                    '[apps/512]\nSize=512\nContext=Applications\n')
            for alias in ('ticktick', 'TickTick'):
                original.with_name(alias+'.png').symlink_to(original.name)
                for name in ('Nirvana-Light', 'Nirvana-Dark'):
                    link = themes/name/'apps/512'/(alias+'.png')
                    link.parent.mkdir(parents=True, exist_ok=True)
                    link.symlink_to(os.path.relpath(original, link.parent))
            previous = os.environ.get('XDG_DATA_HOME')
            os.environ['XDG_DATA_HOME'] = str(data)
            try:
                for mode in ('Light', 'Dark'):
                    resolved = icon_map('Nirvana-'+mode)
                    self.assertEqual(resolved['ticktick'], original.as_uri())
                    self.assertEqual(resolved['TickTick'], original.as_uri())
            finally:
                if previous is None:
                    os.environ.pop('XDG_DATA_HOME')
                else:
                    os.environ['XDG_DATA_HOME'] = previous


if __name__ == '__main__':
    unittest.main()
