#!/usr/bin/env bash
# Clipse stays resident in the tray. Reload the shared GTK palette in that
# process when the theme manager replaces gtk-3.0/colors.css.
set -euo pipefail

palette_module=colorreload-gtk-module
if [[ -r /usr/lib/gtk-3.0/modules/libcolorreload-gtk-module.so ]]; then
    case ":${GTK_MODULES:-}:" in
        *:colorreload-gtk-module:*|*:/usr/lib/gtk-3.0/modules/libcolorreload-gtk-module.so:*) ;;
        *) export GTK_MODULES="${GTK_MODULES:+${GTK_MODULES}:}${palette_module}" ;;
    esac
fi

exec /usr/bin/clipse-gui "$@"
