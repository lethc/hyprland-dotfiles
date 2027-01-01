"""Render native app palettes without rewriting user options on theme changes.

The manager atomically publishes these files behind stable includes/symlinks.
Herdr and Kvantum do not have palette includes: their editable templates keep
non-color settings and geometry, and only generated outputs are replaced.
"""
from __future__ import annotations

import json
import re
from pathlib import Path

from oklch import from_oklch, oklch
import window_buttons_side


def rgb(color: str) -> tuple[int, int, int]:
    return tuple(int(color[i:i + 2], 16) for i in (1, 3, 5))


def blend(first: str, second: str, amount: float) -> str:
    return "#" + "".join(f"{round(a * (1 - amount) + b * amount):02x}"
                         for a, b in zip(rgb(first), rgb(second)))


def contrast(first: str, second: str) -> float:
    def luminance(color: str) -> float:
        channels = [channel / 255 for channel in rgb(color)]
        linear = [value / 12.92 if value <= 0.04045 else ((value + 0.055) / 1.055) ** 2.4
                  for value in channels]
        return sum(value * weight for value, weight in zip(linear, (0.2126, 0.7152, 0.0722)))
    light, dark = sorted((luminance(first), luminance(second)), reverse=True)
    return (light + 0.05) / (dark + 0.05)


# Window buttons in a light theme: the palette's red, yellow and green are inks for text on a pale
# surface (lightness 0.50), which turns a window button into a dark, muddy disc. Each keeps its hue
# but is raised to the lightness and chroma of a lit button (OKLCH lightness, chroma).
LIGHT_WINDOW_BUTTONS = {"red": (0.70, 0.19), "yellow": (0.84, 0.16), "green": (0.77, 0.19)}


def window_buttons(c: dict[str, str], mode: str, profile_id: str = "") -> dict[str, str]:
    """Colours of the minimize, maximize and close buttons, shared by Hyprbar and GTK.

    The macOS traffic lights: red closes, yellow minimizes, green maximizes."""
    colors = {}
    for action, role in (("minimize", "yellow"), ("maximize", "green"), ("close", "red")):
        color = c[role]
        if mode == "light":
            lightness, chroma = LIGHT_WINDOW_BUTTONS[role]
            current, current_chroma, hue = oklch(*(channel / 255 for channel in rgb(color)))
            color = "#" + "".join(f"{round(value * 255):02x}"
                                  for value in from_oklch(lightness, max(current_chroma, chroma), hue))
        elif profile_id == "deepin-dark":
            # Dim the buttons only for the Deepin/UOS dark palette.
            color = blend(color, "#000000", 0.12)
        colors[action] = color
    return colors


def selection_ink(c: dict[str, str]) -> str:
    # Strong selections need readable ink; preserve the accent when it works.
    return c["accent"] if contrast(c["accent"], c["selection"]) >= 4.5 else c["text"]


def link_ink(c: dict[str, str]) -> str:
    for token in ("accentHover", "accent", "text"):
        if min(contrast(c[token], c[base]) for base in ("background", "surface", "surfaceAlt")) >= 4.5:
            return c[token]
    return c["text"]


def _template(path: Path, values: dict[str, str]) -> str:
    text = path.read_text(encoding="utf-8")
    return re.sub(r"\{\{([A-Za-z][A-Za-z0-9_]*)\}\}",
                  lambda match: values[match[1]], text)


