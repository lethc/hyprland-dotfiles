"""Make GTK title-bar buttons behave and look the way Hyprbar's do.

The RoseMidnight theme shows every symbol while the pointer is over any button.
With "only the pointed button" chosen in Settings, window-buttons.css (generated
next to each theme's gtk.css) hides the other two again; with the glossy buttons
chosen it also gives them the same lit gradient and thin ring Hyprbar draws. GTK
reads it when an app starts. GTK3 also needs a small module
(gtk-window-buttons/module.c) to know that the pointer is over the group;
config/env.lua loads it.
"""
from __future__ import annotations

import hashlib
import os
from pathlib import Path
import shlex
import subprocess

HERE = Path(__file__).resolve().parent
THEME = HERE.parent / 'dots/gtk/RoseMidnight'
MODULE = 'gtk3-window-buttons.so'
HEADER = '/* Generated from Settings by theme/gtk_window_buttons.py. */\n'
SYMBOLS = ('minimize', 'maximize', 'close')
# The theme's own selectors carry these two; matching them keeps the override ahead.
PLAIN = ':not(.suggested-action):not(.destructive-action)'


# Shade of the face for each state, the way the theme tints hover and pressed.
STATES = (('', 1.0), (':hover', 1.08), (':active', 0.9))
# The ring is half a pixel wide. A 14 px circle drawn at scale 1 (a 1366x768 laptop screen) has so few
# pixels that a full-pixel dark ring reads as a jagged outline; at half a pixel the rim keeps its
# definition and the edge antialiases cleanly (a blur does not help: below 0.5 px it does nothing and
# above it the circle bleeds). A HiDPI screen still draws it as one physical pixel.
RING = '0.5px'


def glossy_rules(version: int) -> str:
    """Hyprbar's glossy face (hyprbars-hover/glossy.patch): lit top, darker rim, thin ring."""
    rules = []
    for name in SYMBOLS:
        for state, shade in STATES:
            base = f'shade(@rm_window_{name}, {shade})' if shade != 1.0 else f'@rm_window_{name}'
            target = (f'windowcontrols > button.{name}{PLAIN}{state} > image' if version == 4
                      else f'button.{name}.titlebutton{PLAIN}{state}')
            rules.append(f'{target} {{\n'
                         f'  background-image: radial-gradient(circle at 50% 30%, mix({base}, white, 0.3), {base} 55%, shade({base}, 0.78));\n'
                         f'  box-shadow: inset 0 0 0 {RING} alpha(shade({base}, 0.45), 0.9);\n}}\n')
    return ''.join(rules)


def stylesheet(version: int, individual: bool, glossy: bool = False) -> str:
    """The override for one GTK version; empty rules keep the group behaviour."""
    text = HEADER
    if glossy:
        text += glossy_rules(version)
    if not individual:
        return text
    if version == 4:
        selectors = [f'windowcontrols:hover > button.{name}:not(:hover){PLAIN} > image' for name in SYMBOLS]
    else:
        selectors = [f'.window-buttons-hover > button.{name}.titlebutton:not(:hover){PLAIN}' for name in SYMBOLS]
    return text + ',\n'.join(selectors) + ' {\n  color: transparent;\n}\n'


def write_changed(path: Path, text: str) -> None:
    if path.is_file() and path.read_text() == text:
        return
    pending = path.with_name(path.name + '.new')
    pending.write_text(text)
    os.replace(pending, path)


def build_module(target: Path, source: Path = HERE / 'gtk-window-buttons/module.c') -> None:
    """Compile the GTK3 module again only when its source or GTK changes."""
    def output(*args):
        return subprocess.check_output(args, text=True, stderr=subprocess.STDOUT, timeout=120)
    version = output('pkg-config', '--modversion', 'gtk+-3.0')
    fingerprint = hashlib.sha256(source.read_bytes() + version.encode()).hexdigest()
    stamp = target.with_suffix('.hash')
    if target.is_file() and stamp.is_file() and stamp.read_text() == fingerprint:
        return
    flags = shlex.split(output('pkg-config', '--cflags', '--libs', 'gtk+-3.0', 'gmodule-2.0'))
    target.parent.mkdir(parents=True, exist_ok=True)
    pending = target.with_suffix('.new.so')
    output('gcc', '-shared', '-fPIC', '-O2', '-Wall', str(source), '-o', str(pending), *flags)
    os.replace(pending, target)  # Running apps keep the copy they already loaded.
    stamp.write_text(fingerprint)


def apply(individual: bool, theme: Path = THEME, glossy: bool = False) -> None:
    for version in (3, 4):
        folder = theme / f'gtk-{version}.0'
        if folder.is_dir():
            write_changed(folder / 'window-buttons.css', stylesheet(version, individual, glossy))
    data = Path(os.environ.get('XDG_DATA_HOME') or Path.home() / '.local/share')
    build_module(data / 'hypr-theme' / MODULE)
