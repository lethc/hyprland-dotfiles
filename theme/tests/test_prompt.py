"""Kali prompt colour policy and Zsh integration without changing user state."""
import importlib.util
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
spec = importlib.util.spec_from_file_location('prompt_colours', ROOT / 'theme/prompt-colors.py')
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)


class PromptTests(unittest.TestCase):
    def test_original_uses_kali_colours_in_both_modes(self):
        for mode in ('dark', 'light'):
            self.assertEqual(module.colours({'mode': mode}, {'archLogoMode': 'original'}),
                             ['#81b3b2', '#2f8bfe', '#ffffff', '#5f87af', '#ff0000'])

    def test_theme_colours_are_readable_in_light_and_dark(self):
        for bg, text in [('#16171a', '#eeeeee'), ('#ffffff', '#16171a')]:
            palette = {'colors': {'background': bg, 'text': text, 'accent': '#024cca', 'muted': bg}}
            frame, accent, actual_text, git, error = module.colours(palette, {})
            self.assertEqual(actual_text, '#ffffff')
            for fg in (accent, git, error):
                a, b = sorted([module.luminance(fg), module.luminance(bg)])
                self.assertGreaterEqual((b+.05)/(a+.05), 4.5)
            self.assertNotEqual(frame, bg)

    def test_untrusted_colour_strings_are_never_emitted(self):
        result = module.colours({'colors': {'accent': '$(touch /tmp/bad)', 'red': '%F{red}', 'text': 'invalid'}}, {})
        for value in result:
            self.assertRegex(value, r'^#[0-9a-fA-F]{6}$')

    @unittest.skipUnless(shutil.which('zsh'), 'Zsh unavailable')
    def test_live_preferences_palette_cache_git_and_hook_preservation(self):
        with tempfile.TemporaryDirectory() as directory:
            base = Path(directory);config = base / 'config';state = base / 'state'
            config.mkdir();(config / 'hypr').symlink_to(ROOT)
            prefs = config / 'quickshell/state/appearance.json';prefs.parent.mkdir(parents=True)
            prefs.write_text('{"archLogoMode":"theme"}')
            palette = state / 'hypr-theme/current.json';palette.parent.mkdir(parents=True)
            palette.write_text(json.dumps({'colors': {'background': '#16171a', 'text': '#eeeeee', 'accent': '#abcdef'}}))
            env = {**os.environ, 'XDG_CONFIG_HOME': str(config), 'XDG_STATE_HOME': str(state)}
            script = '''
precmd_functions=(existing_hook)
existing_hook(){ :; }
source "$1"
print -r -- "theme=$_hypr_kali_accent"
# Replace atomically within the same second; mtime alone is insufficient.
print -r -- '{"archLogoMode":"original"}' > "$2.new"
mv "$2.new" "$2"
_hypr_kali_precmd
print -r -- "original=$_hypr_kali_accent/$_hypr_kali_frame/$_hypr_kali_path_style"
source "$1"
print -r -- "hooks=${(j:,:)precmd_functions}"
print -P -- "$PROMPT"
'''
            result = subprocess.run(['zsh', '-dfc', script, 'test', str(ROOT / 'dots/zsh/kali-prompt.zsh'), str(prefs)], cwd=ROOT, env=env, text=True, capture_output=True, check=True)
            self.assertIn('theme=#abcdef', result.stdout)
            self.assertIn('original=#2f8bfe/#81b3b2/%F{#ffffff}', result.stdout)
            self.assertIn('hooks=existing_hook,_hypr_kali_precmd', result.stdout)
            self.assertIn('┌──(', result.stdout)
            self.assertNotIn('', result.stdout)
            self.assertIn('@', result.stdout)
            self.assertIn('\x1b[38;2;255;255;255m', result.stdout)
            self.assertIn('└─', result.stdout)
            self.assertNotIn('powerlevel', result.stdout.lower())

    @unittest.skipUnless(shutil.which('zsh') and shutil.which('lsd'), 'Zsh/lsd unavailable')
    def test_directory_colours_preserve_other_rules_and_reach_lsd(self):
        env = {**os.environ, 'TERM': 'xterm-256color', 'COLORTERM': 'truecolor'}
        env.pop('NO_COLOR', None)
        script = '''source "$1"
LS_COLORS='ex=01;32:di=01;34:*.zip=01;31:ln=01;36:ow=34;42'
_hypr_kali_accent='#abcdef'
_hypr_kali_directory_colours
print -r -- "$LS_COLORS"
lsd --color=always --icon=always -d config
_hypr_kali_accent='#2f8bfe'
_hypr_kali_directory_colours
print -r -- "$LS_COLORS"
'''
        result = subprocess.run(['zsh', '-dfc', script, 'test', str(ROOT / 'dots/zsh/kali-prompt.zsh')], env=env, cwd=ROOT, text=True, capture_output=True, check=True)
        lines = result.stdout.splitlines()
        for value in ('ex=01;32', '*.zip=01;31', 'ln=01;36', 'ow=34;42'):
            self.assertIn(value, lines[0])
        self.assertIn('di=01;38;2;171;205;239', lines[0])
        self.assertEqual(lines[0].count('di='), 1)
        self.assertIn('\x1b[38;2;171;205;239m', lines[1])
        self.assertIn('di=01;38;2;47;139;254', lines[2])

    @unittest.skipUnless(shutil.which('zsh'), 'Zsh unavailable')
    def test_interactive_error_status_survives_existing_precmd(self):
        commands = 'precmd(){ :; }\nsource "$PROMPT_TEST_THEME"\nfalse\nexit\n'
        env = {**os.environ, 'PROMPT_TEST_THEME': str(ROOT / 'dots/zsh/kali-prompt.zsh'), 'TERM': 'xterm-256color'}
        result = subprocess.run(['zsh', '-dfi'], input=commands, env=env, text=True, capture_output=True, timeout=10)
        self.assertIn('×1', result.stderr)


if __name__ == '__main__':
    unittest.main()
