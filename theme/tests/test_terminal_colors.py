"""Open Foot windows get the new palette through the xterm colour sequences."""
import os
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import terminal_colors

INI = '''[main]
initial-color-theme=dark

[colors-dark]
foreground=e8e7ef
background=111016
selection-foreground=e8e7ef
selection-background=4c242d
urls=e76a85
regular0=1e1c26
regular1=e08591
bright7=ffffff

[colors-light]
foreground=000000
background=ffffff
'''


class SequenceTests(unittest.TestCase):
    def test_the_slot_of_the_current_mode_is_read(self):
        dark = terminal_colors.read_colours(INI, 'dark')
        self.assertEqual((dark['background'], dark['regular1']), ('111016', 'e08591'))
        self.assertEqual(terminal_colors.read_colours(INI, 'light'), {'foreground': '000000', 'background': 'ffffff'})

    def test_sequence_sets_the_defaults_and_the_ansi_palette(self):
        out = terminal_colors.sequence(terminal_colors.read_colours(INI, 'dark'))
        self.assertIn('\033]10;rgb:e8/e7/ef\033\\', out)
        self.assertIn('\033]11;rgb:11/10/16\033\\', out)
        self.assertIn('\033]17;rgb:4c/24/2d\033\\', out)
        self.assertIn('\033]19;rgb:e8/e7/ef\033\\', out)
        self.assertIn('\033]4;0;rgb:1e/1c/26;1;rgb:e0/85/91;15;rgb:ff/ff/ff\033\\', out)

    def test_nothing_is_sent_without_colours(self):
        self.assertEqual(terminal_colors.sequence({}), '')
        self.assertEqual(terminal_colors.push('[main]\n', 'dark', proc='/nonexistent'), 0)


class TerminalDiscoveryTests(unittest.TestCase):
    def process(self, proc, pid, name, parent, tty=None):
        folder = proc / str(pid)
        (folder / 'fd').mkdir(parents=True)
        (folder / 'stat').write_text(f'{pid} ({name}) S {parent} 1 1 0 -1 0')
        if tty:
            (folder / 'fd/0').symlink_to(tty)

    def test_only_programs_inside_foot_are_reached(self):
        with tempfile.TemporaryDirectory() as directory:
            proc = Path(directory)
            self.process(proc, 10, 'foot', 1)
            self.process(proc, 11, 'zsh', 10, '/dev/pts/3')
            self.process(proc, 12, 'nvim', 11, '/dev/pts/3')
            self.process(proc, 20, 'kitty', 1)
            self.process(proc, 21, 'zsh', 20, '/dev/pts/4')
            self.process(proc, 30, 'herdr (srv)', 1)
            self.process(proc, 31, 'zsh', 30, '/dev/pts/5')
            self.process(proc, 40, 'foot', 1, '/dev/pts/6')
            self.process(proc, 41, 'zsh', 40, '/dev/null')
            self.assertEqual(terminal_colors.terminal_ttys(str(proc)), ['/dev/pts/3'])

    def test_other_users_processes_are_ignored(self):
        with tempfile.TemporaryDirectory() as directory:
            proc = Path(directory)
            self.process(proc, 10, 'foot', 1)
            self.process(proc, 11, 'zsh', 10, '/dev/pts/3')
            self.assertEqual(terminal_colors.terminal_ttys(str(proc), uid=os.getuid() + 1), [])

    def test_push_writes_to_each_terminal_once(self):
        written = []
        with patch.object(terminal_colors, 'terminal_ttys', return_value=['/dev/pts/3', '/dev/pts/9']), \
                patch.object(terminal_colors.os, 'open', side_effect=lambda path, flags: len(written) + 100), \
                patch.object(terminal_colors.os, 'write', side_effect=lambda fd, data: written.append(data)), \
                patch.object(terminal_colors.os, 'close'):
            self.assertEqual(terminal_colors.push(INI, 'dark'), 2)
        self.assertEqual(len(written), 2)
        self.assertIn(b'\033]11;rgb:11/10/16', written[0])

    def test_an_unwritable_terminal_is_skipped(self):
        with patch.object(terminal_colors, 'terminal_ttys', return_value=['/dev/pts/3']), \
                patch.object(terminal_colors.os, 'open', side_effect=PermissionError):
            self.assertEqual(terminal_colors.push(INI, 'dark'), 0)


if __name__ == '__main__':
    unittest.main()
