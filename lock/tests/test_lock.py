"""The lock launcher, with awww, hyprlock and systemctl replaced."""
import os
from pathlib import Path
import sys
import tempfile
import unittest
from unittest import mock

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

    def test_avatar_prefers_the_face_file(self):
        with self.awww(''):
            self.assertIn(f'$HYPR_LOCK_AVATAR = {ROOT / "avatar.png"}', lock.prepare().read_text())
            (self.root / '.face').write_bytes(b'')
            self.assertIn(f'$HYPR_LOCK_AVATAR = {self.root / "state/hypr-lock/avatar"}', lock.prepare().read_text())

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
