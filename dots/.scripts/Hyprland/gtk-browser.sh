#!/usr/bin/env bash
# Keep Mozilla's GTK provider current; the theme manager separately notifies
# Gecko of theme-name changes so it also clears its native color caches.
set -euo pipefail

case "${1:-}" in
    zen) browser=/usr/bin/zen-browser ;;
    firefox) browser=/usr/bin/firefox ;;
    *) printf 'Usage: gtk-browser.sh zen|firefox [browser arguments...]\n' >&2; exit 2 ;;
esac
shift

if [[ -r /usr/lib/gtk-3.0/modules/libcolorreload-gtk-module.so ]]; then
    case ":${GTK_MODULES:-}:" in
        *:colorreload-gtk-module:*|*:/usr/lib/gtk-3.0/modules/libcolorreload-gtk-module.so:*) ;;
        *) export GTK_MODULES="${GTK_MODULES:+${GTK_MODULES}:}colorreload-gtk-module" ;;
    esac
fi

exec "$browser" "$@"
