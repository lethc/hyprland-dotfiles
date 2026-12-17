`theme/install-app-integration` applies `app_integration.plan(home, state, core)`,
after backing up every changed file to `state/backups/<time>/`; it is
repeatable (`--dry-run` lists pending changes) and `dots/install-script` runs it. It preserves existing symlinked config
directories. All includes point at `state/generated`; profile switches only
replace files there.

| Application | Native integration | Reload behavior |
| --- | --- | --- |
| Kitty | Final `include` for the generated palette | Documented SIGUSR1 config reload in existing processes |
| Foot and Foot floating | Final `[main] include` with both color slots | New windows read the config. Open windows get the palette through the xterm colour sequences (OSC 4/10/11/17/19, `terminal_colors.py`); SIGUSR1/2 only switch cached slots. Text already printed in 24-bit colour keeps its colour |
| Ghostty | `config-file` for the generated palette | Reload config action or new windows |
| Rofi | Existing `dark-colors.rasi` becomes a palette link | Next invocation |
| Television | Custom `hypr-dynamic` theme | Next invocation |
| Zen Browser | Profile `chrome/userChrome.css` is the generated `zen-userChrome.css` (or `@import`s it, keeping a user's own file); `user.js` enables userChrome | Reopen Zen once to load it; after that it follows palette, wallpaper and light/dark changes live, because the file holds system colour keywords that Gecko resolves from the GTK theme (see "Firefox / Zen" below) |
| Yazi | `theme.toml` selects the generated `hypr-dynamic` flavor; icons stay in `theme.toml` | Next start; needs a terminal that reports its background (Kitty, Foot) |
| Tmux | Final `source-file` | Source the generated palette in existing servers |
| Herdr | Generated config from editable `templates/herdr-base.toml` | `herdr server reload-config` |
| GTK3 | Full RoseMidnight base with generated semantic colors | Reopen guarantees the palette; existing colorreload can update live when loaded |
| GTK4/libadwaita | Full RoseMidnight base, named colors and CSS variables | Newly started applications; existing processes need reopening for custom CSS |
| Firefox / Zen | Browser-only native color reload plus alternating GTK theme aliases | After one initial reopen, GTK colors and Gecko caches refresh on palette changes |
| KDE/Qt | Native `.colors` scheme and qt6ct-kde palette path | Apply a scheme whose ID differs from previous one |
| Kvantum | Generated SVG and kvconfig retaining original geometry | Newly started Qt apps; some apps need reopening |
| Zathura | Final `include` | Reopen or reload settings |
| Qutebrowser | Final `config.source` | `config-source` in an existing instance or new instance |
| Zellij | Custom theme when an active config exists | Reopen; unused `dots/zellij` is not enabled |
| Reminder script | Source generated shell color literals | Next execution |
| Hyprlock | Generated named variables sourced once | Next lock |
| Alacritty | General palette import | Automatic file reload where enabled |

The GTK3/GTK4 configuration folders link to
`hypr/dots/gtk/RoseMidnight/config/gtk-{3,4}.0`. Their wrappers import the clean
registered theme's styles by absolute path, so imports work through folder
symlinks. User settings stay outside the named theme's style directories;
theme-choice settings inside a GTK3 theme otherwise cause recursive loading.
Its complete reusable widget styles and GTK4 layout use semantic
color roles from generated `palette.css`. Both dark and light variants use the
current palette. GTK settings retain fonts, cursors, icons and other settings.
GTK3's regular generated `colors.css` is monitored by the read-only colorreload
module. The manager repairs and replaces that file atomically on real changes.
The current portal settings do not load that module in every GTK3 application.
Its loading is not forced through environment or GTK preference changes; reopen
applications to guarantee a changed palette.
KDE's separate gtkconfig writer is disabled/unloaded before Qt colors are
applied: it otherwise removes/recreates GTK CSS and breaks file links.

Herdr has no native palette include. Edit its base template for bindings and
other preferences. The renderer fills `{{HERDR_THEME}}` with the selected
palette. Kvantum likewise uses semantic `{{colorRole}}` placeholders in its
preserved SVG/config templates. These are editable inputs, not outputs.

KDE's `plasma-apply-colorscheme` may refuse to apply a scheme already selected.
The manager alternates two stable scheme aliases, `HyprDynamic-A` and
`HyprDynamic-B`, to refresh even edited palettes. Both link to generated
`qt.colors`; the scheme registry does not grow on each switch.

Matugen's GTK output paths are redirected once to
`~/.local/state/matugen-preview/`. This prevents a later wallpaper generation
from overwriting the managed GTK palettes.

Installed-version checks cover all profiles with TOML/INI/XML parsing, GTK3
and GTK4 CSS providers, Foot's native config validator, Qutebrowser's option
schema and Zellij's configuration checker. Existing Foot floating used the
removed `[colors]` section; integration migrates it to `[colors-dark]` once.

Clipse GUI keeps a resident tray process. Its keybinding and local desktop entry
use `dots/.scripts/Hyprland/clipse-gui.sh`, which enables the existing read-only
colorreload GTK3 module only for Clipse. Primary surfaces, text and selections
then follow the regular shared palette live. Its URL labels mistakenly use the
GTK selection background as their foreground; the generated GTK3 palette
corrects only `.main-window .url-link` to readable link/selected text colors,
choosing link ink with at least 4.5:1 contrast on the profile surfaces.
The correction reloads with the same palette in the resident process. Its tray
preferences and app-owned accent/pin colors are preserved. The existing resident process was restarted
once after this integration.

Firefox and Zen cache native GTK colors independently of GTK. On Hyprland,
replacing a CSS palette alone does not invalidate those caches. Their local
desktop entries and Hyprland browser command use `gtk-browser.sh`, which loads
the existing colorreload GTK3 module only in these browsers. The manager then
alternates `RoseMidnight-A` and `RoseMidnight-B`, both links to the same complete
theme base, to deliver one genuine GTK theme-name notification after publishing
the colors. The light/dark preference stays on the selected profile's mode.
Aliases are stable and reused; no unrelated/default theme is temporarily applied.

Browsers already running without the module need one manual reopen after
installing this integration. Later palette changes update them without a
restart. Profiles, tabs, browser themes and userChrome settings are not edited.
Explicitly chosen browser/extension themes can still own their own UI colors.

References: [Mozilla GTK LookAndFeel](https://raw.githubusercontent.com/mozilla-firefox/firefox/main/widget/gtk/nsLookAndFeel.cpp),
[GTK 3.24.52 settings](https://raw.githubusercontent.com/GNOME/gtk/3.24.52/gtk/gtksettings.c).
