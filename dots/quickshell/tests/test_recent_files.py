"""The files applications opened last, from a temporary shared list."""
import importlib.util
from pathlib import Path
import tempfile
import unittest
from urllib.parse import quote

spec = importlib.util.spec_from_file_location('recent_files', Path(__file__).parents[1] / 'scripts/recent-files.py')
recent_files = importlib.util.module_from_spec(spec)
spec.loader.exec_module(recent_files)

HEAD = ('<?xml version="1.0" encoding="UTF-8"?><xbel version="1.0" xmlns:bookmark="http://www.freedesktop.org/standards/desktop-bookmarks">')


class RecentFilesTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.folder = Path(temporary.name)
        self.entries = []

    def add(self, name, visited, app='loupe', extra='', create=True, href=None):
        path = self.folder / name
        if create:
            path.write_text('x')
        self.entries.append(f'<bookmark href="{href or "file://" + quote(str(path))}" visited="{visited}"><info><metadata>{extra}<bookmark:applications>'
                            f'<bookmark:application name="{app}" exec="&apos;{app} %u&apos;"/></bookmark:applications></metadata></info></bookmark>')

    def names(self):
        source = self.folder / 'list.xbel'
        source.write_text(HEAD + ''.join(self.entries) + '</xbel>')
        return [item['name'] for item in recent_files.recent(source)]

    def test_the_last_used_first_and_only_what_can_be_opened(self):
        self.add('old.png', '2026-01-01T00:00:00Z')
        self.add('año nuevo #1.png', '2026-02-01T00:00:00Z')
        self.add('gone.png', '2026-03-01T00:00:00Z', create=False)
        self.add('secret.png', '2026-03-01T00:00:00Z', extra='<bookmark:private/>')
        self.add('web', '2026-03-01T00:00:00Z', create=False, href='https://example.org/')
        self.assertEqual(self.names(), ['año nuevo #1.png', 'old.png'])

    def test_a_busy_application_leaves_room_for_the_others(self):
        for index in range(9):
            self.add(f'{index}.png', f'2026-02-0{index + 1}T00:00:00Z')
        self.add('book.pdf', '2026-01-01T00:00:00Z', app='zathura')
        self.assertEqual(self.names(), ['8.png', '7.png', '6.png', '5.png', '4.png', 'book.pdf'])

    def test_a_missing_or_broken_list_is_empty(self):
        self.assertEqual(recent_files.recent(self.folder / 'none.xbel'), [])
        (self.folder / 'bad.xbel').write_text('<xbel')
        self.assertEqual(recent_files.recent(self.folder / 'bad.xbel'), [])


if __name__ == '__main__':
    unittest.main()
