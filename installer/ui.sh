# Terminal interface of the installer: plain Bash, so it works before anything is installed.
# shellcheck shell=bash

# t "español" "English": the text in the language of the system (or --lang).
t() { if [[ $UI_LANG == es ]]; then printf '%s' "$1"; else printf '%s' "$2"; fi; }

ui_init() {
	if [[ -z ${UI_LANG:-} ]]; then
		case "${LC_ALL:-${LC_MESSAGES:-${LANG:-}}}" in es*) UI_LANG=es ;; *) UI_LANG=en ;; esac
	fi
	INTERACTIVE=0
	[[ -t 0 && -t 1 && ${TERM:-dumb} != dumb ]] && INTERACTIVE=1
	BLUE='' GREEN='' YELLOW='' RED='' DIM='' OFF=''
	if ((INTERACTIVE)) && [[ -z ${NO_COLOR:-} ]]; then
		BLUE=$'\e[34m' GREEN=$'\e[32m' YELLOW=$'\e[33m' RED=$'\e[31m' DIM=$'\e[2m' OFF=$'\e[0m'
	fi
	# The console of the installation medium has no glyphs for these.
	if [[ ${TERM:-} == linux ]]; then OK='+' BAD='x' WARN='!' DOT='-'; else OK='✓' BAD='✗' WARN='!' DOT='·'; fi
}

title() { printf '%s%s%s\n\n' "$BLUE" "$*" "$OFF"; }
say() { printf '%s\n' "$*"; }
dim() { printf '%s%s%s\n' "$DIM" "$*" "$OFF"; }
good() { printf '%s%s%s %s\n' "$GREEN" "$OK" "$OFF" "$*"; }
bad() { printf '%s%s%s %s\n' "$RED" "$BAD" "$OFF" "$*"; }
warn() { printf '%s%s%s %s\n' "$YELLOW" "$WARN" "$OFF" "$*"; }
clear_screen() { ((INTERACTIVE)) && printf '\e[H\e[2J\e[3J'; return 0; }
show_cursor() { ((INTERACTIVE)) && printf '\e[?25h'; return 0; }

# Keys pressed while something else was running must not answer the next question,
# nor show up on top of the screen.
quiet_keys() { ((INTERACTIVE)) && TTY_SAVED=$(stty -g) && stty -echo; return 0; }
restore_keys() { [[ -n ${TTY_SAVED:-} ]] && stty "$TTY_SAVED"; return 0; }
forget_keys() { while IFS= read -rsn1 -t 0.01; do :; done; }

# One key as a word: up down space enter esc, or the character itself.
read_key() {
	local key rest
	IFS= read -rsn1 key || { KEY=esc; return; }
	case "$key" in
	$'\e')
		rest=''
		IFS= read -rsn2 -t 0.05 rest || true
		case "$rest" in '[A' | 'OA') KEY=up ;; '[B' | 'OB') KEY=down ;; *) KEY=esc ;; esac
		;;
	'') KEY=enter ;;
	' ') KEY=space ;;
	*) KEY=$key ;;
	esac
}

