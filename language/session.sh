# Shared helpers for Bash/POSIX desktop scripts. Do not export translated action IDs.
if [ -r "${XDG_STATE_HOME:-$HOME/.local/state}/hypr-language/environment.sh" ]; then
    . "${XDG_STATE_HOME:-$HOME/.local/state}/hypr-language/environment.sh"
fi
hypr_text() {
    python3 "${XDG_CONFIG_HOME:-$HOME/.config}/hypr/language/text.py" "$@"
}
