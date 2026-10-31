# POSIX-compatible hook for terminal shells. GUI helpers use session.sh instead.
_hypr_terminal_language() {
    if [ -r "${XDG_STATE_HOME:-$HOME/.local/state}/hypr-language/terminal-environment.sh" ]; then
        . "${XDG_STATE_HOME:-$HOME/.local/state}/hypr-language/terminal-environment.sh"
    elif [ -r "${XDG_STATE_HOME:-$HOME/.local/state}/hypr-language/environment.sh" ]; then
        # Compatibility with a preference generated before terminal modes existed.
        . "${XDG_STATE_HOME:-$HOME/.local/state}/hypr-language/environment.sh"
    fi
    return 0
}
_hypr_terminal_language
