"""The desktop installer clones nirvana-icons and hands over to its own installer."""
from importlib.machinery import SourceFileLoader
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

wrapper = SourceFileLoader('install_nirvana_wrapper', str(Path(__file__).resolve().parents[1]/'install-nirvana')).load_module()

RECORDER = ("import json, os, sys\n"
            "from pathlib import Path\n"
            "Path(os.environ['NIRVANA_TEST_OUT']).write_text(json.dumps(sys.argv[1:]))\n")


def repository(root, installer=True, branch='main'):
    """A tiny local stand-in for the nirvana-icons repository."""
    path = root/'remote'
    (path/'tools').mkdir(parents=True)
    if installer:
        (path/'tools/install_theme.py').write_text(RECORDER)
    else:
        (path/'README.md').write_text('no tools here')
    git = ['git', '-c', 'user.name=test', '-c', 'user.email=test@example.invalid', '-C', str(path)]
    subprocess.run([*git, 'init', '-q', '-b', branch], check=True)
    subprocess.run([*git, 'add', '-A'], check=True)
    subprocess.run([*git, 'commit', '-q', '-m', 'init'], check=True)
    return path


class InstallerWrapperTests(unittest.TestCase):
    def run_wrapper(self, extra):
        with tempfile.TemporaryDirectory() as temporary:
            out = Path(temporary)/'out.json'
            os.environ['NIRVANA_TEST_OUT'] = str(out)
            saved = sys.argv
            try:
                wrapper.main(list(extra))
            finally:
                sys.argv = saved
                os.environ.pop('NIRVANA_TEST_OUT')
            return json.loads(out.read_text())

    def test_clone_is_built_from_and_options_are_forwarded(self):
        with tempfile.TemporaryDirectory() as temporary:
            remote = repository(Path(temporary))
            seen = self.run_wrapper(['--repo', str(remote), '--destination', '/tmp/icons'])
            self.assertEqual(seen[0], '--source')
            self.assertTrue(seen[1].endswith('/nirvana-icons'))
            self.assertEqual(seen[2:], ['--destination', '/tmp/icons'])

    def test_ref_selects_the_branch(self):
        with tempfile.TemporaryDirectory() as temporary:
            remote = repository(Path(temporary), branch='release')
            self.assertEqual(self.run_wrapper(['--repo', str(remote), '--ref', 'release'])[0], '--source')
            with self.assertRaises(subprocess.CalledProcessError):
                self.run_wrapper(['--repo', str(remote), '--ref', 'main'])

    def test_environment_variables_choose_the_repository(self):
        with tempfile.TemporaryDirectory() as temporary:
            remote = repository(Path(temporary))
            os.environ['NIRVANA_ICONS_REPO'] = str(remote)
            try:
                self.assertEqual(self.run_wrapper([])[0], '--source')
            finally:
                os.environ.pop('NIRVANA_ICONS_REPO')

    def test_existing_checkout_is_used_without_cloning(self):
        with tempfile.TemporaryDirectory() as temporary:
            remote = repository(Path(temporary))
            seen = self.run_wrapper(['--source', str(remote), '--repo', '/does/not/exist'])
            self.assertEqual(seen, ['--source', str(remote)])

    def test_repository_without_the_installer_is_rejected(self):
        with tempfile.TemporaryDirectory() as temporary:
            remote = repository(Path(temporary), installer=False)
            with self.assertRaises(SystemExit):
                self.run_wrapper(['--repo', str(remote)])

    def test_take_reads_both_option_forms(self):
        args = ['--a=1', '--b', '2', 'rest']
        self.assertEqual(wrapper.take(args, '--a'), '1')
        self.assertEqual(wrapper.take(args, '--b'), '2')
        self.assertEqual(args, ['rest'])
        self.assertIsNone(wrapper.take(args, '--c'))


if __name__ == '__main__':
    unittest.main()
