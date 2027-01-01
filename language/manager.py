#!/usr/bin/env python3
"""User-scoped desktop language preference; never restarts applications."""
from __future__ import annotations
import argparse
import configparser
import fcntl
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import shlex

sys.path.insert(0, str(Path(__file__).resolve().parent))
from ui_strings import ROFI_VARIABLES, LOCK_VARIABLES, text as ui_text

LANGUAGES = {
    'es': {'name': 'Español', 'locale': 'es_ES.UTF-8', 'language': 'es_ES:es:en_GB:en', 'tag': 'es-ES'},
    'en_GB': {'name': 'English (United Kingdom)', 'locale': 'en_GB.UTF-8', 'language': 'en_GB:en', 'tag': 'en-GB'},
}
TERMINAL_MODES = ('interface', 'original')
BEGIN = '// BEGIN hypr-language (managed)'
END = '// END hypr-language (managed)'


def read(path: Path) -> str:
    if path.is_symlink() and not path.exists():
        raise ValueError(f'Broken preference symlink: {path}')
    return path.read_text() if path.exists() else ''


def atomic_write(path: Path, text: str):
    if path.is_symlink():
        path = path.resolve(strict=True)
    path.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(mode='w', dir=path.parent, delete=False) as stream:
        pending = Path(stream.name)
        try:
            stream.write(text)
            stream.flush()
            os.fsync(stream.fileno())
        except BaseException:
            pending.unlink(missing_ok=True)
            raise
    try:
        if path.exists():
            pending.chmod(path.stat().st_mode & 0o777)
        os.replace(pending, path)
    finally:
        pending.unlink(missing_ok=True)


def ini_update(text: str, section: str, key: str, value: str) -> str:
    """Keep unrelated keys, comments, and KDE section syntax intact."""
    pattern = re.compile(r'(?m)^\[' + re.escape(section) + r'\][ \t]*$')
    match = pattern.search(text)
    if not match:
        return text.rstrip() + f'\n\n[{section}]\n{key}={value}\n'
    following = re.search(r'(?m)^\[', text[match.end():])
    end = match.end() + following.start() if following else len(text)
    body = text[match.end():end]
    key_pattern = re.compile(r'(?m)^' + re.escape(key) + r'\s*=.*$')
    if key_pattern.search(body):
        body = key_pattern.sub(f'{key}={value}', body)
    else:
        body = body.rstrip() + f'\n{key}={value}\n'
    return text[:match.end()] + body + text[end:]


def browser_preferences(text: str, tag: str) -> str:
    managed = f'{BEGIN}\nuser_pref("intl.locale.requested", {json.dumps(tag)});\n{END}\n'
    if BEGIN in text:
        if END not in text:
            raise ValueError('Incomplete managed browser preference block')
        return re.sub(re.escape(BEGIN) + r'.*?' + re.escape(END) + r'\n?', lambda _: managed, text, flags=re.S)
    return text.rstrip() + '\n\n' + managed


def vscode_preferences(text: str, code: str) -> str:
    """VS Code argv.json supports comments. Keep them and all unrelated values."""
    value = 'es' if code == 'es' else 'en'
    token = re.compile(r'"(?:[^"\\]|\\.)*"|//[^\n]*|/\*.*?\*/', re.S)
    clean = token.sub(lambda m: m[0] if m[0].startswith('"') else re.sub(r'[^\n]', ' ', m[0]), text)
    data = json.loads(re.sub(r',\s*([}\]])', r'\1', clean))
    if not isinstance(data, dict):
        raise ValueError('VS Code argv.json must be an object')
    if 'locale' in data:
        # Only the top-level runtime locale is expected in this flat argv file.
        match = re.search(r'("locale"\s*:\s*)"(?:[^"\\]|\\.)*"', clean)
        if not match:
            raise ValueError('Invalid VS Code locale preference')
        return text[:match.start()] + match[1] + json.dumps(value) + text[match.end():]
    opening = clean.find('{')
    return text[:opening+1] + '\n    "locale": ' + json.dumps(value) + (',' if data else '') + text[opening+1:]



