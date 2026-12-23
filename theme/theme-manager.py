#!/usr/bin/env python3
"""Shared desktop palettes. Configuration is data; switching never sed-edits it."""
from __future__ import annotations

import argparse
import contextlib
from datetime import datetime
import fcntl
import json
import os
from pathlib import Path
import re
import shutil
import signal
import subprocess
import sys
import tempfile
import time

ROLES = ('background surface surfaceAlt selection border activeBorder inactiveBorder '
         'text muted accent accentHover onAccent red orange yellow green cyan blue purple').split()
DEFAULTS = {'automatic': True, 'dayTheme': 'rose-dawn', 'nightTheme': 'rose-midnight',
            'dayStart': '07:00', 'nightStart': '17:00', 'intervalSeconds': 60, 'adaptive': False}
# How often the scheduler looks for a new wallpaper while the palette adapts to it.
ADAPTIVE_INTERVAL = 4
ALIASES = {'dark': 'rose-midnight', 'light': 'rose-dawn'}


def read_json(path, fallback=None):
    try:
        return json.loads(path.read_text())
    except FileNotFoundError:
        return fallback


def atomic_write(path, text, replace_symlink=False):
    path.parent.mkdir(parents=True, exist_ok=True)
    # Leave untouched outputs untouched: consumers only reload real changes.
    if path.exists() and not (replace_symlink and path.is_symlink()) and path.read_text() == text:
        return
    fd, tmp = tempfile.mkstemp(prefix='.' + path.name, dir=path.parent)
    try:
        with os.fdopen(fd, 'w') as stream:
            stream.write(text)
            stream.flush()
            os.fsync(stream.fileno())
        os.chmod(tmp, 0o600)
        os.replace(tmp, path)
    finally:
        if os.path.exists(tmp):
            os.unlink(tmp)


def json_write(path, data):
    atomic_write(path, json.dumps(data, ensure_ascii=False, indent=2) + '\n')


def minutes(value):
    if not isinstance(value, str) or not re.fullmatch(r'(?:[01]\d|2[0-3]):[0-5]\d', value):
        raise ValueError('Times must be HH:MM in 24-hour format')
    hour, minute = map(int, value.split(':'))
    return hour * 60 + minute


def scheduled_theme(settings, now=None):
    now = now or datetime.now().astimezone()
    current = now.hour * 60 + now.minute
    day, night = minutes(settings['dayStart']), minutes(settings['nightStart'])
    if day == night:
        raise ValueError('Day and night start times must differ')
    is_day = day <= current < night if day < night else current >= day or current < night
    return settings['dayTheme'] if is_day else settings['nightTheme']


