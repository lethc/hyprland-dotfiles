"""Capture/OCR cues stay exclusive, independent of the notification language."""
import json
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

SCRIPT = Path(__file__).resolve().parents[2] / '.scripts/utils/screenshot'


class CaptureSoundsTests(unittest.TestCase):
    def desk(self):
        """A home with stand-ins for every tool: (its folder, the log of their calls, the environment)."""
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        root = Path(directory.name)
        config = root / '.config'
        session = config / 'hypr/language/session.sh'
        session.parent.mkdir(parents=True)
        session.write_text('hypr_text() { printf "%s:%s" "$TEST_LANGUAGE" "$1"; }\n')
        bin_dir = root / 'bin'
        bin_dir.mkdir()
        mock = bin_dir / 'mock'
        mock.write_text('''#!/usr/bin/python3
import json, os, sys
from pathlib import Path
name, args = Path(sys.argv[0]).name, sys.argv[1:]
if name in ('notify-send', 'paplay'):
    with open(os.environ['CAPTURE_LOG'], 'a') as log:
        log.write(json.dumps([name, *args]) + '\\n')
elif name == 'hyprshot':
    Path(args[args.index('-o') + 1], args[args.index('-f') + 1]).touch()
elif name in ('grim', 'swappy'):
    Path(args[-1]).touch()
elif name == 'date':
    print('capture-test-' + os.environ['CAPTURE_TEST_ID'])
elif name == 'slurp':
    print('0,0 10x10')
elif name == 'tesseract':
    print('Recognised text')
elif name == 'wl-copy':
    sys.stdin.read()
elif name == 'qs':
    with open(os.environ['CAPTURE_LOG'], 'a') as log:
        log.write(json.dumps([name, *args]) + '\\n')
    print(os.environ.get('CAPTURE_SHELL', ''))
elif name == 'hyprctl':
    print('[{"name":"test-monitor","focused":true}]')
''')
        mock.chmod(0o755)
        for name in ('notify-send', 'paplay', 'hyprshot', 'grim', 'slurp',
                     'tesseract', 'wl-copy', 'hyprctl', 'swappy', 'date', 'qs'):
            (bin_dir / name).symlink_to(mock)
        log = root / 'calls.jsonl'
        env = {**os.environ, 'HOME': str(root), 'XDG_CONFIG_HOME': str(config),
               'PATH': f'{bin_dir}:/usr/bin', 'CAPTURE_LOG': str(log),
               'CAPTURE_TEST_ID': root.name}
        return root, log, env

    def test_the_shell_makes_the_capture_when_it_runs(self):
        root, log, env = self.desk()
        for mode, asked in (('screenshot', ['take', 'copy']), ('editScreenshot', ['take', 'edit']), ('saveScreenshot', ['take', 'save']),
                            ('fullScreenshot', ['screen', 'save']), ('ocrScreenshot', ['text', 'eng']), ('esOcrScreenshot', ['text', 'spa']),
                            ('korOcrScreenshot', ['text', 'kor'])):
            with self.subTest(mode):
                log.write_text('')
                subprocess.run(['/usr/bin/bash', str(SCRIPT), mode], cwd=root, env={**env, 'CAPTURE_SHELL': 'true'}, check=True, timeout=10)
                # Its sound and its notice are the shell's: nothing else may be heard or seen.
                self.assertEqual([json.loads(line) for line in log.read_text().splitlines()], [['qs', 'ipc', 'call', 'screenshot', *asked]])

    def test_without_the_shell_each_capture_suppresses_the_generic_chime_and_plays_one_own_cue(self):
        root, log, env = self.desk()
        for language in ('es', 'en_GB'):
            for mode in ('screenshot', 'fullScreenshot', 'saveScreenshot', 'editScreenshot',
                         'ocrScreenshot', 'esOcrScreenshot', 'korOcrScreenshot'):
                with self.subTest(language=language, mode=mode):
                    log.write_text('')
                    result = subprocess.run(['/usr/bin/bash', str(SCRIPT), mode],
                                            cwd=root, env={**env, 'TEST_LANGUAGE': language},
                                            text=True, capture_output=True, timeout=10)
                    self.assertEqual(result.returncode, 0, result.stderr)
                    calls = [json.loads(line) for line in log.read_text().splitlines()]
                    notices = [call for call in calls if call[0] == 'notify-send']
                    cues = [call for call in calls if call[0] == 'paplay']
                    self.assertEqual(len(notices), 1)
                    self.assertIn('--hint=boolean:suppress-sound:true', notices[0])
                    self.assertTrue(any(arg.startswith(language + ':') for arg in notices[0]))
                    self.assertEqual(len(cues), 1)
                    self.assertTrue(cues[0][-1].endswith('Screen_Capture.aif' if 'Ocr' in mode or mode == 'ocrScreenshot' else 'Grab.aif'))
                    # The region notification deliberately keeps its temporary preview.
                    preview = next((arg for arg in notices[0] if arg.startswith('/tmp/screenshot_')), None)
                    if preview:
                        Path(preview).unlink(missing_ok=True)


if __name__ == '__main__':
    unittest.main()
