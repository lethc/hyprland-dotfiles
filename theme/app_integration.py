#!/usr/bin/env python3
"""Read-only one-time integration plan. The deployment tool backs up and applies it.

Every future switch changes generated outputs, never these native options.
Existing directory symlinks are intentional and should remain in place.
"""
from pathlib import Path
import json
import re


GENERATED = ".local/state/hypr-theme/generated"


def _portable(path: Path, home: Path) -> str:
    """`~/…` for anything in the home folder: these files are shared through the
    repository, so a literal /home/<user> would break them for everybody else."""
    try:
        return "~/" + str(path.relative_to(home))
    except ValueError:
        return str(path)


def _without_old_home(text: str) -> str:
    """Turn the literal home folders written by earlier versions into `~`."""
    return re.sub(r"/home/[^/\s\"']+/" + re.escape(GENERATED) + "/", "~/" + GENERATED + "/", text)


def _plan(home: str | Path, state: str | Path, core: str | Path | None = None) -> dict:
    home, state = Path(home), Path(state)
    conf = Path(core).parents[1] if core is not None else home / ".config"
    generated = state / "generated"
    writes, links = {}, {}

    def content(path):
        return Path(path).read_text(encoding="utf-8")

    def include_path(name):
        return _portable(generated / name, home)

    def migrated(path):
        """The config with its includes made portable, written only if that changed it."""
        original = content(path)
        text = _without_old_home(original) if state == home / ".local/state/hypr-theme" else original
        if text != original:
            write(path, text)
        return text

    def write(path, text):
        writes[str(path)] = text

    def link(path, name):
        links[str(path)] = str(generated / name)

    # Kitty gives later includes precedence. Options and bindings stay intact.
    kitty = conf / "kitty/kitty.conf"
    if kitty.exists():
        text = migrated(kitty)
        include = f"include {include_path('kitty.conf')}"
        if include not in text:
            write(kitty, text.rstrip() + "\n\n# Shared desktop palette\n" + include + "\n")

    # Foot's include has independent section scope; a final [main] include
    # takes precedence over the previous colors but preserves alpha/typography.
    for name in ("foot.ini", "foot-floating.ini"):
        foot = conf / "foot" / name
        if foot.exists():
            text = migrated(foot)
            # Current Foot removed the old [colors] section name.
            text = re.sub(r"(?m)^\[colors\]\s*$", "[colors-dark]", text)
            include = f"include={include_path('foot.ini')}"
            if include not in text:
                write(foot, text.rstrip() + "\n\n[main]\n" + include + "\n")

    ghostty = conf / "ghostty/config"
    if ghostty.exists():
        text = migrated(ghostty)
        include = f"config-file = {include_path('ghostty.conf')}"
        if include not in text:
            # Palette is repeatable, so remove old palette entries once.
            text = re.sub(r"(?m)^\s*(palette|foreground|background|cursor-color|cursor-text|selection-background|selection-foreground)\s*=.*\n?", "", text)
            write(ghostty, text.rstrip() + "\n\n# Shared desktop palette\n" + include + "\n")

    # All existing dark Rofi layouts import this palette; retain their geometry.
    if (conf / "rofi").exists():
        link(conf / "rofi/dark-colors.rasi", "rofi.rasi")
        spotlight = conf / "rofi/spotlight.rasi"
        if spotlight.exists():
            include = f'@import "{include_path("rofi.rasi")}"'
            text = migrated(spotlight)
            if include not in text:
                write(spotlight, text.rstrip() + "\n\n" + include + "\n")

    tv = conf / "television/config.toml"
    if tv.exists():
        text = re.sub(r'(?m)^theme\s*=.*$', 'theme = "hypr-dynamic"', content(tv), count=1)
        write(tv, text)
        link(conf / "television/themes/hypr-dynamic.toml", "television.toml")

    # Zen Browser: each profile's chrome/userChrome.css is the generated palette
    # CSS (or imports it, keeping a userChrome the user wrote), and user.js
    # lets Zen load userChrome. Zen reads both at startup.
    zen_pref = 'user_pref("toolkit.legacyUserProfileCustomizations.stylesheets", true);'
    zen_css = generated / "zen-userChrome.css"
    for profile in _zen_profiles(home):
        chrome = profile / "chrome/userChrome.css"
        if chrome.is_symlink() or not chrome.exists():
            link(chrome, "zen-userChrome.css")
        else:
            text = content(chrome)
            imported = f'@import url("{zen_css.as_uri()}");'
            if imported not in text:
                write(chrome, imported + "\n" + text)
        user_js = profile / "user.js"
        text = content(user_js) if user_js.exists() else ""
        if zen_pref not in text:
            write(user_js, (text.rstrip() + "\n\n" if text.strip() else "") + "// Shared desktop palette (theme/app_integration.py)\n" + zen_pref + "\n")

    # Yazi has no include: its theme.toml selects this generated flavor.
    if (conf / "yazi/theme.toml").exists():
        link(conf / "yazi/flavors/hypr-dynamic.yazi/flavor.toml", "yazi-flavor.toml")

    tmux = conf / "tmux/tmux.conf"
    if tmux.exists():
        text = migrated(tmux)
        include = f"source-file {include_path('tmux.conf')}"
        if include not in text:
            write(tmux, text.rstrip() + "\n\n# Shared desktop palette\n" + include + "\n")

    if (conf / "herdr/config.toml").exists():
        link(conf / "herdr/config.toml", "herdr.toml")

    gtk_base = conf / "hypr/dots/gtk/RoseMidnight"
    for version in (3, 4):
        if (gtk_base / f"gtk-{version}.0").exists():
            styles = gtk_base / f"gtk-{version}.0"
            # GTK also reads settings.ini inside a named theme. Putting user
            # theme-choice settings there makes GTK3 repeatedly reload itself.
            folder = gtk_base / "config" / f"gtk-{version}.0"
            # GFile resolves imports against the logical config symlink path,
            # so the wrapper must use the canonical absolute stylesheet URL.
            write(folder / "gtk.css", '/* Shared desktop widget styles. */\n@import url(' + json.dumps(str(styles / 'gtk.css')) + ');\n')
            links[str(conf / f"gtk-{version}.0")] = str(folder)
            link(styles / "palette.css", f"gtk{version}-palette.css")
            link(folder / "settings.ini", f"gtk{version}-settings.ini")
    if gtk_base.exists():
        links[str(home / ".local/share/themes/RoseMidnight")] = str(gtk_base)

    link(home / ".local/share/color-schemes/HyprDynamic.colors", "qt.colors")
    # Plasma refuses reapplying the same name even when its colors changed.
    # Two stable scheme aliases allow forced refresh without growing the registry.
    link(home / ".local/share/color-schemes/HyprDynamic-A.colors", "qt.colors")
    link(home / ".local/share/color-schemes/HyprDynamic-B.colors", "qt.colors")
    # The installed qt6ct-kde consumes KDE .colors files. Keep fonts/options.
    for version in (5, 6):
        qt = conf / f"qt{version}ct/qt{version}ct.conf"
        if qt.exists():
            text = content(qt)
            text = re.sub(r"(?m)^color_scheme_path=.*$", f"color_scheme_path={generated / 'qt.colors'}", text)
            text = re.sub(r"(?m)^custom_palette=.*$", "custom_palette=true", text)
            write(qt, text)

    if (conf / "Kvantum").exists():
        link(conf / "Kvantum/HyprDynamic/HyprDynamic.kvconfig", "HyprDynamic.kvconfig")
        link(conf / "Kvantum/HyprDynamic/HyprDynamic.svg", "HyprDynamic.svg")
        kv = conf / "Kvantum/kvantum.kvconfig"
        if kv.exists():
            write(kv, re.sub(r"(?m)^theme=.*$", "theme=HyprDynamic", content(kv), count=1))

    zathura = conf / "zathura/zathurarc"
    if zathura.exists():
        text = migrated(zathura)
        include = f"include {include_path('zathura.conf')}"
        if include not in text:
            write(zathura, text.rstrip() + "\n\n# Shared desktop palette\n" + include + "\n")

    qute = conf / "qutebrowser/config.py"
    if qute.exists():
        text = content(qute)
        # Python does not expand `~`, and config.source() wants an absolute path.
        text = re.sub(r"(?m)^config\.source\('/home/[^']*/hypr-theme/generated/qutebrowser\.py'\)$", "", text)
        include = "config.source(__import__('os').path.expanduser(%r))" % include_path("qutebrowser.py")
        if include not in text:
            text = re.sub(r"\n*# Shared desktop palette\s*$", "", text)
            write(qute, text.rstrip() + "\n\n# Shared desktop palette\n" + include + "\n")

    zellij = conf / "zellij/config.kdl"
    # Only connect Zellij when the configuration is active, not unused dots.
    if zellij.exists():
        text = re.sub(r'(?m)^theme\s+".*"', 'theme "hypr-dynamic"', content(zellij), count=1)
        write(zellij, text)
        link(conf / "zellij/themes/hypr-dynamic.kdl", "zellij.kdl")

    reminder = home / "Home/Scripts/Rofi/reminder"
    if reminder.exists():
        text = content(reminder)
        include = f"source {str(generated / 'reminder.sh')!r}"
        if include not in text:
            # Append after initial token definitions but before functions.
            text = text.replace("\nreminder() {", "\n" + include + "\n\nreminder() {", 1)
            write(reminder, text)

    lock = conf / "hypr/hyprlock.conf"
    if lock.exists():
        text = migrated(lock)
        include = f"source = {include_path('hyprlock.conf')}"
        if include not in text:
            replacements = {
                "rgba(16, 15, 28, 0.85)": "$HYPR_THEME_BACKGROUND",
                "0xFF514460": "$HYPR_THEME_BORDER", "0xFFADC991": "$HYPR_THEME_SUCCESS",
                "0xFFF26F89": "$HYPR_THEME_ERROR", "0xFFE3E0F0": "$HYPR_THEME_TEXT",
                "rgba(227, 224, 240, 1.0)": "$HYPR_THEME_TEXT",
            }
            for old, new in replacements.items():
                text = text.replace(old, new)
            write(lock, include + "\n\n" + text)

    # Active Alacritty config currently has only an empty general.import array.
    alacritty = conf / "alacritty/alacritty.toml"
    if alacritty.exists():
        text = content(alacritty)
        import_path = json.dumps(str(generated / "alacritty.toml"))
        if str(generated / "alacritty.toml") not in text:
            if re.search(r"(?ms)^import\s*=\s*\[.*?\]", text):
                text = re.sub(r"(?ms)(^import\s*=\s*\[)(.*?)(\])",
                              lambda m: m[1] + m[2].rstrip().rstrip(",") + (",\n" if m[2].strip() else "\n") + import_path + "\n" + m[3], text, count=1)
            else:
                text = '[general]\nimport = [' + import_path + ']\n\n' + text
            write(alacritty, text)
    # Keep Matugen available for wallpaper-derived previews without giving it
    # ownership of GTK files now managed by the shared desktop palettes.
    matugen = conf / "matugen/config.toml"
    if matugen.exists():
        text = content(matugen)
        for version in (3, 4):
            text = text.replace(f"output_path = '~/.config/gtk-{version}.0/gtk.css'",
                                f"output_path = '~/.local/state/matugen-preview/gtk{version}.css'")
        if text != content(matugen):
            write(matugen, text)
    return {"writes": writes, "links": links}


