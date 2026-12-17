# Two-line Kali-inspired prompt, authored for the shared Hyprland palettes.
# Reference appearance: https://github.com/clamy54/kali-like-zsh-theme
# No plugin downloads, shell-option presets, or key bindings are installed here.
autoload -Uz add-zsh-hook vcs_info
# Also support sourcing .zshrc in a terminal that already has P10k loaded.
if (( $+functions[prompt_powerlevel9k_teardown] )); then
    prompt_powerlevel9k_teardown
fi
zmodload zsh/stat
setopt prompt_subst
zstyle ':vcs_info:*' enable git
zstyle ':vcs_info:git:*' formats '%b'
zstyle ':vcs_info:git:*' actionformats '%b|%a'
zstyle ':vcs_info:*' check-for-changes false

typeset -g _hypr_kali_signature=''
typeset -g _hypr_kali_frame='#81b3b2' _hypr_kali_accent='#2f8bfe'
typeset -g _hypr_kali_path_style='%F{default}' _hypr_kali_git_colour='#5f87af' _hypr_kali_error='#ff0000'
typeset -g _hypr_kali_git='' _hypr_kali_yazi=''

_hypr_kali_root_colours() {
    # Root never reads another user's palette or executes a user-owned helper.
    _hypr_kali_frame='#3d68b2'
    _hypr_kali_accent='#d01020'
    # The terminal's own text colour follows the theme, so it reads on light and dark.
    _hypr_kali_path_style='%F{default}'
    _hypr_kali_git_colour='#3d68b2'
    _hypr_kali_error='#d01020'
    return 0
}

_hypr_kali_colours() {
    if (( EUID == 0 )); then
        _hypr_kali_root_colours
        return 0
    fi
    local palette_file="${XDG_STATE_HOME:-$HOME/.local/state}/hypr-theme/current.json"
    local preferences_file="${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/state/appearance.json"
    local colour_helper="${XDG_CONFIG_HOME:-$HOME/.config}/hypr/theme/prompt-colors.py"
    local signature='' item output
    local -A metadata
    local -a colours
    # The helper is part of the signature: a terminal that stays open for days (herdr keeps its
    # shells running) must not keep the colours of an older helper.
    for item in "$palette_file" "$preferences_file" "$colour_helper"; do
        metadata=()
        if zstat -H metadata -- "$item" 2>/dev/null; then
            signature+="$item:$metadata[inode]:$metadata[mtime]:$metadata[size];"
        else
            signature+="$item:missing;"
        fi
    done
    [[ "$signature" == "$_hypr_kali_signature" ]] && return 0
    [[ -r "$colour_helper" ]] || return 0
    output=$(python3 "$colour_helper" "$palette_file" "$preferences_file" 2>/dev/null) || return 0
    colours=("${(@f)output}")
    (( ${#colours} == 5 )) || return 0
    # Never interpret shell code or prompt syntax read from a JSON preference.
    for item in "${colours[@]}"; do
        [[ "$item" == \#[[:xdigit:]][[:xdigit:]][[:xdigit:]][[:xdigit:]][[:xdigit:]][[:xdigit:]] || "$item" == default ]] || return 0
    done
    _hypr_kali_frame=$colours[1]
    _hypr_kali_accent=$colours[2]
    _hypr_kali_path_style="%F{$colours[3]}"
    _hypr_kali_git_colour=$colours[4]
    _hypr_kali_error=$colours[5]
    _hypr_kali_signature=$signature
    return 0
}

_hypr_kali_directory_colours() {
    local rgb=$_hypr_kali_accent
    local rule="01;38;2;$((16#${rgb[2,3]}));$((16#${rgb[4,5]}));$((16#${rgb[6,7]}))"
    [[ ":${LS_COLORS-}:" == *":di=${rule}:"* ]] && return 0
    local entry
    local -a kept
    for entry in "${(@s.:.)LS_COLORS}"; do
        [[ -n "$entry" && "$entry" != di=* ]] && kept+=("$entry")
    done
    # Preserve executable, archive, symlink and special writable-dir rules.
    kept+=("di=$rule")
    export LS_COLORS="${(j.:.)kept}"
    zstyle ':completion:*:default' list-colors "${(@s.:.)LS_COLORS}"
    return 0
}

_hypr_kali_precmd() {
    _hypr_kali_colours
    _hypr_kali_directory_colours
    vcs_info
    _hypr_kali_git=''
    if [[ -n "$vcs_info_msg_0_" ]]; then
        # Git branch names are untrusted prompt text: escape percent sequences.
        local branch="${vcs_info_msg_0_//\%/%%}"
        _hypr_kali_git="%F{${_hypr_kali_frame}}─[%F{${_hypr_kali_git_colour}}${branch}%F{${_hypr_kali_frame}}]"
    fi
    _hypr_kali_yazi="${YAZI_TERM//\%/%%}"
    local user_colour=$_hypr_kali_accent
    (( EUID == 0 )) && user_colour=$_hypr_kali_error
    PROMPT='%F{${_hypr_kali_frame}}┌──(%B%F{'"$user_colour"'}%n@%m%b%F{${_hypr_kali_frame}})─[${_hypr_kali_path_style}%~%F{${_hypr_kali_frame}}]${_hypr_kali_git}%f${_hypr_kali_yazi}%(?.. %F{${_hypr_kali_error}}×%?%f)'
    PROMPT+=$'\n''%F{${_hypr_kali_frame}}└─%B%F{'"$user_colour"'}%(#.#.$)%b%f '
    RPROMPT=''
    return 0
}

add-zsh-hook precmd _hypr_kali_precmd
_hypr_kali_precmd
