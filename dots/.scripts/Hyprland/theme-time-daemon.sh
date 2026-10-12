#!/usr/bin/env bash
set -euo pipefail
# The manager requests the desired palette explicitly, rather than toggling it.
# It respects manual selection until automatic mode is enabled again.
exec python3 "${XDG_CONFIG_HOME:-$HOME/.config}/hypr/theme/theme-manager.py" daemon "$@"