class Manager:
    def __init__(self, config_dir, state_dir, no_runtime=False):
        self.config = Path(config_dir).expanduser()
        self.state = Path(state_dir).expanduser()
        self.no_runtime = no_runtime
        self.reload_profiles()

    def reload_profiles(self):
        profiles = {}
        for path in sorted((self.config / 'palettes').glob('*.json')):
            profile = read_json(path)
            theme_id = profile.get('id', '')
            if not re.fullmatch(r'[a-z0-9][a-z0-9_-]*', theme_id) or theme_id != path.stem:
                raise ValueError(f'Invalid palette ID in {path}')
            if not isinstance(profile.get('name'), str) or not profile['name'].strip():
                raise ValueError(f'Palette {theme_id} needs a name')
            if profile.get('mode') not in ('dark', 'light'):
                raise ValueError(f'Palette {theme_id} needs mode dark or light')
            colors = profile.get('colors', {})
            for role in ROLES:
                if not re.fullmatch(r'#[0-9a-fA-F]{6}', str(colors.get(role, ''))):
                    raise ValueError(f'Invalid/missing color {role} in palette {theme_id}')
            profile['colors'] = {key: value.lower() for key, value in colors.items()}
            profiles[theme_id] = profile
        if not profiles:
            raise ValueError(f'No palettes in {self.config / "palettes"}')
        self.profiles = profiles

    @contextlib.contextmanager
    def lock(self, name='switch.lock', blocking=True):
        self.state.mkdir(parents=True, exist_ok=True)
        with (self.state / name).open('a') as lock:
            flags = fcntl.LOCK_EX | (0 if blocking else fcntl.LOCK_NB)
            fcntl.flock(lock, flags)
            yield

    def settings(self):
        settings = DEFAULTS | (read_json(self.config / 'settings.json', {}) or {})
        settings.update(read_json(self.state / 'settings.json', {}) or {})
        if type(settings['automatic']) is not bool:
            raise ValueError('automatic must be true or false')
        if type(settings['adaptive']) is not bool:
            raise ValueError('adaptive must be true or false')
        for key in ('dayTheme', 'nightTheme'):
            settings[key] = self.resolve(settings[key])
        minutes(settings['dayStart']); minutes(settings['nightStart'])
        scheduled_theme(settings)
        if not isinstance(settings['intervalSeconds'], int) or not 5 <= settings['intervalSeconds'] <= 3600:
            raise ValueError('intervalSeconds must be between 5 and 3600')
        return settings

    def resolve(self, theme_id):
        theme_id = ALIASES.get(theme_id, theme_id)
        if theme_id not in self.profiles:
            raise ValueError(f'Unknown theme {theme_id!r}; choose: {", ".join(self.profiles)}')
        return theme_id

    def wallpaper(self):
        sys.path.insert(0, str(self.config))
        from wallpaper_palette import current_wallpaper
        return current_wallpaper()

    def adaptive_mode(self, settings, current):
        """Light or dark for the adaptive palette: the schedule's when it is on,
        else the mode in use when adaptation started."""
        if settings['automatic']:
            return self.profiles[scheduled_theme(settings)]['mode']
        if settings.get('adaptiveMode') in ('light', 'dark'):
            return settings['adaptiveMode']
        return self.profiles[current]['mode'] if current in self.profiles else 'dark'

    def adaptive_variant(self, settings, path):
        """The alternative chosen for this wallpaper; a new wallpaper starts automatic."""
        choice = settings.get('adaptiveVariant') or {}
        index = choice.get('index') if isinstance(choice, dict) and choice.get('source') == path else 0
        return index if isinstance(index, int) and index >= 0 else 0

    def adaptive_palette(self, mode=None, strict=True):
        """Write palettes/wallpaper.json from the wallpaper shown now.

        Unchanged wallpapers are not read again. Returns False when the
        wallpaper cannot be read and strict is off (a scheduler tick).
        """
        sys.path.insert(0, str(self.config))
        import wallpaper_palette
        path = self.wallpaper()
        if not path:
            if strict:
                raise ValueError('Could not read the wallpaper (is awww running?)')
            return False
        target = self.config / 'palettes' / f'{wallpaper_palette.ID}.json'
        stamp = os.stat(path).st_mtime_ns
        variant = self.adaptive_variant(self.settings(), path)
        previous = read_json(target, {}) or {}
        if (previous.get('source') == path and previous.get('sourceStamp') == stamp
                and previous.get('generator') == wallpaper_palette.GENERATOR and wallpaper_palette.ID in self.profiles
                and (mode is None or previous.get('mode') == mode) and previous.get('variant') == variant):
            return True
        self.busy_cursor().start()
        try:
            profile = wallpaper_palette.build(path, mode, variant) | {'sourceStamp': stamp}
        except (OSError, ValueError) as error:
            if strict:
                raise ValueError(f'Could not read the wallpaper colours: {error}')
            return False
        atomic_write(target, json.dumps(profile, ensure_ascii=False, indent=2) + '\n')
        self.reload_profiles()
        return True

    def available(self):
        return [{key: p[key] for key in ('id', 'name', 'mode')} for p in self.profiles.values()]

    def status(self):
        result = read_json(self.state / 'current.json')
        if result is None:
            result = dict(self.profiles[self.resolve('dark')])
        return result | self.settings() | {'available': self.available()}

    def desktop_icons(self, style, family=None, adaptive=None):
        """Choose a style's icon family and whether Nirvana's folders follow the accent.

        Stored per style in appearance.json; a family equal to the style's default is
        not stored. The icons are reapplied at once when the style is the active one.
        """
        sys.path.insert(0, str(self.config))
        from icon_runtime import STYLES, FAMILIES, installed, default_family
        if style not in STYLES:
            raise ValueError('Unknown desktop style')
        if family is not None and family not in FAMILIES:
            raise ValueError('Unknown icon family')
        if family is not None and not installed(family):
            raise ValueError(f'The {FAMILIES[family][0]} icons are not installed')
        path = self.config.parent / 'dots/quickshell/state/appearance.json'
        with self.lock():
            previous = read_json(path, {})
            if not isinstance(previous, dict):
                raise ValueError('Invalid appearance preferences')
            prefs = dict(previous)
            sets = dict(prefs.get('iconSets')) if isinstance(prefs.get('iconSets'), dict) else {}
            folders = dict(prefs.get('adaptiveFolders')) if isinstance(prefs.get('adaptiveFolders'), dict) else {}
            if family is not None:
                if family == default_family(style):
                    sets.pop(style, None)
                else:
                    sets[style] = family
            if adaptive is not None:
                folders[style] = adaptive
            prefs['version'] = 1
            for key, value in (('iconSets', sets), ('adaptiveFolders', folders)):
                if value:
                    prefs[key] = value
                else:
                    prefs.pop(key, None)
            json_write(path, prefs)
            if prefs.get('desktopStyle', 'current') != style:
                return self.status()
            try:
                current = self.status()
                return self.apply(current['id'], self.settings(), force=True)
            except (ValueError, OSError):
                json_write(path, previous)
                raise

    def outputs(self, profile):
        # Import only our local renderer, never code from palette JSON.
        sys.path.insert(0, str(self.config))
        from adapters import render, window_buttons
        output = render(profile)
        colors = profile['colors']
        output['colors.lua'] = 'return {\n  id = ' + json.dumps(profile['id']) + ',\n  mode = ' + json.dumps(profile['mode']) + ',\n' + ''.join(
            f'  {key} = {json.dumps(colors[key])},\n' for key in ROLES) + ''.join(
            f'  window{action.capitalize()} = {json.dumps(color)},\n'
            for action, color in window_buttons(colors, profile['mode'], profile['id']).items()) + '}\n'
        output['colors.env'] = '\n'.join(
            f"HYPR_THEME_{re.sub(r'(?<!^)([A-Z])', r'_\1', key).upper()}='{colors[key]}'"
            for key in ROLES) + '\n'
        return output

    def busy_cursor(self):
        """The pointer's busy animation, shown while palettes are generated and applied.

        One per manager, so the wallpaper colours and the application of the palette share it;
        `"busyCursor": false` in appearance.json (or a manager without runtime) turns it off.
        """
        sys.path.insert(0, str(self.config))
        from busy_cursor import BusyCursor
        if getattr(self, '_busy_cursor', None) is None:
            self._busy_cursor = BusyCursor(self.state)
        preferences = read_json(self.config.parent / 'dots/quickshell/state/appearance.json', {})
        self._busy_cursor.enabled = not self.no_runtime and preferences.get('busyCursor', True) is not False
        return self._busy_cursor

    def apply(self, theme_id, settings, force=False):
        busy = self.busy_cursor()
        try:
            return self._apply(theme_id, settings, force, busy)
        finally:
            busy.stop()

    def _apply(self, theme_id, settings, force, busy):
        theme_id = self.resolve(theme_id)
        sys.path.insert(0, str(self.config))
        from icon_runtime import (selected_theme, managed_theme, IconMaps, icon_fingerprint, family_for, default_family,
                                  adaptive_folders, available_families)
        preferences = read_json(self.config.parent / 'dots/quickshell/state/appearance.json', {})
        style = preferences.get('desktopStyle', 'current')
        current = read_json(self.state / 'current.json', {})
        family = family_for(style, preferences)
        follows = adaptive_folders(style, preferences)
        icon_theme = base_icons = selected_theme(style, self.profiles[theme_id]['mode'], family)
        icon_maps = IconMaps(self.state / 'icon-maps')
        # Nirvana's blue folders follow the accent through a generated theme that inherits from
        # the selected one; the style's "adaptiveFolders" preference keeps them as drawn.
        if not self.no_runtime and family == 'nirvana' and follows:
            from folder_tint import ensure
            icon_theme = ensure(icon_theme, self.profiles[theme_id]['colors']['accent'], current.get('iconTheme'),
                                before_write=busy.start, lookup=icon_maps.get)
        icons = {'iconTheme': icon_theme, 'iconFamily': family, 'iconDefault': default_family(style),
                 'adaptiveFolders': follows, 'iconFamilies': available_families()}
        profile = self.profiles[theme_id] | icons
        new = profile | settings | {'available': self.available(), 'version': 1}
        # Applying a palette takes a moment: show the busy pointer from here when the palette,
        # the settings or the icons differ from what is applied (a scheduler tick usually changes nothing).
        if force or not all(current.get(key) == value for key, value in new.items()):
            busy.start()
        outputs = self.outputs(profile)
        # The scheduler ticks every few seconds, so the last map is kept as it is for as long as the
        # theme and the folders that hold its icons look the same.
        icon_stamp = None
        if not managed_theme(icon_theme):
            outputs['icon-map.json'] = '{}\n'
        else:
            icon_stamp = {'theme': icon_theme, 'fingerprint': icon_fingerprint(icon_theme)}
            saved_map = self.state / 'generated' / 'icon-map.json'
            if not force and saved_map.is_file() and read_json(self.state / 'icon-map-stamp.json', {}) == icon_stamp:
                outputs['icon-map.json'] = saved_map.read_text()
            else:
                outputs['icon-map.json'] = json.dumps(icon_maps.get(icon_theme, base_icons), ensure_ascii=False) + '\n'

        def remember_icon_map():
            # Only once the map is on disk: a stamp without its map would keep a stale one.
            if icon_stamp and read_json(self.state / 'icon-map-stamp.json', {}) != icon_stamp:
                json_write(self.state / 'icon-map-stamp.json', icon_stamp)
        # KDE's read-only GTK3 colorreload module monitors this exact file. A
        # symlink is not monitored when its target changes, so this one live
        # palette output must be a regular file in the user GTK configuration.
        gtk_base = self.config.parent / 'dots/gtk/RoseMidnight'
        gtk3_live = gtk_base / 'config/gtk-3.0/colors.css'
        gtk3_managed = ((gtk_base / 'gtk-3.0/widgets.css').is_file()
                        and (gtk3_live.parent / 'gtk.css').is_file())
        gtk3_changed = gtk3_managed and (gtk3_live.is_symlink() or not gtk3_live.exists()
                          or gtk3_live.read_text() != outputs['gtk3-palette.css'])
        missing_or_changed = any(not (self.state / 'generated' / filename).exists()
                                 or (self.state / 'generated' / filename).read_text() != content
                                 for filename, content in outputs.items())
        previous_runtime = read_json(self.state / 'last-apply.json', {})
        runtime_failed = not self.no_runtime and bool(previous_runtime.get('warnings'))
        if not force and not missing_or_changed and not gtk3_changed and not runtime_failed and all(current.get(key) == value for key, value in new.items()):
            remember_icon_map()
            return current
        busy.start()
        for filename, content in outputs.items():
            target = Path(filename)
            if target.is_absolute() or '..' in target.parts:
                raise ValueError('Unsafe generated filename')
            atomic_write(self.state / 'generated' / target, content)
        remember_icon_map()
        if gtk3_managed:
            atomic_write(gtk3_live, outputs['gtk3-palette.css'], replace_symlink=True)
        json_write(self.state / 'settings.json', settings)
        # This is the commit notification for Quickshell and Canon.nvim.
        new['updatedAt'] = datetime.now().astimezone().isoformat(timespec='seconds')
        json_write(self.state / 'current.json', new)
        if not self.no_runtime:
            warnings, qt_scheme, gtk_theme = self.reload_apps(profile)
            json_write(self.state / 'last-apply.json', {'id': theme_id, 'warnings': warnings,
                                                     'updatedAt': new['updatedAt'], 'qtScheme': qt_scheme,
                                                     'gtkTheme': gtk_theme})
            for warning in warnings:
                print(warning, file=sys.stderr)
        return new

    def reload_apps(self, profile):
        warnings = []
        from gtk_runtime import isolate_kde_gtk, refresh_theme_name
        gtk_warnings = isolate_kde_gtk()
        warnings.extend(gtk_warnings)

        def run(command, report=False):
            if not shutil.which(command[0]):
                return
            try:
                result = subprocess.run(command, text=True, stdout=subprocess.PIPE,
                                        stderr=subprocess.PIPE, timeout=8)
                if report and result.returncode:
                    warnings.append(f'{command[0]}: {(result.stderr or result.stdout).strip()[:240]}')
            except subprocess.TimeoutExpired:
                warnings.append(f'{command[0]}: reload timed out')

        icon_theme = profile.get('iconTheme', 'SeviDDE-dark')
        run(['gsettings', 'set', 'org.gnome.desktop.interface', 'icon-theme', icon_theme], report=True)
        run(['kwriteconfig6', '--notify', '--file', 'kdeglobals', '--group', 'Icons', '--key', 'Theme', icon_theme], report=True)

        # config-only preserves monitor configuration; colors come from a stable include.
        if os.environ.get('HYPRLAND_INSTANCE_SIGNATURE'):
            run(['hyprctl', 'reload', 'config-only'], report=True)
        run(['gsettings', 'set', 'org.gnome.desktop.interface', 'color-scheme',
             'prefer-' + profile['mode']], report=True)
        previous = read_json(self.state / 'last-apply.json', {})
        gtk_theme, theme_warnings = refresh_theme_name(
            self.config.parent / 'dots/gtk/RoseMidnight', previous.get('gtkTheme'))
        warnings.extend(theme_warnings)
        # The native GTK color reload module consumes the regular palette first.
        # Gecko also needs a theme-name notification to discard its own cache.
        # Keep the same light/dark mode, and retain the new alias until the next
        # switch instead of briefly selecting an unrelated/default theme.
        time.sleep(0.2)
        run(['gsettings', 'set', 'org.gnome.desktop.interface', 'gtk-theme',
             gtk_theme], report=True)
        # Kitty's documented SIGUSR1 reload doesn't require enabling remote control.
        run(['pkill', '-USR1', '-u', str(os.getuid()), '-x', 'kitty'])
        # Foot's signals only select cached slots and cannot reload a custom palette, so the
        # colours are written to the open windows with the standard xterm colour sequences;
        # new windows read the generated config.
        try:
            from terminal_colors import push
            push((self.state / 'generated' / 'foot.ini').read_text(), profile['mode'])
        except (OSError, ImportError) as error:
            warnings.append(f'foot: could not update open terminals: {error}')
        run(['tmux', 'source-file', str(self.state / 'generated' / 'tmux.conf')])
        run(['herdr', 'server', 'reload-config'])
        qt_scheme = 'HyprDynamic-B' if previous.get('qtScheme') == 'HyprDynamic-A' else 'HyprDynamic-A'
        # gtkconfig removes/recreates GTK CSS on Qt palette changes. Applying a
        # Qt scheme is safe after that independent GTK writer has been unloaded.
        if not gtk_warnings:
            run(['plasma-apply-colorscheme', qt_scheme], report=True)
        run(['qdbus6', 'org.kde.KWin', '/KWin', 'reconfigure'])
        return warnings, qt_scheme, gtk_theme

    def change(self, command, value=None, force=False):
        try:
            return self._change(command, value, force)
        finally:
            self.busy_cursor().stop()

    def _change(self, command, value=None, force=False):
        with self.lock():
            # Discover edits and new presets without restarting the scheduler.
            self.reload_profiles()
            settings = self.settings()
            current = self.status()['id']
            settings_before = dict(settings)
            adaptive_id = 'wallpaper'
            if command == 'set' and value == adaptive_id:
                command, value = 'adaptive', 'on'
            if command == 'adaptive':
                turn_on = not settings['adaptive'] if value == 'toggle' else value == 'on'
                if turn_on:
                    if not settings['adaptive']:
                        # Keep the light or dark look in use; the schedule, if on, stays on.
                        settings['adaptiveRestore'] = {'id': current}
                        settings['adaptiveMode'] = self.profiles[current]['mode']
                    settings['adaptive'] = True
                    self.adaptive_palette(self.adaptive_mode(settings, current))
                    desired = adaptive_id
                else:
                    restore = settings.pop('adaptiveRestore', None) or {}
                    mode = self.adaptive_mode(settings, current)
                    settings['adaptive'] = False
                    settings.pop('adaptiveMode', None)
                    previous = restore.get('id')
                    if settings['automatic']:
                        desired = scheduled_theme(settings)
                    elif current != adaptive_id:
                        desired = current
                    elif previous in self.profiles and previous != adaptive_id and self.profiles[previous]['mode'] == mode:
                        desired = previous
                    else:
                        # The fixed palette of the same mode the schedule would use.
                        desired = settings['dayTheme' if mode == 'light' else 'nightTheme']
            elif command == 'variant':
                # One of the wallpaper colour alternatives (0 = automatic).
                path = self.wallpaper()
                if not path:
                    raise ValueError('Could not read the wallpaper (is awww running?)')
                if not settings['adaptive']:
                    settings['adaptiveRestore'] = {'id': current}
                    settings['adaptiveMode'] = self.profiles[current]['mode']
                    settings['adaptive'] = True
                settings['adaptiveVariant'] = {'source': path, 'index': int(value)}
                # adaptive_palette reads the choice from the saved settings.
                json_write(self.state / 'settings.json', settings)
                self.adaptive_palette(self.adaptive_mode(settings, current))
                desired = adaptive_id
            elif command == 'set':
                desired = self.resolve(value)
                settings.update(automatic=False, adaptive=False)
                settings.pop('adaptiveRestore', None)
                settings.pop('adaptiveMode', None)
            elif command == 'cycle':
                ids = [theme_id for theme_id in self.profiles if theme_id != adaptive_id]
                desired = ids[(ids.index(current) + 1) % len(ids)] if current in ids else ids[0]
                settings.update(automatic=False, adaptive=False)
                settings.pop('adaptiveRestore', None)
                settings.pop('adaptiveMode', None)
            elif command == 'mode':
                # Light/dark by hand: the schedule would undo it, so it stops.
                shown = self.profiles[current]['mode'] if current in self.profiles else 'dark'
                target = ('light' if shown == 'dark' else 'dark') if value == 'toggle' else value
                settings['automatic'] = False
                if settings['adaptive']:
                    settings['adaptiveMode'] = target
                    self.adaptive_palette(target)
                    desired = adaptive_id
                else:
                    # The fixed palette chosen for that mode in the schedule.
                    desired = settings['dayTheme' if target == 'light' else 'nightTheme']
            elif command == 'auto':
                settings['automatic'] = not settings['automatic'] if value == 'toggle' else value == 'on'
                if settings['adaptive']:
                    # The schedule switches the wallpaper colours between light and dark;
                    # turning it off keeps the mode shown now.
                    if not settings['automatic'] and current in self.profiles:
                        settings['adaptiveMode'] = self.profiles[current]['mode']
                    self.adaptive_palette(self.adaptive_mode(settings, current))
                    desired = adaptive_id
                else:
                    desired = scheduled_theme(settings) if settings['automatic'] else current
            elif command == 'tick':
                if settings['adaptive'] and self.adaptive_palette(self.adaptive_mode(settings, current), strict=False):
                    desired = adaptive_id
                elif settings['adaptive'] and adaptive_id in self.profiles:
                    # The wallpaper cannot be read yet (at login awww starts after
                    # this service): keep the last wallpaper colours instead of
                    # flashing the scheduled palette until the next tick.
                    desired = adaptive_id
                else:
                    desired = scheduled_theme(settings) if settings['automatic'] else current
            else:
                desired = current
            if force:
                # A refresh trusts nothing it kept.
                sys.path.insert(0, str(self.config))
                from icon_runtime import IconMaps
                IconMaps(self.state / 'icon-maps').forget()
            if command in ('set', 'cycle'):
                prefs_path = self.config.parent / 'dots/quickshell/state/appearance.json'
                prefs = read_json(prefs_path, {})
                if isinstance(prefs, dict) and prefs.get('desktopStyle') == 'kali':
                    original = desired.startswith('kali-')
                    if original and prefs.get('desktopPaletteMode') == 'shared':
                        prefs['desktopSharedPalette'] = {'id': current, 'settings': settings_before}
                    prefs['desktopPaletteMode'] = 'original' if original else 'shared'
                    json_write(prefs_path, prefs)
            return self.apply(desired, settings, force)

    def desktop_style(self, style, palette=None):
        """Switch the desktop presentation and optionally its private Kali palette.

        Remember the shared palette/schedule once, so leaving Kali or selecting
        Shared restores them. Preference edits preserve unrelated user fields.
        """
        if style not in ('current', 'bottom', 'deepin', 'kali', 'i3'):
            raise ValueError('Unknown desktop style')
        if palette not in (None, 'original', 'shared'):
            raise ValueError('Unknown desktop palette mode')
        path = self.config.parent / 'dots/quickshell/state/appearance.json'
        with self.lock():
            previous = read_json(path, {})
            if not isinstance(previous, dict):
                raise ValueError('Invalid appearance preferences')
            prefs = dict(previous)
            settings = self.settings()
            current = self.status()
            was_original = (prefs.get('desktopStyle') == 'kali'
                            and prefs.get('desktopPaletteMode', 'original') == 'original')
            mode = palette or ('shared' if prefs.get('desktopPaletteMode') == 'shared' else 'original')
            use_original = style == 'kali' and mode == 'original'
            desired = current['id']
            if use_original:
                if not was_original:
                    prefs['desktopSharedPalette'] = {'id': current['id'], 'settings': dict(settings)}
                desired = 'kali-' + current['mode']
                settings.update(automatic=False, adaptive=False, dayTheme='kali-light', nightTheme='kali-dark')
            elif was_original:
                shared = prefs.get('desktopSharedPalette', {})
                if isinstance(shared, dict) and shared.get('id') in self.profiles:
                    settings.update(shared.get('settings', {}))
                    desired = scheduled_theme(settings) if settings['automatic'] else shared['id']
            prefs.update(version=1, desktopStyle=style, desktopPaletteMode=mode)
            json_write(path, prefs)
            try:
                # Other presentations do not need an application/compositor reload,
                # unless the icon theme changes (Nirvana styles against the rest).
                # Kali and i3 change Hyprland itself (rounding, workspace animation).
                from icon_runtime import family_for, adaptive_folders
                compositor = ('kali', 'i3')
                before = previous.get('desktopStyle', 'current')
                if (style not in compositor and before not in compositor
                        and (family_for(style, prefs), adaptive_folders(style, prefs))
                        == (family_for(before, prefs), adaptive_folders(before, prefs))):
                    return current
                # Force geometry refresh even if the palette itself is unchanged.
                return self.apply(desired, settings, force=True)
            except (ValueError, OSError):
                json_write(path, previous)
                raise

    def daemon(self, once=False):
        if once:
            self.change('tick')
            return
        try:
            with self.lock('daemon.lock', blocking=False):
                # A worker reads the current manager/adapters on every tick.
                # Keeping them imported in this scheduler would let an older
                # process undo new icon-selection rules after a config update.
                worker = [sys.executable, str(Path(__file__).resolve()),
                          '--config-dir', str(self.config.resolve()),
                          '--state-dir', str(self.state.resolve())]
                if self.no_runtime:
                    worker.append('--no-runtime')
                worker.extend(['daemon', '--once'])
                interval = DEFAULTS['intervalSeconds']
                while True:
                    try:
                        result = subprocess.run(worker, check=False)
                        if result.returncode:
                            print(f'Theme daemon: worker exited with status {result.returncode}',
                                  file=sys.stderr, flush=True)
                        self.reload_profiles()
                        settings = self.settings()
                        interval = ADAPTIVE_INTERVAL if settings['adaptive'] else settings['intervalSeconds']
                    except (ValueError, OSError, json.JSONDecodeError) as error:
                        print(f'Theme daemon: {error}', file=sys.stderr, flush=True)
                    time.sleep(interval)
        except BlockingIOError:
            # Hyprland reloads/startups cannot spawn duplicate daemons.
            return