def hyprlock_preferences(source: str, include: Path) -> str:
    """Replace presentation strings only. Never touch PAM, fingerprint or grace policy."""
    # `~` keeps the shared hyprlock.conf valid for every user.
    if include.is_relative_to(Path.home()):
        include = '~/' + str(include.relative_to(Path.home()))
    prefix = '# BEGIN hypr-language\nsource = ' + str(include) + '\n# END hypr-language\n'
    source = re.sub(r'(?ms)^# BEGIN hypr-language\n.*?^# END hypr-language\n?', '', source)
    replacements = {
        'placeholder_text': '$HYPR_LANG_LOCK_PASSWORD', 'fail_text': '$HYPR_LANG_LOCK_DENIED',
        'ready_message': '$HYPR_LANG_LOCK_FINGERPRINT_READY', 'present_message': '$HYPR_LANG_LOCK_FINGERPRINT_PRESENT',
    }
    for key, value in replacements.items():
        source = re.sub(r'(?m)^([ \t]*' + key + r'[ \t]*=)[^\n]*$', lambda m: m[1] + ' ' + value, source)
    source = re.sub(r'(?m)^([ \t]*text[ \t]*=)[ \t]*cmd\[update:60000\] date \+[^\n]*$',
                    lambda m: m[1] + ' $HYPR_LANG_LOCK_DATE', source)
    return prefix + source.lstrip('\n')


