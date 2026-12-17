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
            self.assertEqual(actual_text, '#ffffff' if bg == '#16171a' else '#16171a')
            self.assertGreaterEqual(module.contrast(actual_text, bg), 4.5)
            for fg in (accent, git, error):
                a, b = sorted([module.luminance(fg), module.luminance(bg)])
                self.assertGreaterEqual((b+.05)/(a+.05), 4.5)
            self.assertNotEqual(frame, bg)

    def test_the_path_is_readable_in_every_palette_with_or_without_the_original_blue(self):
        for file in sorted((ROOT / 'theme/palettes').glob('*.json')):
            palette = json.loads(file.read_text())
            bg = palette['colors']['background']
            for preferences in ({}, {'archLogoMode': 'theme'}, {'archLogoMode': 'original'}):
                path = module.colours(palette, preferences)[2]
                self.assertGreaterEqual(module.contrast(path, bg), 4.5, (file.name, preferences, path))
                if palette['mode'] == 'dark':
                    self.assertEqual(path, '#ffffff', file.name)
                else:
                    self.assertEqual(path, palette['colors']['text'], file.name)

    def test_the_original_blue_keeps_kali_colours_and_only_the_path_follows_a_light_palette(self):
        palette = {'colors': {'background': '#f2f3f5', 'text': '#1c242c'}}
        self.assertEqual(module.colours(palette, {'archLogoMode': 'original'}),
                         ['#81b3b2', '#2f8bfe', '#1c242c', '#5f87af', '#ff0000'])

    def test_a_light_palette_whose_text_does_not_read_falls_back_to_black(self):
        palette = {'colors': {'background': '#ffffff', 'text': '#eeeeee'}}
        self.assertEqual(module.colours(palette, {})[2], '#000000')
        # A mid-tone background takes whichever of white and black reads on it.
        for bg in ('#808080', '#767676', '#6e6e6e', '#8c8c8c', '#707070', '#909090'):
            self.assertGreaterEqual(module.contrast(module.path_colour(bg, '#777777'), bg), 4.5, bg)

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

    @unittest.skipUnless(shutil.which('zsh'), 'Zsh unavailable')
    def test_a_light_palette_draws_the_path_in_its_text_colour_and_a_dark_one_in_white(self):
        with tempfile.TemporaryDirectory() as directory:
            base = Path(directory);config = base / 'config';state = base / 'state'
            config.mkdir();(config / 'hypr').symlink_to(ROOT)
            palette = state / 'hypr-theme/current.json';palette.parent.mkdir(parents=True)
            env = {**os.environ, 'XDG_CONFIG_HOME': str(config), 'XDG_STATE_HOME': str(state)}
            shown = {}
            for name, bg, text in (('light', '#f2f3f5', '#1c242c'), ('dark', '#16171a', '#eeeeee')):
                palette.write_text(json.dumps({'colors': {'background': bg, 'text': text, 'accent': '#ba4b27'}}))
                script = 'source "$1"\n_hypr_kali_precmd\nprint -r -- "style=$_hypr_kali_path_style"\nprint -P -- "$PROMPT"'
                result = subprocess.run(['zsh', '-dfc', script, 'test', str(ROOT / 'dots/zsh/kali-prompt.zsh')],
                                        cwd=ROOT, env=env, text=True, capture_output=True, check=True)
                shown[name] = result.stdout
            self.assertIn('style=%F{#1c242c}', shown['light'])
            self.assertIn('\x1b[38;2;28;36;44m', shown['light'])
            self.assertNotIn('\x1b[38;2;255;255;255m', shown['light'])
            self.assertIn('style=%F{#ffffff}', shown['dark'])
            self.assertIn('\x1b[38;2;255;255;255m', shown['dark'])

    @unittest.skipUnless(shutil.which('zsh'), 'Zsh unavailable')
    def test_a_shell_that_is_already_open_notices_a_new_colour_helper(self):
        with tempfile.TemporaryDirectory() as directory:
            base = Path(directory);config = base / 'config';state = base / 'state'
            helper = config / 'hypr/theme/prompt-colors.py';helper.parent.mkdir(parents=True)
            shutil.copy(ROOT / 'theme/prompt-colors.py', helper)
            palette = state / 'hypr-theme/current.json';palette.parent.mkdir(parents=True)
            palette.write_text(json.dumps({'colors': {'background': '#f2f3f5', 'text': '#1c242c'}}))
            newer = base / 'newer.py'
            newer.write_text("print('#111111\\n#222222\\n#333333\\n#444444\\n#555555')\n")
            env = {**os.environ, 'XDG_CONFIG_HOME': str(config), 'XDG_STATE_HOME': str(state)}
            script = '''source "$1"
_hypr_kali_precmd
print -r -- "before=$_hypr_kali_path_style"
_hypr_kali_precmd
print -r -- "same=$_hypr_kali_path_style"
mv "$2" "$3"
_hypr_kali_precmd
print -r -- "after=$_hypr_kali_path_style"
'''
            result = subprocess.run(['zsh', '-dfc', script, 'test', str(ROOT / 'dots/zsh/kali-prompt.zsh'), str(newer), str(helper)],
                                    cwd=ROOT, env=env, text=True, capture_output=True, check=True)
            self.assertIn('before=%F{#1c242c}', result.stdout)
            self.assertIn('same=%F{#1c242c}', result.stdout)
            self.assertIn('after=%F{#333333}', result.stdout)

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