def _zen_profiles(home: Path) -> list[Path]:
    """Profile folders listed in Zen's profiles.ini (Flatpak/legacy ~/.zen too)."""
    import configparser
    found = []
    for base in (home / ".config/zen", home / ".zen", home / ".var/app/app.zen_browser.zen/.zen"):
        ini = base / "profiles.ini"
        if not ini.is_file():
            continue
        parser = configparser.ConfigParser(interpolation=None)
        parser.optionxform = str
        try:
            parser.read(ini, encoding="utf-8")
        except configparser.Error:
            continue
        for section in parser.sections():
            if not section.startswith("Profile") or "Path" not in parser[section]:
                continue
            raw = parser[section]["Path"]
            path = base / raw if parser[section].get("IsRelative", "1") == "1" else Path(raw)
            if path.is_dir() and path not in found:
                found.append(path)
    return found


def plan(home: str | Path, state: str | Path, core: str | Path | None = None) -> list[dict]:
    """Return backup-ready operations for the root installer; never mutate files."""
    result = _plan(home, state, core)
    return ([{"path": path, "content": text} for path, text in result["writes"].items()]
            + [{"path": path, "symlink": target} for path, target in result["links"].items()])


if __name__ == "__main__":
    import argparse
    parser = argparse.ArgumentParser()
    parser.add_argument("--home", default=str(Path.home()))
    parser.add_argument("--state", default=str(Path.home() / ".local/state/hypr-theme"))
    args = parser.parse_args()
    print(json.dumps(plan(args.home, args.state), ensure_ascii=False, indent=2))
