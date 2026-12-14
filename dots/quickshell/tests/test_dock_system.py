"""Folder launch routing, without opening any external applications."""
import importlib.util
from pathlib import Path
import unittest
from types import SimpleNamespace
from unittest.mock import patch

spec = importlib.util.spec_from_file_location('dock_system', Path(__file__).parents[1] / 'scripts/dock-system.py')
dock = importlib.util.module_from_spec(spec)
spec.loader.exec_module(dock)


class DockFolderTests(unittest.TestCase):
    def test_trash_uses_dolphin_kio_not_default_url_handler(self):
        with patch.object(dock.subprocess, 'Popen') as launch:
            dock.open_folder('trash')
        self.assertEqual(launch.call_args.args[0], ['dolphin', 'trash:/'])
        self.assertTrue(launch.call_args.kwargs['start_new_session'])

    def test_downloads_keeps_default_folder_handler_and_spaces(self):
        with patch.object(dock, 'downloads', return_value='/home/user/Mis Descargas'), patch.object(dock.subprocess, 'Popen') as launch:
            dock.open_folder('downloads')
        self.assertEqual(launch.call_args.args[0], ['xdg-open', '/home/user/Mis Descargas'])

    def test_documents_uses_custom_xdg_path_without_shell_interpretation(self):
        custom = "/home/user/Mis documentos $(archivo)"
        with patch.object(dock.subprocess, 'run', return_value=SimpleNamespace(stdout=custom + "\n")) as resolve, patch.object(dock.subprocess, 'Popen') as launch:
            dock.open_folder('documents')
        self.assertEqual(resolve.call_args.args[0], ['xdg-user-dir', 'DOCUMENTS'])
        self.assertEqual(launch.call_args.args[0], ['xdg-open', custom])

    def test_public_directory_uses_publicshare_xdg_key(self):
        with patch.object(dock.subprocess, 'run', return_value=SimpleNamespace(stdout='/home/user/Público\n')) as resolve:
            self.assertEqual(dock.user_directory('public'), '/home/user/Público')
        self.assertEqual(resolve.call_args.args[0], ['xdg-user-dir', 'PUBLICSHARE'])

    def test_empty_or_relative_xdg_output_cannot_open_working_directory(self):
        for value in ['', 'relative/folder']:
            with self.subTest(value=value), patch.object(dock.subprocess, 'run', return_value=SimpleNamespace(stdout=value)), patch.object(dock.Path, 'home', return_value=Path('/home/user')):
                self.assertEqual(dock.user_directory('documents'), '/home/user/Documents')

    def test_directory_disabled_by_pointing_at_home_uses_the_conventional_folder(self):
        with patch.object(dock.subprocess, 'run', return_value=SimpleNamespace(stdout='/home/user/\n')), patch.object(dock.Path, 'home', return_value=Path('/home/user')):
            self.assertEqual(dock.user_directory('pictures'), '/home/user/Pictures')

    def test_home_does_not_call_xdg_resolver(self):
        with patch.object(dock.Path, 'home', return_value=Path('/home/user')), patch.object(dock.subprocess, 'run') as resolve, patch.object(dock.subprocess, 'Popen') as launch:
            dock.open_folder('home')
        resolve.assert_not_called()
        self.assertEqual(launch.call_args.args[0], ['xdg-open', '/home/user'])

    def test_unknown_location_does_not_launch(self):
        with patch.object(dock.subprocess, 'Popen') as launch:
            with self.assertRaises(ValueError):
                dock.open_folder('https://example.org')
        launch.assert_not_called()


if __name__ == '__main__':
    unittest.main()