def _named_gtk(c: dict[str, str]) -> dict[str, str]:
    # Private RoseMidnight roles never collide with KDE's *_breeze colors.
    names = {"rm_" + re.sub(r"(?<!^)([A-Z])", r"_\1", role).lower(): value
             for role, value in c.items()}
    names["rm_shadow"] = "#000000"
    names["rm_link_ink"] = link_ink(c)
    surfaces = {
        "window": "background", "headerbar": "background", "card": "surface",
        "sidebar": "background", "secondary_sidebar": "surfaceAlt",
        "view": "surfaceAlt", "overview": "background", "popover": "surface",
        "dialog": "surface", "thumbnail": "surface",
    }
    for name, token in surfaces.items():
        names[f"{name}_bg_color"] = c[token]
        names[f"{name}_fg_color"] = c["text"]
    for name, token in {
        "accent": "accent", "destructive": "red", "error": "red",
        "success": "green", "warning": "yellow",
    }.items():
        names[f"{name}_color"] = c[token]
        names[f"{name}_bg_color"] = c[token]
        names[f"{name}_fg_color"] = c["onAccent"] if name == "accent" else c["background"]
    r, g, b = rgb(c["accent"])
    hover, active = f"rgba({r}, {g}, {b}, 0.12)", f"rgba({r}, {g}, {b}, 0.20)"
    names.update({
        "accent_hover_color": hover, "accent_active_color": active,
        "accent_vibrant_hover_color": hover, "accent_vibrant_active_color": active,
        "headerbar_backdrop_color": c["surface"],
        "sidebar_backdrop_color": c["background"],
        "sidebar_border_color": c["border"],
        "secondary_sidebar_backdrop_color": c["surfaceAlt"],
        "sidebar_row_active_bg_color": c["selection"],
        "sidebar_row_active_fg_color": selection_ink(c),
        "popover_fg_hover_color": c["selection"],
        "popover_fg_active_color": c["border"],
        "surface_container_high": c["surface"],
        "surface_container_highest": c["selection"],
        "surface_variant": c["border"], "on_surface_variant": c["muted"],
        "outline": c["border"], "inverse_surface": c["selection"],
        "inverse_on_surface": c["text"], "inverse_primary": selection_ink(c),
        "inverse_primary_hover": hover, "inverse_primary_active": active,
        "inverse_on_surface_hover": hover, "inverse_on_surface_active": active,
        # GTK3/Adwaita names, also used by the inherited RoseMidnight theme.
        "theme_bg_color": c["background"], "theme_fg_color": c["text"],
        "theme_base_color": c["surfaceAlt"], "theme_text_color": c["text"],
        "theme_selected_bg_color": c["selection"], "theme_selected_fg_color": c["text"],
        "theme_unfocused_bg_color": c["surface"], "theme_unfocused_fg_color": c["muted"],
        "theme_unfocused_base_color": c["surfaceAlt"], "theme_unfocused_text_color": c["text"],
        "theme_unfocused_selected_bg_color": c["selection"],
        "theme_unfocused_selected_fg_color": c["text"],
        "insensitive_bg_color": c["surface"], "insensitive_fg_color": c["muted"],
        "insensitive_base_color": c["surfaceAlt"], "borders": c["border"],
        "unfocused_borders": c["inactiveBorder"],
        "link_color": c["blue"], "link_visited_color": c["purple"],
        "warning_color": c["yellow"], "error_color": c["red"],
        "success_color": c["green"],
    })
    # Breeze GTK colorreload compatibility; no previous Matugen palette import.
    for name, value in list(names.items()):
        if name.startswith(("theme_", "insensitive_")) or name in {
            "borders", "unfocused_borders", "link_color", "link_visited_color",
            "warning_color", "error_color", "success_color",
        }:
            names[name + "_breeze"] = value
    names.update({"tooltip_background_breeze": c["surface"],
                  "tooltip_text_breeze": c["text"], "tooltip_border_breeze": c["border"],
                  "content_view_bg_breeze": c["surfaceAlt"]})
    return names


