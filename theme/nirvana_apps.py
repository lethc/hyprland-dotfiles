"""Match original application artwork to desktop-entry and window icon names."""
import os
from pathlib import Path


# Explicit matches only: never replace an unrelated app with a generic icon.
APP_ALIASES = {
    'ticktick': 'uos-com.tick-tick',
    'TickTick': 'uos-com.tick-tick',
    'brave-origin': 'com.apps.brave',
    'ca.desrt.dconf-editor': 'com.apps.dconf-editor',
    'org.fontforge.FontForge': 'fontforge',
    'org.gnome.Evince': 'evince',
    'org.inkscape.Inkscape': 'inkscape',
    'com.valvesoftware.Steam': 'steam',
    'io.dbeaver.DBeaver': 'dbeaver',
    'org.kde.kdenlive': 'kdenlive',
    'wps-office2023-etmain': 'wps-office-etmain',
    'wps-office2023-wppmain': 'wps-office-wppmain',
    'wps-office2023-wpsmain': 'wps-office-wpsmain',
    'wps-office-et': 'wps-office-etmain',
    'wps-office-wpp': 'wps-office-wppmain',
    'wps-office-wps': 'wps-office-wpsmain',
}


def apply_app_aliases(themes):
    """Link all available sizes in the shared theme and both visible variants.

    Run after composing the light interface, so an inherited Sevi application
    icon cannot take precedence over the selected Nirvana artwork. Links stay
    inside the installed theme set; neither desktop files nor app state change.
    """
    themes = Path(themes).resolve()
    native = themes/'Nirvana'
    count = 0
    for alias, artwork in APP_ALIASES.items():
        for source in sorted((native/'apps').glob('*/'+artwork+'.png')):
            if not source.parent.name.isdigit() or not source.is_file():
                continue
            if not source.resolve().is_relative_to(native):
                raise ValueError('External application artwork: '+str(source))
            for name in ('Nirvana', 'Nirvana-Light', 'Nirvana-Dark'):
                theme = themes/name
                if not (theme/'index.theme').is_file():
                    continue
                destination = theme/'apps'/source.parent.name/(alias+'.png')
                destination.parent.mkdir(parents=True, exist_ok=True)
                target = os.path.relpath(source, destination.parent)
                if not destination.is_symlink() or os.readlink(destination) != target:
                    destination.unlink(missing_ok=True)
                    destination.symlink_to(target)
                count += 1
    return count