def main():
    home = Path.home()
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--config-dir', default=str(Path(__file__).resolve().parent))
    parser.add_argument('--state-dir', default=str(Path(os.environ.get('XDG_STATE_HOME', home / '.local/state')) / 'hypr-theme'))
    parser.add_argument('--no-runtime', action='store_true', help='Render without reloading running applications')
    sub = parser.add_subparsers(dest='command', required=True)
    for name in ('list', 'status'):
        sub.add_parser(name).add_argument('--json', action='store_true')
    sub.add_parser('set').add_argument('theme')
    desktop = sub.add_parser('desktop-style')
    desktop.add_argument('style', choices=('current', 'bottom', 'deepin', 'kali', 'i3'))
    desktop.add_argument('--palette', choices=('original', 'shared'))
    icons = sub.add_parser('icons', help="Pick a style's icon family and adaptive Nirvana folders")
    icons.add_argument('style', choices=('current', 'bottom', 'deepin', 'kali', 'i3'))
    icons.add_argument('--set', dest='family')
    icons.add_argument('--adaptive', choices=('on', 'off'))
    sub.add_parser('cycle')
    sub.add_parser('auto').add_argument('mode', choices=('on', 'off', 'toggle'))
    sub.add_parser('adaptive').add_argument('mode', choices=('on', 'off', 'toggle'))
    sub.add_parser('variant', help='Pick a wallpaper colour alternative (0 = automatic)').add_argument('index', type=int)
    sub.add_parser('mode').add_argument('mode', choices=('light', 'dark', 'toggle'))
    sub.add_parser('refresh')
    daemon = sub.add_parser('daemon'); daemon.add_argument('--once', action='store_true')
    schedule = sub.add_parser('schedule')
    schedule.add_argument('--day-theme'); schedule.add_argument('--night-theme')
    schedule.add_argument('--day-start'); schedule.add_argument('--night-start')
    args = parser.parse_args()
    try:
        manager = Manager(args.config_dir, args.state_dir, args.no_runtime)
        if args.command == 'daemon':
            manager.daemon(args.once)
            return 0
        if args.command == 'list':
            result = manager.available()
            if not args.json:
                print('\n'.join(f"{p['id']:18} {p['name']} ({p['mode']})" for p in result))
                return 0
        elif args.command == 'status':
            result = manager.status()
            if not args.json:
                print(f"{result['name']} ({result['id']}); automatic={result['automatic']}; adaptive={result['adaptive']}; "
                      f"{result['dayStart']} {result['dayTheme']} / {result['nightStart']} {result['nightTheme']}")
                return 0
        elif args.command == 'desktop-style':
            result = manager.desktop_style(args.style, args.palette)
        elif args.command == 'icons':
            result = manager.desktop_icons(args.style, args.family,
                                           None if args.adaptive is None else args.adaptive == 'on')
        elif args.command == 'schedule':
            with manager.lock():
                settings = manager.settings()
                for arg, key in [('day_theme', 'dayTheme'), ('night_theme', 'nightTheme'),
                                 ('day_start', 'dayStart'), ('night_start', 'nightStart')]:
                    value = getattr(args, arg)
                    if value is not None and 'theme' in arg and value == 'wallpaper':
                        raise ValueError('The adaptive palette cannot be scheduled')
                    if value is not None:
                        settings[key] = manager.resolve(value) if 'theme' in arg else value
                scheduled = scheduled_theme(settings)
                result = manager.apply(scheduled if settings['automatic'] else manager.status()['id'], settings)
        else:
            result = manager.change(args.command, getattr(args, 'theme', getattr(args, 'mode', getattr(args, 'index', None))),
                                    force=args.command == 'refresh')
        print(json.dumps(result, ensure_ascii=False))
        return 0
    except (ValueError, OSError, json.JSONDecodeError) as error:
        print(f'Theme error: {error}', file=sys.stderr)
        return 1


if __name__ == '__main__':
    sys.exit(main())