def _gtk_palette(c: dict[str, str], modern: bool, profile_id: str, mode: str = "dark") -> str:
    names = _named_gtk(c)
    # The same colours Hyprbar shows (theme-manager writes them to colors.lua).
    for action, color in window_buttons(c, mode, profile_id).items():
        names[f"rm_window_{action}"] = color
        names[f"rm_window_{action}_ink"] = blend(color, "#000000", 0.78)
    text = "/* Generated by hypr-theme. Edit a profile instead. */\n"
    text += "\n".join(f"@define-color {name} {value};" for name, value in names.items()) + "\n"
    if modern:
        text += "\n:root {\n"
        text += "\n".join(f"  --{name.replace('_', '-')}: @{name};"
                           for name in names if not name.endswith("_breeze"))
        text += "\n}\n"
    if not modern:
        # Clipse paints .url-link with theme_selected_bg_color at app priority.
        # The shared user palette has higher priority and reloads in its tray
        # process, so correct the foreground here without editing the package.
        text += "\n/* Clipse URL labels use link ink, never a selection background. */\n"
        text += ".main-window .url-link { color: @rm_link_ink; }\n"
        text += ".main-window row:selected .url-link, .main-window row.selected-row .url-link { color: @rm_text; }\n"
    return text


def _qt_colors(profile: dict) -> str:
    c = profile["colors"]
    def triplet(token: str) -> str:
        return ",".join(map(str, rgb(c[token])))
    sections = []
    for role in ("Button", "Complementary", "Header", "Selection", "Tooltip", "View", "Window"):
        background = "accent" if role == "Selection" else "surface" if role == "Button" else "background"
        foreground = "onAccent" if role == "Selection" else "text"
        values = {
            "BackgroundAlternate": "surface", "BackgroundNormal": background,
            "DecorationFocus": "accent", "DecorationHover": "accentHover",
            "ForegroundActive": "accent", "ForegroundInactive": "muted",
            "ForegroundLink": "blue", "ForegroundNegative": "red",
            "ForegroundNeutral": "yellow", "ForegroundNormal": foreground,
            "ForegroundPositive": "green", "ForegroundVisited": "purple",
        }
        sections.append(f"[Colors:{role}]\n" + "\n".join(f"{key}={triplet(token)}" for key, token in values.items()))
    sections.append("[General]\nName=Hypr Dynamic\nColorScheme=HyprDynamic\nshadeSortColumn=true")
    sections.append("[KDE]\ncontrast=4")
    sections.append("[WM]\n" + "\n".join(f"{key}={triplet(token)}" for key, token in {
        "activeBackground": "background", "activeForeground": "text", "activeBlend": "text",
        "inactiveBackground": "surface", "inactiveForeground": "muted", "inactiveBlend": "muted",
    }.items()))
    sections.append("[ColorEffects:Disabled]\nColorEffect=0\nIntensityEffect=0\nContrastEffect=1\nContrastAmount=0.65")
    return "\n\n".join(sections) + "\n"


def _qt6ct(c: dict[str, str]) -> str:
    # QPalette roles in Qt enum order; a 21-role list matches installed qt6ct.
    roles = ["text", "surface", "border", "surface", "surfaceAlt", "border", "text", "text",
             "text", "background", "background", "text", "accent", "onAccent", "blue", "purple",
             "surfaceAlt", "text", "surface", "text", "muted"]
    def group(disabled: bool = False) -> str:
        return ", ".join("#ff" + c["muted" if disabled and i in {0, 6, 8, 11} else token][1:]
                         for i, token in enumerate(roles))
    return f"[ColorScheme]\nactive_colors={group()}\ninactive_colors={group()}\ndisabled_colors={group(True)}\n"