class Manager:
    def __init__(self, home=None, config=None, state=None, runtime=True):
        self.home = Path(home or Path.home())
        self.config = Path(config or os.environ.get('XDG_CONFIG_HOME', self.home / '.config'))
        self.state = Path(state or Path(os.environ.get('XDG_STATE_HOME', self.home / '.local/state')) / 'hypr-language')
        self.runtime = runtime

    def environment(self, code):
        profile = LANGUAGES[code]
        return {'LANG': profile['locale'], 'LC_MESSAGES': profile['locale'], 'LANGUAGE': profile['language'], 'LC_ALL': '',
                **{key: json.dumps(ui_text(message, code), ensure_ascii=False) for key, message in ROFI_VARIABLES.items()}}

    def saved_state(self):
        path = self.state / 'current.json'
        saved = json.loads(path.read_text()) if path.exists() else {}
        if not isinstance(saved, dict):
            raise ValueError('Invalid language state')
        return saved

    def terminal_mode(self, saved):
        value = saved.get('terminalMode', 'interface')
        return value if value in TERMINAL_MODES else 'interface'

    def terminal_environment(self, code, mode):
        env = self.environment(code)
        if mode == 'original':
            # Source-language messages, also for programs that inspect only LANG.
            # Keep Unicode support and any explicit regional LC_* overrides.
            env.update(LANG='C.UTF-8', LC_MESSAGES='C', LANGUAGE='C')
        return env

    def terminal_shell_environment(self, code, mode):
        return self.shell_environment(self.terminal_environment(code, mode)).replace(
            'export LC_ALL=""\n', 'unset LC_ALL\n')

    def set_terminal(self, mode):
        if mode not in TERMINAL_MODES:
            raise ValueError('Unsupported terminal language mode')
        self.state.mkdir(parents=True, exist_ok=True)
        with (self.state / '.lock').open('w') as lock:
            fcntl.flock(lock, fcntl.LOCK_EX)
            saved = self.saved_state()
            code = self.snapshot()['code']
            result = {**saved, 'code': code, 'terminalMode': mode,
                      'terminalEnvironment': self.terminal_environment(code, mode)}
            # Only the shell override and preference change. Never rewrite GUI
            # app preferences or the session/systemd/D-Bus environment here.
            self.write_files({
                self.state / 'terminal-environment.sh': self.terminal_shell_environment(code, mode),
                self.state / 'current.json': json.dumps(result, ensure_ascii=False, indent=2) + '\n',
            })
        return self.snapshot()

    def shell_environment(self, env):
        return '# Managed by hypr-language\n' + ''.join(
            f'export {key}=' + (shlex.quote(value) if key.startswith('HYPR_LANG_') else f'"{value}"') + '\n'
            for key, value in env.items())

    def data_environment(self, env):
        return '# Managed by hypr-language; literal data, not shell code.\n' + ''.join(f'{key}={value}\n' for key, value in env.items())

    def ui_files(self, code):
        generated = self.state / 'generated'
        lock = '# Generated by hypr-language; colours are managed separately.\n'
        lock += ''.join(f'${key} = {ui_text(message, code)}\n' for key, message in LOCK_VARIABLES.items())
        helper = Path(__file__).resolve().with_name('text.py')
        lock += '$HYPR_LANG_LOCK_DATE = cmd[update:60000] python3 ' + shlex.quote(str(helper)) + ' lock.date\n'
        target = self.config / 'hypr/hyprlock.conf'
        source = read(target)
        if not source:
            template = Path(__file__).resolve().parent / 'templates/hyprlock.conf.in'
            source = template.read_text().replace('@THEME_INCLUDE@', str(self.state.parent / 'hypr-theme/generated/hyprlock.conf'))
        return {generated / 'hyprlock.conf': lock, target: hyprlock_preferences(source, generated / 'hyprlock.conf')}

    def render(self):
        # Bootstrap presentation includes without selecting a different language,
        # restarting processes, or changing browser/editor preferences.
        self.state.mkdir(parents=True, exist_ok=True)
        with (self.state / '.lock').open('w') as lock:
            fcntl.flock(lock, fcntl.LOCK_EX)
            snapshot = self.snapshot()
            code = snapshot['code']
            files = self.ui_files(code)
            env = self.environment(code)
            files[self.state / 'terminal-environment.sh'] = self.terminal_shell_environment(code, snapshot['terminalMode'])
            files[self.state / 'environment.sh'] = self.shell_environment(env)
            files[self.state / 'environment.conf'] = self.data_environment(env)
            self.write_files(files)
        return snapshot

    def write_files(self, files):
        old = {}
        try:
            for path, content in files.items():
                old[path] = path.read_bytes() if path.exists() else None
                if old[path] is not None and old[path].decode() != content:
                    backup = self.state / 'backups' / str(path).lstrip('/')
                    if not backup.exists(): atomic_write(backup, old[path].decode())
                atomic_write(path, content)
        except BaseException:
            for path, previous in old.items():
                if previous is None: path.unlink(missing_ok=True)
                else: atomic_write(path, previous.decode())
            raise

    def installed_locales(self):
        result = subprocess.run(['locale', '-a'], capture_output=True, text=True, timeout=3, check=True)
        return {re.sub(r'[-.]', '', line).lower() for line in result.stdout.splitlines()}

    def snapshot(self):
        saved = self.saved_state()
        path = self.state / 'current.json'
        terminal_mode = self.terminal_mode(saved)
        code = saved.get('code')
        if code not in LANGUAGES:
            # Existing desktop preference takes priority over a shell's LANG.
            setting = read(self.config / 'locale.conf') or read(Path('/etc/locale.conf'))
            code = 'en_GB' if re.search(r'^LANG=.*en_GB', setting, re.M) else 'es'
        available = self.installed_locales()
        firefox_missing = [tag for tag in ('es-ES', 'en-GB')
                           if shutil.which('firefox') and not Path(f'/usr/lib/firefox/browser/extensions/langpack-{tag}@firefox.mozilla.org.xpi').exists()]
        extensions = self.home / '.vscode/extensions'
        code_spanish = (self.home / '.vscode/argv.json').exists() and not any(p.name.lower().startswith('ms-ceintl.vscode-language-pack-es-') for p in extensions.glob('*'))
        return {**saved, 'code': code, **LANGUAGES[code], 'configured': path.exists(),
                'missingFirefoxTranslations': firefox_missing, 'needsCodeSpanish': code_spanish,
                'environment': self.environment(code),
                'terminalMode': terminal_mode, 'terminalEnvironment': self.terminal_environment(code, terminal_mode),
                'available': [{**data, 'code': key, 'available': re.sub(r'[-.]', '', data['locale']).lower() in available}
                              for key, data in LANGUAGES.items()]}

    def profiles(self):
        # Only explicit Mozilla profiles. Never traverse arbitrary cache trees.
        roots = [self.home / '.mozilla/firefox', self.config / 'mozilla/firefox', self.config / 'zen', self.home / '.zen']
        seen = set()
        for root in roots:
            if not (root / 'profiles.ini').exists():
                continue
            parser = configparser.RawConfigParser()
            parser.read(root / 'profiles.ini')
            for section in parser.sections():
                if not section.startswith('Profile') or not parser.has_option(section, 'Path'):
                    continue
                value = Path(parser.get(section, 'Path'))
                path = root / value if parser.get(section, 'IsRelative', fallback='1') == '1' else value
                if path.is_dir() and path.resolve() not in seen:
                    seen.add(path.resolve())
                    yield path

    def set(self, code):
        if code not in LANGUAGES:
            raise ValueError('Unsupported language')
        self.state.mkdir(parents=True, exist_ok=True)
        with (self.state / '.lock').open('w') as lock:
            fcntl.flock(lock, fcntl.LOCK_EX)
            return self._set(code)

    def _set(self, code):
        saved = self.saved_state()
        terminal_mode = self.terminal_mode(saved)
        profile = LANGUAGES[code]
        if re.sub(r'[-.]', '', profile['locale']).lower() not in self.installed_locales():
            raise ValueError(f"Locale {profile['locale']} is not generated. Enable it in /etc/locale.gen and run locale-gen.")
        env = self.environment(code)
        shell = self.shell_environment(env)
        environment = '# Managed by hypr-language\n' + ''.join(f'{key}={json.dumps(value, ensure_ascii=False)}\n' for key, value in env.items())
        files = {**self.ui_files(code), self.state / 'environment.sh': shell,
                 self.state / 'terminal-environment.sh': self.terminal_shell_environment(code, terminal_mode),
                 self.state / 'environment.conf': self.data_environment(env),
                 self.config / 'environment.d/90-hypr-language.conf': environment}
        locale_file = self.config / 'locale.conf'
        text = read(locale_file)
        for key in ('LANG', 'LC_MESSAGES', 'LANGUAGE', 'LC_ALL'):
            text = re.sub(r'(?m)^' + key + r'=.*\n?', '', text)
        files[locale_file] = text.rstrip() + '\n' + ''.join(f'{k}={env[k]}\n' for k in ('LANG', 'LC_MESSAGES', 'LANGUAGE'))
        kde = self.config / 'plasma-localerc'
        files[kde] = ini_update(ini_update(read(kde), 'Formats', 'LANG', profile['locale']), 'Translations', 'LANGUAGE', profile['language'])
        kdeglobals = self.config / 'kdeglobals'
        files[kdeglobals] = ini_update(read(kdeglobals), 'Locale', 'Language', profile['language'])
        for target in (self.home / '.vscode/argv.json', self.config / 'Code/argv.json', self.config / 'VSCodium/argv.json'):
            if target.is_file():
                files[target] = vscode_preferences(read(target), code)
        browsers = []
        for path in self.profiles():
            target = path / 'user.js'
            files[target] = browser_preferences(read(target), profile['tag'])
            browsers.append(str(path))
        # Keep a durable original backup; never replace it on later switches.
        old = {}
        try:
            for path, content in files.items():
                old[path] = path.read_bytes() if path.exists() else None
                if old[path] is not None and old[path].decode() != content:
                    backup = self.state / 'backups' / str(path).lstrip('/')
                    if not backup.exists():
                        atomic_write(backup, old[path].decode())
                atomic_write(path, content)
            result = {**saved, **profile, 'code': code, 'configured': True, 'environment': env,
                      'terminalMode': terminal_mode, 'terminalEnvironment': self.terminal_environment(code, terminal_mode),
                      'restartRequired': True, 'browserProfiles': len(browsers), 'warnings': []}
            if self.runtime:
                commands = [
                    ['systemctl', '--user', 'set-environment', *[f'{k}={v}' for k, v in env.items()]],
                    ['dbus-update-activation-environment', '--systemd', *[f'{k}={v}' for k, v in env.items()]],
                ]
                if os.environ.get('HYPRLAND_INSTANCE_SIGNATURE'):
                    commands.append(['hyprctl', 'eval', 'package.loaded["config.language"] = nil; require("config.language").apply()'])
                for command in commands:
                    try:
                        response = subprocess.run(command, capture_output=True, text=True, timeout=4)
                        if response.returncode:
                            result['warnings'].append(f'{command[0]}: {(response.stderr or response.stdout).strip()[:180]}')
                    except (OSError, subprocess.TimeoutExpired) as error:
                        result['warnings'].append(f'{command[0]}: {error}')
            # Publish only after durable preference files are complete.
            atomic_write(self.state / 'current.json', json.dumps(result, ensure_ascii=False, indent=2) + '\n')
        except BaseException:
            for path, previous in old.items():
                if previous is None:
                    path.unlink(missing_ok=True)
                else:
                    atomic_write(path, previous.decode())
            raise
        return {**self.snapshot(), **result}


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('action', choices=['status', 'set', 'render', 'terminal'])
    parser.add_argument('value', nargs='?')
    args = parser.parse_args()
    try:
        manager = Manager()
        if args.action in ('set', 'terminal') and not args.value:
            parser.error(args.action + ' requires a language code or terminal mode')
        if args.action == 'set':
            result = manager.set(args.value)
        elif args.action == 'terminal':
            result = manager.set_terminal(args.value)
        else:
            result = manager.render() if args.action == 'render' else manager.snapshot()
        print(json.dumps(result, ensure_ascii=False))
    except (OSError, ValueError, configparser.Error, subprocess.SubprocessError) as error:
        print(json.dumps({'error': str(error)}, ensure_ascii=False))
        return 1
    return 0


if __name__ == '__main__':
    sys.exit(main())
