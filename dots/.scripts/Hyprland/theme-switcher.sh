#!/usr/bin/env bash
set -euo pipefail
manager="${XDG_CONFIG_HOME:-$HOME/.config}/hypr/theme/theme-manager.py"
case "${1:-cycle}" in
    cycle|next|toggle) exec python3 "$manager" cycle ;;
    auto) shift; exec python3 "$manager" auto "${1:-toggle}" ;;
    list|status|refresh|schedule) exec python3 "$manager" "$@" ;;
    set) shift; exec python3 "$manager" set "$@" ;;
    *) exec python3 "$manager" set "$1" ;;
esac
