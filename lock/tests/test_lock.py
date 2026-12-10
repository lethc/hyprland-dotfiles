"""The lock launcher, with awww, hyprlock and systemctl replaced."""
import os
from pathlib import Path
import sys
import tempfile
import unittest
from unittest import mock

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
import lock  # noqa: E402

QUERY = ': {monitor}: 1920x1080, scale: 1, currently displaying: image: {image}\n'


class LockTests(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.root = Path(directory.name)
        env = mock.patch.dict(os.environ, {'HOME': str(self.root), 'XDG_STATE_HOME': str(self.root / 'state'),
                                           'XDG_RUNTIME_DIR': str(self.root)})
        env.start()
        self.addCleanup(env.stop)
        # Never read the real account's pictures.
        for name in ('ACCOUNT_ICONS', 'SDDM_FACES'):
            patch = mock.patch.object(lock, name, self.root / name)
            patch.start()
            self.addCleanup(patch.stop)

    def awww(self, text):
        return mock.patch.object(lock.subprocess, 'run', return_value=mock.Mock(stdout=text))

    def test_each_monitor_gets_its_wallpaper_through_a_safe_name(self):
        images = [self.root / 'one # $x.JPG', self.root / 'two.png']
        for image in images:
            image.write_bytes(b'')
        output = ''.join(QUERY.format(monitor=m, image=i) for m, i in zip(('eDP-1', 'HDMI-A-1'), images))
        with self.awww(output):
            text = lock.prepare().read_text()
        for monitor, image, suffix in zip(('eDP-1', 'HDMI-A-1'), images, ('.jpg', '.png')):
            link = self.root / 'state/hypr-lock' / f'wallpaper-{monitor}{suffix}'
            self.assertIn(f'monitor = {monitor}\n    path = {link}\n', text)
            self.assertEqual(link.resolve(), image)
        self.assertNotIn('#', text)

    def shown_avatar(self):
        with self.awww(''):
            line = lock.prepare().read_text().splitlines()[0]
        return Path(line.removeprefix('$HYPR_LOCK_AVATAR = '))

    def test_the_bundled_avatar_is_used_without_a_profile_picture(self):
        self.assertEqual(self.shown_avatar(), ROOT / 'avatar.png')

    def test_any_profile_picture_becomes_a_square_png(self):
        user = os.environ.get('USER') or lock.pwd.getpwuid(os.getuid()).pw_name
        os.environ['USER'] = user
        places = [lock.SDDM_FACES / f'{user}.face.icon', lock.ACCOUNT_ICONS / user,
                  self.root / '.face.icon', self.root / '.face']
        # From the least preferred place to the most: each one takes over.
        for shade, source in enumerate(places, 1):
            source.parent.mkdir(exist_ok=True)
            Image.new('RGB', (400, 200), (shade * 40, 0, 0)).save(source, 'JPEG')
            copy = self.shown_avatar()
            with Image.open(copy) as image:
                self.assertEqual((image.format, image.size), ('PNG', (256, 256)))
                self.assertAlmostEqual(image.getpixel((128, 128))[0], shade * 40, delta=3)

    def test_an_unreadable_picture_is_skipped(self):
        (self.root / '.face').write_bytes(b'not an image')
        with mock.patch.object(sys, 'stderr'):
            self.assertEqual(self.shown_avatar(), ROOT / 'avatar.png')

    def test_hyprlock_starts_even_if_the_decoration_fails(self):
        with mock.patch.object(lock, 'prepare', side_effect=RuntimeError('broken')), \
                mock.patch.object(lock.os, 'execvp') as execvp, mock.patch.object(sys, 'stderr'):
            lock.main([])
        execvp.assert_called_once_with('hyprlock', ['hyprlock'])

    def test_powering_off_needs_two_clicks(self):
        with mock.patch.object(lock.subprocess, 'run') as run:
            lock.power()
            run.assert_not_called()
            self.assertTrue(lock.power_hint())
            lock.power()
            run.assert_called_once_with(['systemctl', 'poweroff'])
        self.assertEqual(lock.power_hint(), '')

    def test_an_old_first_click_expires(self):
        with mock.patch.object(lock.subprocess, 'run') as run:
            lock.power()
            old = lock.runtime_flag().stat().st_mtime - lock.CONFIRM_SECONDS - 1
            os.utime(lock.runtime_flag(), (old, old))
            lock.power()
        run.assert_not_called()


if __name__ == '__main__':
    unittest.main()
