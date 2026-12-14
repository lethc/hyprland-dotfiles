"""The dock stack's listing and opening, on a temporary folder."""
import contextlib
import importlib.util
import io
import json
import os
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

spec = importlib.util.spec_from_file_location('dock_stack', Path(__file__).parents[1] / 'scripts/dock-stack.py')
stack = importlib.util.module_from_spec(spec)
spec.loader.exec_module(stack)


class DockStackTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.folder = Path(temporary.name)
        patcher = patch.object(stack, 'folder_path', return_value=self.folder)
        patcher.start()
        self.addCleanup(patcher.stop)

    def add(self, name, mtime):
        path = self.folder / name
        path.write_text('x')
        os.utime(path, (mtime, mtime))
        return path

    def listing(self, sort):
        output = io.StringIO()
        with contextlib.redirect_stdout(output):
            stack.listing('downloads', sort)
        return json.loads(output.getvalue().splitlines()[0])

    def names(self, sort):
        return [item['name'] for item in self.listing(sort)['items']]

    def test_newest_first_by_date_and_case_blind_by_name(self):
        self.add('Beta.txt', 3000)
        self.add('alfa.txt', 1000)
        self.add('gamma.txt', 2000)
        self.assertEqual(self.names('modified'), ['Beta.txt', 'gamma.txt', 'alfa.txt'])
        self.assertEqual(self.names('name'), ['alfa.txt', 'Beta.txt', 'gamma.txt'])
        for sort in ('added', 'created', 'kind'):
            self.assertEqual(len(self.names(sort)), 3, sort)

    def test_hidden_files_stay_out_and_broken_links_do_not_fail(self):
        self.add('.secreto', 1000)
        (self.folder / 'roto').symlink_to(self.folder / 'no-existe')
        result = self.listing('name')
        self.assertEqual([item['name'] for item in result['items']], ['roto'])
        self.assertEqual(result['total'], 1)

    def test_total_counts_everything_beyond_the_limit(self):
        for number in range(5):
            self.add(f'{number}.txt', 1000 + number)
        with patch.object(stack, 'LIMIT', 2):
            result = self.listing('modified')
        self.assertEqual(result['total'], 5)
        self.assertEqual([item['name'] for item in result['items']], ['4.txt', '3.txt'])

    def test_pictures_carry_their_own_preview(self):
        self.add('foto.png', 1000)
        self.add('nota.txt', 900)
        items = {item['name']: item for item in self.listing('name')['items']}
        self.assertTrue(items['foto.png']['uri'].startswith('file://'))
        self.assertEqual(items['nota.txt']['uri'], '')

    def test_unknown_order_is_rejected(self):
        with self.assertRaises(ValueError):
            stack.listing('downloads', 'size')

    def test_open_only_reaches_direct_children(self):
        self.add('nota.txt', 1000)
        with patch.object(stack.subprocess, 'Popen') as launch:
            stack.open_item('downloads', 'nota.txt')
            for name in ('../nota.txt', '/etc/passwd', '..', 'no-existe'):
                with self.assertRaises(ValueError, msg=name):
                    stack.open_item('downloads', name)
        launch.assert_called_once()
        self.assertEqual(launch.call_args.args[0], ['xdg-open', str(self.folder / 'nota.txt')])

    def test_launchers_are_revealed_never_executed(self):
        path = self.add('trampa.desktop', 1000)
        with patch.object(stack.subprocess, 'Popen') as launch:
            stack.open_item('downloads', 'trampa.desktop')
        self.assertEqual(launch.call_args.args[0], ['dolphin', '--select', str(path)])


if __name__ == '__main__':
    unittest.main()
