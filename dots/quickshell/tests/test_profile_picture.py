"""The Settings profile picture adapter, in a temporary home."""
import importlib.util
import os
from pathlib import Path
import tempfile
import unittest
from unittest import mock

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location('profile_picture', ROOT / 'scripts/profile-picture.py')
adapter = importlib.util.module_from_spec(spec)
spec.loader.exec_module(adapter)


class ProfilePictureTests(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.home = Path(directory.name)
        for patch in (mock.patch.dict(os.environ, {'HOME': str(self.home)}),
                      mock.patch.object(adapter.lock, 'ACCOUNT_ICONS', self.home / 'accounts'),
                      mock.patch.object(adapter.lock, 'SDDM_FACES', self.home / 'sddm')):
            patch.start()
            self.addCleanup(patch.stop)

    def picture(self, name, size, colour='red'):
        path = self.home / name
        Image.new('RGB', size, colour).save(path)
        return str(path)

    def test_a_picture_is_saved_as_a_square_face_file(self):
        self.assertFalse(adapter.main(['status'])['custom'])
        result = adapter.main(['set', self.picture('wide.jpg', (1600, 900))])
        self.assertEqual((result['path'], result['custom'], result['removable'], result['error']),
                         (str(self.home / '.face'), True, True, ''))
        with Image.open(self.home / '.face') as image:
            self.assertEqual((image.format, image.size), ('PNG', (512, 512)))

    def test_replacing_and_removing_keep_the_previous_picture(self):
        adapter.main(['set', self.picture('one.png', (64, 64), 'red')])
        first = (self.home / '.face').read_bytes()
        adapter.main(['set', self.picture('two.png', (64, 64), 'blue')])
        self.assertEqual((self.home / '.face.bak').read_bytes(), first)
        second = (self.home / '.face').read_bytes()
        self.assertFalse(adapter.main(['clear'])['removable'])
        self.assertEqual((self.home / '.face.bak').read_bytes(), second)

    def test_a_file_that_is_not_a_picture_changes_nothing(self):
        adapter.main(['set', self.picture('good.png', (64, 64))])
        before = (self.home / '.face').read_bytes()
        (self.home / 'bad.png').write_text('no')
        self.assertEqual(adapter.main(['set', str(self.home / 'bad.png')])['error'], 'unreadable')
        self.assertEqual((self.home / '.face').read_bytes(), before)
        self.assertEqual(sorted(p.name for p in self.home.glob('.face*')), ['.face'])

    def test_cancelling_the_chooser_changes_nothing(self):
        with mock.patch.object(adapter.subprocess, 'run', return_value=mock.Mock(returncode=1, stdout='')):
            self.assertEqual(adapter.main(['choose', 'Title', 'Images'])['error'], '')
        self.assertFalse((self.home / '.face').exists())

    def test_the_chosen_file_is_used(self):
        chosen = self.picture('mine pic #1.png', (80, 60))
        with mock.patch.object(adapter.subprocess, 'run', return_value=mock.Mock(returncode=0, stdout=chosen + '\n')):
            self.assertTrue(adapter.main(['choose', 'Title', 'Images'])['custom'])


if __name__ == '__main__':
    unittest.main()