# Cuts a line to the width of the terminal: a wrapped line would break the redraw.
fit() {
	local width=$((${COLUMNS:-80} - $2)) text=$1
	((${#text} > width && width > 1)) && text="${text:0:width-1}…"
	printf '%s' "$text"
}

# field LABEL TEXT: a two-column line that wraps between words.
field() {
	local line label=$1 pad='             '
	while IFS= read -r line; do
		printf '%s%s%s\n' "$label" "${pad:${#label}}" "$line"
		label=''
	done < <(fold -s -w "$((${COLUMNS:-80} - ${#pad} - 1))" <<<"$2")
}

# menu HEADER_FUNCTION OPTION...  ->  CHOICE (index, or -1 with Esc)
menu() {
	local header=$1 current=0 i
	shift
	local options=("$@")
	forget_keys
	while :; do
		COLUMNS=$(tput cols 2>/dev/null || echo 80)
		clear_screen
		printf '\e[?25l'
		"$header"
		for i in "${!options[@]}"; do
			if ((i == current)); then
				printf '%s> %s%s\n' "$BLUE" "$(fit "${options[i]}" 3)" "$OFF"
			else
				printf '  %s\n' "$(fit "${options[i]}" 3)"
			fi
		done
		printf '\n'
		dim "$(t '↑↓ mover · enter elegir · esc volver' '↑↓ move · enter choose · esc back')"
		read_key
		case "$KEY" in
		up | k) current=$(((current + ${#options[@]} - 1) % ${#options[@]})) ;;
		down | j) current=$(((current + 1) % ${#options[@]})) ;;
		enter) CHOICE=$current && show_cursor && return ;;
		esc | q) CHOICE=-1 && show_cursor && return ;;
		esac
	done
}

# checklist HEADER_FUNCTION NAMES STATES DETAILS (array names): toggles STATES in
# place. Fails with Esc.
checklist() {
	local header=$1 current=0 i mark all line
	local -n names=$2 states=$3 details=$4
	forget_keys
	while :; do
		COLUMNS=$(tput cols 2>/dev/null || echo 80)
		clear_screen
		printf '\e[?25l'
		"$header"
		for i in "${!names[@]}"; do
			mark='[ ]'
			((states[i])) && mark='[x]'
			line=$(fit "$mark ${names[i]}" 3)
			if ((i == current)); then printf '%s> %s%s\n' "$BLUE" "$line" "$OFF"; else printf '  %s\n' "$line"; fi
		done
		printf '\n'
		dim "$(fit "${details[current]}" 1)"
		printf '\n'
		dim "$(t '↑↓ mover · espacio marcar · a todos · enter seguir · esc volver' '↑↓ move · space mark · a all · enter continue · esc back')"
		read_key
		case "$KEY" in
		up | k) current=$(((current + ${#names[@]} - 1) % ${#names[@]})) ;;
		down | j) current=$(((current + 1) % ${#names[@]})) ;;
		space) states[current]=$((1 - states[current])) ;;
		a)
			all=1
			for i in "${!names[@]}"; do ((states[i])) || all=0; done
			for i in "${!names[@]}"; do states[i]=$((1 - all)); done
			;;
		enter) show_cursor && return 0 ;;
		esc | q) show_cursor && return 1 ;;
		esac
	done
}

# ── Progress ────────────────────────────────────────────────────────────────
# STEPS, STEP_STATE (pending running done failed) and STEP_DETAIL are kept by install.sh.
SPIN='|/-\'
SPIN_AT=0
draw_progress() {
	((INTERACTIVE)) || return 0
	local i id finished=0 total=${#STEPS[@]} filled width=36 bar='' mark name
	COLUMNS=$(tput cols 2>/dev/null || echo 80)
	for id in "${STEPS[@]}"; do [[ ${STEP_STATE[$id]} == done || ${STEP_STATE[$id]} == failed ]] && finished=$((finished + 1)); done
	filled=$((finished * width / total))
	for ((i = 0; i < width; i++)); do ((i < filled)) && bar+='█' || bar+='░'; done
	[[ ${TERM:-} == linux ]] && bar=${bar//█/#} && bar=${bar//░/.}
	printf '\e[H\e[?25l%s%s %d %s %d · %s%s\e[K\n' "$BLUE" "$(t Paso Step)" "$((finished < total ? finished + 1 : total))" "$(t de of)" "$total" "$(step_name "${CURRENT_STEP:-${STEPS[0]}}")" "$OFF"
	printf '%s%s%s  %d %%\e[K\n\e[K\n' "$BLUE" "$bar" "$OFF" "$((finished * 100 / total))"
	for id in "${STEPS[@]}"; do
		case "${STEP_STATE[$id]}" in
		done) mark="$GREEN$OK$OFF" ;;
		failed) mark="$YELLOW$WARN$OFF" ;;
		running) mark="$BLUE${SPIN:SPIN_AT:1}$OFF" ;;
		*) mark="$DIM$DOT$OFF" ;;
		esac
		name=$(step_name "$id") # printf pads by bytes and accents take two
		printf '%s %s%*s %s%s%s\e[K\n' "$mark" "$name" "$((32 - ${#name}))" '' "$DIM" "$(fit "${STEP_DETAIL[$id]:-}" 36)" "$OFF"
	done
	printf '\e[K\n'
	local from=$((${#RECENT[@]} > 3 ? ${#RECENT[@]} - 3 : 0))
	for i in "${RECENT[@]:from}"; do printf '%s%s%s %s\e[K\n' "$RED" "$BAD" "$OFF" "$(fit "$i" 3)"; done
	printf '%s%s: %s%s\e[K\n' "$DIM" "$(t Registro Log)" "${LOG/#$HOME/\~}" "$OFF"
	printf '%s%s%s\e[K\n\e[J' "$DIM" "$(t 'ctrl+c detener · podrás continuar desde aquí' 'ctrl+c stop · you can continue from here')" "$OFF"
}

detail() {
	STEP_DETAIL[$CURRENT_STEP]=$*
	if ((INTERACTIVE)); then draw_progress; else printf '  %s\n' "$*"; fi
}