def render(profile: dict, template_dir: str | Path | None = None) -> dict[str, str]:
    """Return generated filenames and contents for a validated desktop profile."""
    c = profile["colors"]
    selected_ink = selection_ink(c)
    template_dir = Path(template_dir) if template_dir else Path(__file__).parent / "templates"
    normal = [c[key] for key in ("surface", "red", "green", "yellow", "blue", "purple", "cyan", "text")]
    bright = [c["muted"]] + [blend(color, c["text"], 0.22) for color in normal[1:7]] + [c["text"]]
    ansi = normal + bright
    files = {}

    kitty = {"foreground": c["text"], "background": c["background"], "cursor": c["accent"],
             "cursor_text_color": c["background"], "selection_foreground": c["text"],
             "selection_background": c["selection"], "url_color": c["accent"],
             "active_border_color": c["activeBorder"], "inactive_border_color": c["inactiveBorder"],
             "active_tab_foreground": c["onAccent"], "active_tab_background": c["accent"],
             "inactive_tab_foreground": c["muted"], "inactive_tab_background": c["surface"],
             "tab_bar_background": c["background"], "mark1_foreground": c["onAccent"],
             "mark1_background": c["accent"], "mark2_foreground": c["background"],
             "mark2_background": c["yellow"], "mark3_foreground": c["background"],
             "mark3_background": c["purple"]}
    kitty.update({f"color{i}": value for i, value in enumerate(ansi)})
    files["kitty.conf"] = "\n".join(f"{key} {value}" for key, value in kitty.items()) + "\n"

    foot = f"[main]\ninitial-color-theme={profile['mode']}\n"
    # Both slots contain the selected palette: stale defaults cannot reappear
    # when an app/desktop changes the terminal's light/dark appearance.
    for mode in ("dark", "light"):
        foot += f"\n[colors-{mode}]\n"
        foot += "\n".join(f"{key}={c[token][1:]}" for key, token in {
            "foreground": "text", "background": "background", "selection-foreground": "text",
            "selection-background": "selection", "urls": "accent",
        }.items()) + "\n"
        foot += "\n".join(f"regular{i}={value[1:]}" for i, value in enumerate(normal)) + "\n"
        foot += "\n".join(f"bright{i}={value[1:]}" for i, value in enumerate(bright)) + "\n"
    files["foot.ini"] = foot

    files["ghostty.conf"] = "\n".join(f"{key} = {c[token]}" for key, token in {
        "foreground": "text", "background": "background", "cursor-color": "accent",
        "cursor-text": "background", "selection-foreground": "text", "selection-background": "selection",
    }.items()) + "\n" + "\n".join(f"palette = {i}={value}" for i, value in enumerate(ansi)) + "\n"

    files["rofi.rasi"] = "* {\n" + "\n".join(f"  {key}: {c[token]};" for key, token in {
        "bg0": "background", "bg1": "surface", "bg2": "accent", "bg3": "border",
        "fg0": "text", "fg1": "onAccent", "fg2": "muted", "red": "accent", "yellow": "yellow",
    }.items()) + "\n}\n"

    tv = {"background": "background", "border_fg": "border", "text_fg": "text",
          "dimmed_text_fg": "muted", "input_text_fg": "accent", "result_count_fg": "accent",
          "result_name_fg": "text", "result_line_number_fg": "yellow", "result_value_fg": "muted",
          "selection_fg": "text", "selection_bg": "selection", "match_fg": "text" if selected_ink == c["text"] else "accent",
          "preview_title_fg": "yellow", "channel_mode_fg": "onAccent", "channel_mode_bg": "accent",
          "remote_control_mode_fg": "background", "remote_control_mode_bg": "purple"}
    files["television.toml"] = "\n".join(f"{key} = {json.dumps(c[token])}" for key, token in tv.items()) + "\n"

    files["tmux.conf"] = "\n".join([
        f"set -g status-style 'bg={c['background']},fg={c['text']}'",
        f"set -g mode-style 'bg={c['selection']},fg={c['text']}'",
        f"set -g message-style 'bg={c['surface']},fg={c['text']}'",
        f"set -g message-command-style 'bg={c['surface']},fg={c['accent']}'",
        f"set -g pane-border-style 'fg={c['inactiveBorder']}'",
        f"set -g pane-active-border-style 'fg={c['activeBorder']}'",
        f"set -g status-left '#[bg={c['accent']},fg={c['onAccent']}] #S '",
        f"set -g status-right '#[bg={c['background']},fg={c['muted']}] %A %d %B - %H:%M '",
        f"set -wg window-status-current-format '#[bg={c['selection']},fg={selected_ink},bold] #I:#W#{{?window_zoomed_flag,*Z,}} '",
        f"set -wg window-status-format '#[bg={c['background']},fg={c['muted']}] #I:#W '",
    ]) + "\n"

    # Widget/layout styles live once in dots/gtk/RoseMidnight. Only colors change.
    files["gtk3-palette.css"] = _gtk_palette(c, False, profile.get("id", ""), profile["mode"])
    files["gtk4-palette.css"] = _gtk_palette(c, True, profile.get("id", ""), profile["mode"])
    files["gtk3.css"] = files["gtk3-palette.css"]
    files["gtk4.css"] = files["gtk4-palette.css"]
    files["qt.colors"] = _qt_colors(profile)
    files["qt6ct.conf"] = _qt6ct(c)
    gtk_values = {"DARK": "true" if profile["mode"] == "dark" else "false",
                  "GTK_THEME": "RoseMidnight", "ICON_THEME": profile.get("iconTheme", "SeviDDE-dark"),
                  "DECORATION_LAYOUT": window_buttons_side.layout(),
                  "HOME": str(Path.home())}
    for version in (3, 4):
        files[f"gtk{version}-settings.ini"] = _template(template_dir / f"gtk{version}-settings.ini", gtk_values)

    herdr = {"accent": "accent", "panel_bg": "background", "sidebar_bg": "background",
             "active_row_bg": "selection", "selection_bg": "selection", "surface0": "surface",
             "surface1": "selection", "surface_dim": "surfaceAlt", "overlay0": "muted",
             "overlay1": "muted", "text": "text", "subtext0": "muted", "mauve": "purple",
             "green": "green", "yellow": "yellow", "red": "red", "blue": "blue",
             "teal": "cyan", "peach": "orange"}
    section = "[theme.custom]\n" + "\n".join(f"{key} = {json.dumps(c[token])}" for key, token in herdr.items())
    files["herdr.toml"] = _template(template_dir / "herdr-base.toml", {"HERDR_THEME": section})
    # Yazi reads it as the "hypr-dynamic" flavor (dots/yazi/theme.toml).
    files["yazi-flavor.toml"] = _template(template_dir / "yazi-flavor.toml", c)
    # Zen Browser's userChrome.css (linked into each profile by app_integration).
    zen = dict(c, MODE=profile["mode"])
    for action, color in window_buttons(c, profile["mode"], profile.get("id", "")).items():
        zen[f"WINDOW_{action.upper()}"] = color
        zen[f"WINDOW_{action.upper()}_INK"] = blend(color, "#000000", 0.78)
        # Gecko drops a gradient that nests color-mix() and var(), so the lit and dark
        # stops and the ring are worked out here, the way glossy.patch does for Hyprbar.
        zen[f"WINDOW_{action.upper()}_LIT"] = blend(color, "#ffffff", 0.3)
        zen[f"WINDOW_{action.upper()}_SHADE"] = blend(color, "#000000", 0.22)
        zen[f"WINDOW_{action.upper()}_RING"] = blend(color, "#000000", 0.55)
    files["zen-userChrome.css"] = _template(template_dir / "zen-userChrome.css", zen)
    values = dict(c, DARK="true" if profile["mode"] == "dark" else "false")
    files["HyprDynamic.kvconfig"] = _template(template_dir / "kvantum.kvconfig", values)
    files["HyprDynamic.svg"] = _template(template_dir / "kvantum.svg", values)

    zathura = {"default-fg": "text", "default-bg": "background", "completion-bg": "surface",
               "completion-fg": "text", "completion-highlight-bg": "selection",
               "completion-highlight-fg": "text", "completion-group-bg": "surface",
               "completion-group-fg": "accent", "statusbar-fg": "text", "statusbar-bg": "surface",
               "notification-bg": "surface", "notification-fg": "text", "notification-error-bg": "surface",
               "notification-error-fg": "red", "notification-warning-bg": "surface",
               "notification-warning-fg": "yellow", "inputbar-fg": "text", "inputbar-bg": "surface",
               "recolor-lightcolor": "surfaceAlt", "recolor-darkcolor": "text", "index-fg": "text",
               "index-bg": "surfaceAlt", "index-active-fg": "text", "index-active-bg": "selection",
               "render-loading-bg": "surfaceAlt", "render-loading-fg": "text",
               "highlight-color": "selection", "highlight-active-color": "accent"}
    files["zathura.conf"] = "\n".join(f'set {key} "{c[token]}"' for key, token in zathura.items()) + "\n"

    # Shell-quoted literals contain only validated #RRGGBB values.
    files["reminder.sh"] = "\n".join(f"{key}='{c[token]}'" for key, token in {
        "reminder_fg": "text", "reminder_tooltip1": "cyan", "reminder_tooltip2": "purple",
        "reminder_now_fg": "accent", "reminder_now_tooltip": "cyan",
    }.items()) + "\n"

    # Use the real browser configuration API, sourced after user options once.
    qute = {}
    for role in ("normal", "insert", "command", "caret"):
        qute[f"statusbar.{role}.bg"] = c["background"]
        qute[f"statusbar.{role}.fg"] = c["text"]
    for role in ("even", "odd", "selected.even", "selected.odd"):
        qute[f"tabs.{role}.bg"] = c["selection"] if role.startswith("selected") else c["surface"]
        qute[f"tabs.{role}.fg"] = selected_ink if role.startswith("selected") else c["muted"]
    for role in ("completion.category", "completion.even", "completion.odd", "completion.item.selected"):
        qute[f"{role}.bg"] = c["selection"] if role.endswith("selected") else c["surface"]
        if role not in ("completion.even", "completion.odd"):
            qute[f"{role}.fg"] = c["text"]
    qute["completion.fg"] = c["text"]
    qute.update({"statusbar.url.success.https.fg": c["green"], "statusbar.url.error.fg": c["red"],
                 "hints.bg": c["accent"], "hints.fg": c["onAccent"]})
    files["qutebrowser.py"] = "\n".join(f"c.colors.{key} = {value!r}" for key, value in qute.items()) + "\n"

    files["zellij.kdl"] = 'themes {\n  hypr-dynamic {\n' + "\n".join(f'    {key} "{c[token]}"' for key, token in {
        "fg": "text", "bg": "background", "black": "surface", "red": "red", "green": "green",
        "yellow": "yellow", "blue": "blue", "magenta": "purple", "cyan": "cyan",
        "white": "text", "orange": "orange",
    }.items()) + "\n  }\n}\n"
    files["hyprlock.conf"] = "\n".join(f"$HYPR_THEME_{key} = {value}" for key, value in {
        "BACKGROUND": f"rgba({c['background'][1:]}d9)", "BORDER": f"rgb({c['border'][1:]})",
        "TEXT": f"rgb({c['text'][1:]})", "SUCCESS": f"rgb({c['green'][1:]})",
        "ERROR": f"rgb({c['red'][1:]})",
        # Lock screen: the wallpaper is dimmed with a dark shade of the accent in
        # light and dark palettes alike, so its text stays white.
        "ACCENT": f"rgb({c['accent'][1:]})", "ON_ACCENT": f"rgb({c['onAccent'][1:]})",
        "TINT": f"rgba({blend(c['accent'], '#000000', 0.72)[1:]}c4)",
        "BASE": f"rgb({blend(c['accent'], '#000000', 0.82)[1:]})",
    }.items()) + "\n"
    alacritty = ["[colors.primary]", f'foreground = "{c["text"]}"', f'background = "{c["background"]}"',
                 "\n[colors.cursor]", f'text = "{c["background"]}"', f'cursor = "{c["accent"]}"',
                 "\n[colors.selection]", f'text = "{c["text"]}"', f'background = "{c["selection"]}"']
    for name, palette in (("normal", normal), ("bright", bright)):
        alacritty.append(f"\n[colors.{name}]")
        alacritty.extend(f'{key} = "{value}"' for key, value in zip(
            ("black", "red", "green", "yellow", "blue", "magenta", "cyan", "white"), palette))
    files["alacritty.toml"] = "\n".join(alacritty) + "\n"
    return files
