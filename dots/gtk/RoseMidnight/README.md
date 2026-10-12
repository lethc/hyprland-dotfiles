RoseMidnight is the reusable GTK base for every desktop palette.

The full GTK3 and GTK4 widget styles use `@rm_*` color roles. GTK4 also uses
the generated standard libadwaita CSS variables. Edit palettes in
`~/.config/hypr/theme/palettes/*.json`; switching themes does not rewrite the
widget styles, fonts, icons or cursor settings.

The active folders are links:

- `~/.config/gtk-3.0` -> `~/.config/hypr/dots/gtk/RoseMidnight/config/gtk-3.0`
- `~/.config/gtk-4.0` -> `~/.config/hypr/dots/gtk/RoseMidnight/config/gtk-4.0`
- `~/.local/share/themes/RoseMidnight` -> the same RoseMidnight theme root

The configuration folders import the full widget styles and link `settings.ini`
to the generated user settings. The named theme folders contain only styles and
assets: user theme-choice settings inside a named GTK3 theme cause a reload loop.
Each theme's `palette.css` links to the manager's generated palette.
GTK3's `colors.css` is a regular generated file: the installed read-only
`colorreload-gtk-module` monitors this exact path and reloads it when replaced.
It does not detect edits through a symlink to a generated palette. The manager
publishes it atomically and repairs it if it is missing or replaced by a link.

KDE's independent `gtkconfig` writer is disabled in `kded5rc` and unloaded
before Qt palette changes; Qt/Kvantum synchronization remains available.
This prevents KDE from removing/recreating the managed GTK CSS files.

Existing GTK applications need to reopen once after this folder migration.
GTK3 can follow palette changes live when the existing colorreload module is
loaded. With the current portal settings, that module is not loaded in every
application; its loading is not forced through environment or GTK overrides.
Reopening a GTK application guarantees that it uses the selected palette.
GTK4/libadwaita also loads custom user CSS at application startup. No applications
are force-restarted, and fonts, icon/cursor themes and module preferences remain
in the user's existing settings template.

Clipse GUI is launched through its own helper, which enables the existing
colorreload GTK3 module only for that app. Its resident tray window can therefore
follow palette changes live without changing global GTK module settings.
