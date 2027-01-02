#!/usr/bin/env bash
# Installs this Hyprland desktop on Arch Linux or a distribution based on it.
# Run it as your user: ./install.sh   (./install.sh --help lists the options)
set -uo pipefail

ROOT=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)
CONFIG=${XDG_CONFIG_HOME:-$HOME/.config}
DATA=${XDG_DATA_HOME:-$HOME/.local/share}
CACHE=${XDG_CACHE_HOME:-$HOME/.cache}/hypr-install
STATE=${XDG_STATE_HOME:-$HOME/.local/state}/hypr-install
LOG=$STATE/registro.log
FAILURES=$STATE/fallos.txt
CHOICES=$STATE/elecciones
DONE_STEPS=$STATE/hechos
PENDING=$STATE/pendiente
PACMAN_LOCK=/var/lib/pacman/db.lck
STAMP=$(date +%Y%m%d-%H%M%S)

UI_LANG=''
ACTION=ask ASSUME_YES=0 BEFORE_LOGIN=0
GROUPS_ON=() REPOS=() ONLY_SPECS=() FAILED=() RETRYING=() RECENT=() STEPS=() SPECS=()
HAVE=() OFFICIAL=() AUR=() MISSING=()
STOP_REASON='' CURRENT_STEP='' PROGRESS_TOTAL=0 INSTALLED=0 LOG_FROM=0 KEEPALIVE='' AWAKE='' CHILD='' PLUGINS_LATER=0
declare -A STEP_STATE STEP_DETAIL

source "$ROOT/installer/ui.sh"
source "$ROOT/installer/packages.sh"
source "$ROOT/installer/steps.sh"

usage() {
	if [[ $UI_LANG == es ]]; then
		cat <<'HELP'
Uso: ./install.sh [opciones]

Sin opciones pregunta qué instalar. No cambia nada hasta que confirmas.

  --simular             Mostrar lo que haría, sin cambiar nada
  --continuar           Seguir una instalación que se quedó a medias
  --fallos              Ver qué no se instaló la última vez, y por qué
  --reintentar          Instalar solo lo que falló
  --si                  Instalar lo recomendado sin preguntar
  --grupos a,b          Con --si o --simular: qué grupos instalar
  --repos a,b           Con --si o --simular: archlinuxcn, blackarch o ninguno
  --antes-de-entrar     Dejar para el primer inicio de sesión lo que tarda o la necesita
  --idioma es|en        Idioma de los mensajes
  --ayuda               Esta ayuda

Grupos:
HELP
	else
		cat <<'HELP'
Usage: ./install.sh [options]

Without options it asks what to install. Nothing changes until you confirm.

  --simulate            Show what it would do, without changing anything
  --resume              Continue an installation that was left halfway
  --failed              See what was not installed last time, and why
  --retry               Install only what failed
  --yes                 Install the recommended set without asking
  --groups a,b          With --yes or --simulate: which groups to install
  --repos a,b           With --yes or --simulate: archlinuxcn, blackarch or none
  --before-login        Leave for the first login what is slow or needs it
  --lang es|en          Language of the messages
  --help                This help

Groups:
HELP
	fi
	local group
	for group in "${GROUPS_ALL[@]}"; do printf '  %-20s  %s\n' "$group" "$(group_detail "$group")"; done
}

die() { show_cursor; printf '%s%s%s %s\n' "$RED" "$BAD" "$OFF" "$*" >&2; exit 1; }

split_list() { local IFS=', '; read -ra SPLIT <<<"$1"; }

parse_options() {
	local groups='' repos='' name option
	GIVEN_GROUPS=0 GIVEN_REPOS=0
	# The language first: it decides how every other message reads.
	for ((option = 1; option < $#; option++)); do
		[[ ${!option} == --lang || ${!option} == --idioma ]] && { name=$((option + 1)); UI_LANG=${!name}; }
	done
	[[ -z $UI_LANG || $UI_LANG == es || $UI_LANG == en ]] || UI_LANG=en
	ui_init
	while (($#)); do
		case "$1" in
		--simulate | --simular) ACTION=simulate ;;
		--resume | --continuar) ACTION=resume ;;
		--retry | --reintentar) ACTION=retry ;;
		--failed | --fallos) ACTION=failed ;;
		--yes | --si | --sí) ASSUME_YES=1 ;;
		--before-login | --antes-de-entrar) BEFORE_LOGIN=1 ;;
		--groups | --grupos | --repos | --lang | --idioma)
			(($# > 1)) || die "$(t "Falta el valor de $1" "$1 needs a value")"
			case "$1" in
			--groups | --grupos) groups=$2 GIVEN_GROUPS=1 ;;
			--repos) repos=$2 GIVEN_REPOS=1 ;;
			esac
			shift
			;;
		--help | --ayuda | -h) usage && exit 0 ;;
		*) die "$(t "Opción desconocida: $1. Mira ./install.sh --ayuda" "Unknown option: $1. See ./install.sh --help")" ;;
		esac
		shift
	done
	default_choices
	if ((GIVEN_GROUPS)); then
		split_list "$groups"
		GROUPS_ON=()
		for name in "${SPLIT[@]}"; do
			[[ $name == none || $name == ninguno ]] && continue
			[[ " ${GROUPS_ALL[*]} " == *" $name "* ]] || die "$(t "No hay ningún grupo «$name». Mira ./install.sh --ayuda" "There is no group '$name'. See ./install.sh --help")"
			GROUPS_ON+=("$name")
		done
	fi
	if ((GIVEN_REPOS)); then
		split_list "$repos"
		REPOS=()
		for name in "${SPLIT[@]}"; do
			case "$name" in
			archlinuxcn | blackarch) REPOS+=("$name") ;;
			none | ninguno) ;;
			*) die "$(t "No conozco el repositorio «$name»" "I do not know the repository '$name'")" ;;
			esac
		done
	fi
}

default_choices() {
	local group
	GROUPS_ON=() REPOS=(archlinuxcn)
	for group in "${GROUPS_ALL[@]}"; do (($(group_default "$group"))) && GROUPS_ON+=("$group"); done
	return 0
}

# ── State on disk ───────────────────────────────────────────────────────────
save_choices() {
	mkdir -p -- "$STATE"
	printf 'groups=%s\nrepos=%s\n' "${GROUPS_ON[*]}" "${REPOS[*]}" >"$CHOICES"
}

load_choices() {
	local key value
	[[ -f $CHOICES ]] || return 1
	while IFS='=' read -r key value; do
		case "$key" in
		groups) read -ra GROUPS_ON <<<"$value" ;;
		repos) read -ra REPOS <<<"$value" ;;
		esac
	done <"$CHOICES"
}

# fail KIND ID REASON: KIND is package, task or repo.
fail() {
	local row
	row=$(printf '%s\t%s\t%s\t%s' "$1" "$2" "$3" "$CURRENT_STEP")
	[[ $'\n'"$(printf '%s\n' "${FAILED[@]}")" == *$'\n'"$1"$'\t'"$2"$'\t'* ]] && return 0
	FAILED+=("$row")
	RECENT+=("${2%% |*}: $(reason_text "$3")")
	((INTERACTIVE)) || printf '  %s %s\n' "$BAD" "${RECENT[-1]}"
	printf '!! %s %s: %s\n' "$1" "$2" "$3" >>"$LOG"
	save_failures
}

# What is being retried stays in the file until the end: stopping halfway must not
# lose it.
save_failures() {
	local row kind id rows=("${FAILED[@]}")
	for row in "${RETRYING[@]}"; do
		IFS=$'\t' read -r kind id _ <<<"$row"
		[[ $'\n'"$(printf '%s\n' "${FAILED[@]}")" == *$'\n'"$kind"$'\t'"$id"$'\t'* ]] || rows+=("$row")
	done
	if ((${#rows[@]})); then printf '%s\n' "${rows[@]}" >"$FAILURES"; else rm -f -- "$FAILURES"; fi
}

# A step that runs again will say again what fails.
forget_failures_of() {
	local row kept=()
	for row in "${FAILED[@]}"; do [[ $row == *$'\t'"$1" ]] || kept+=("$row"); done
	((${#kept[@]} == ${#FAILED[@]})) && return
	FAILED=("${kept[@]}")
	save_failures
}

load_failures() {
	FAILED=()
	[[ -s $FAILURES ]] && mapfile -t FAILED <"$FAILURES"
	((${#FAILED[@]}))
}

print_failures() {
	local row kind id reason step note
	load_specs "${GROUPS_ALL[@]}"
	for row in "${FAILED[@]}"; do
		IFS=$'\t' read -r kind id reason step <<<"$row"
		note=''
		if [[ $kind == package ]]; then
			if [[ -n ${CORE[$id]:-} ]]; then
				note=" ${RED}$(t 'imprescindible: el escritorio no arrancará bien sin él' 'required: the desktop will not start properly without it')$OFF"
			else
				note=" $DIM($(group_name "${GROUP_OF[$id]:-essential}"))$OFF"
			fi
		elif [[ $kind == repo ]]; then
			note=" $DIM($(t repositorio repository))$OFF"
		else
			note=" $DIM($(step_name "$step"))$OFF"
		fi
		bad "${id%% |*}: $(reason_text "$reason")$note"
	done
}

# ── Running commands ────────────────────────────────────────────────────────
# Bash itself knows: /proc shows other numbers inside arch-chroot, where
# archlinux-installer runs this.
child_runs() { [[ -n $CHILD ]] && jobs -rp | grep -qx "$CHILD"; }

# run COMMAND...: writes to the log and keeps the screen alive meanwhile.
run() {
	local status count
	printf '\n$ %s\n' "$*" >>"$LOG"
	LOG_FROM=$(stat -c %s -- "$LOG")
	if ((!INTERACTIVE)); then
		PATH="$CACHE/bin:$PATH" LC_ALL=C.UTF-8 "$@" >>"$LOG" 2>&1 </dev/null 9>&-
		return
	fi
	PATH="$CACHE/bin:$PATH" LC_ALL=C.UTF-8 "$@" >>"$LOG" 2>&1 </dev/null 9>&- &
	CHILD=$!
	while child_runs; do
		SPIN_AT=$(((SPIN_AT + 1) % 4))
		if ((PROGRESS_TOTAL)); then
			count=$(tail -c "+$((LOG_FROM + 1))" "$LOG" | grep -cE '^(installing|upgrading|reinstalling) ')
			((count)) && STEP_DETAIL[$CURRENT_STEP]="$(t "instalando, $count listos" "installing, $count ready")" || STEP_DETAIL[$CURRENT_STEP]="$(t "descargando $PROGRESS_TOTAL" "downloading $PROGRESS_TOTAL")"
		fi
		draw_progress
		sleep 0.2
	done
	wait "$CHILD"
	status=$?
	CHILD=''
	return $status
}

# The programs it calls find this "sudo" first. Theirs must not ask: nobody would see
# the question, and three failures lock the user out. Nor forget the password, as
# hyprpm does after each order ("sudo -k"), because the next one still needs it.
quiet_sudo() {
	local real
	real=$(command -v sudo)
	mkdir -p -- "$CACHE/bin"
	printf '#!/bin/sh\ncase "$*" in -k | -K) exit 0 ;; esac\nexec %s -n "$@"\n' "$real" >"$CACHE/bin/sudo"
	chmod +x "$CACHE/bin/sudo"
}

# Building takes longer than the computer waits before locking or sleeping.
stay_awake() {
	systemd-inhibit --what=idle:sleep --who='hyprland-dotfiles' --why='Installing' sleep infinity &>/dev/null 9>&- &
	AWAKE=$!
}

stop_keepalive() {
	[[ -n $KEEPALIVE ]] && kill "$KEEPALIVE" 2>/dev/null
	[[ -n $AWAKE ]] && kill "$AWAKE" 2>/dev/null
	KEEPALIVE='' AWAKE=''
}

end_tree() {
	local child
	for child in $(pgrep -P "$1"); do end_tree "$child"; done
	kill "$1" 2>/dev/null
}

# A lock without a package manager behind is what a power cut leaves.
check_lock() {
	[[ -e $PACMAN_LOCK ]] || return 0
	if pgrep -x 'pacman|yay|paru|pamac|pamac-daemon|packagekitd|octopi' >/dev/null; then
		die "$(t 'Hay otro programa instalando paquetes. Espera a que termine y vuelve a empezar' 'Another program is installing packages. Wait for it to finish and start again')"
	fi
	sudo rm -f -- "$PACMAN_LOCK"
}

cleanup() {
	stop_keepalive
	show_cursor
	restore_keys
}

interrupted() {
	trap '' INT TERM
	clear_screen
	if child_runs; then
		say "$(t 'Deteniendo; espera a que termine el paquete en curso…' 'Stopping; wait for the current package to finish…')"
		# Killing pacman in the middle would leave a half-installed package and its
		# lock. Ctrl+C already told it to stop: anything else is ended here.
		while child_runs; do
			[[ -e $PACMAN_LOCK ]] || end_tree "$CHILD"
			sleep 0.3
		done
	fi
	warn "$(t 'Detenido. Para seguir desde aquí: ./install.sh --continuar' 'Stopped. To continue from here: ./install.sh --resume')"
	exit 130
}

ask_password() {
	sudo -n true 2>/dev/null || { say "$(t 'Tu contraseña, una sola vez:' 'Your password, only once:')" && sudo -v; } || die "$(t 'Hace falta sudo para instalar paquetes' 'sudo is needed to install packages')"
	sudo -n true 2>/dev/null || die "$(t 'Tu sudo pide la contraseña en cada orden (timestamp_timeout=0) y la instalación se detendría a cada paso. Cámbialo mientras instalas' 'Your sudo asks for the password every time (timestamp_timeout=0), which would stop the installation at each step. Change it while you install')"
	while sleep 50; do sudo -n true 2>/dev/null || exit; done 9>&- &
	KEEPALIVE=$!
}

run_steps() {
	local id status
	STEPS=("$@")
	for id in "${STEPS[@]}"; do
		STEP_STATE[$id]=pending STEP_DETAIL[$id]=''
		[[ $ACTION != retry && $id != check ]] && grep -qsx "$id" "$DONE_STEPS" && STEP_STATE[$id]=done
	done
	trap interrupted INT TERM
	clear_screen
	for id in "${STEPS[@]}"; do
		[[ ${STEP_STATE[$id]} == done ]] && continue
		CURRENT_STEP=$id
		STEP_STATE[$id]=running
		forget_failures_of "$id"
		local before=${#FAILED[@]}
		((INTERACTIVE)) || printf '%s\n' "$(step_name "$id")"
		draw_progress
		"step_$id"
		status=$?
		if ((status == 2)) || [[ $id == place && $status != 0 ]]; then
			STEP_STATE[$id]=failed
			draw_progress
			stop_keepalive
			show_cursor
			printf '\n'
			die "${STOP_REASON:-$(t "No se pudo copiar la configuración. Mira $LOG" "The configuration could not be copied. See $LOG")}"
		fi
		if ((status != 0 || ${#FAILED[@]} > before)); then STEP_STATE[$id]=failed; else STEP_STATE[$id]=done; fi
		# A step with failures counts as done: --retry is for those.
		[[ $ACTION == retry ]] || echo "$id" >>"$DONE_STEPS"
		draw_progress
	done
	CURRENT_STEP=''
	trap - INT TERM
	stop_keepalive
	show_cursor
}

# ── Screens ─────────────────────────────────────────────────────────────────
distribution() { (. /etc/os-release 2>/dev/null && printf '%s' "${PRETTY_NAME:-$NAME}"); }

screen_home() {
	title "$(t 'Configuración de Hyprland de lethc' "lethc's Hyprland configuration")"
	good "$(t Sistema System)      $(distribution)"
	((ONLINE)) && good "$(t 'Internet     conectado' 'Internet    connected')" || bad "$(t 'Internet     sin conexión' 'Internet    not connected')"
	((FREE_GB >= 15)) && good "$(t "Espacio      $FREE_GB GB libres" "Space       $FREE_GB GB free")" || warn "$(t "Espacio      $FREE_GB GB libres; lo recomendado pide unos 15" "Space       $FREE_GB GB free; the recommended set needs about 15")"
	if [[ -e $CONFIG/hypr && ! $ROOT -ef $CONFIG/hypr ]]; then
		warn "$(t 'Ya tienes una configuración en ~/.config/hypr' 'You already have a configuration in ~/.config/hypr')"
		dim "  $(t 'Se guardará una copia antes de cambiar nada.' 'A copy is kept before changing anything.')"
	fi
	printf '\n'
	say "$(t '¿Qué quieres hacer?' 'What do you want to do?')"
}

screen_groups() {
	title "$(t '¿Qué quieres instalar?' 'What do you want to install?')"
	dim "$(t 'Lo esencial va siempre: Hyprland, la barra, el buscador, audio y fuentes.' 'The essential always goes: Hyprland, the bar, the search, audio and fonts.')"
	printf '\n'
}

choose_groups() {
	local group
	G_NAMES=() G_STATES=() G_DETAILS=()
	for group in "${GROUPS_ALL[@]}"; do
		G_NAMES+=("$(group_name "$group")")
		G_DETAILS+=("$(group_detail "$group")")
		chosen "$group" && G_STATES+=(1) || G_STATES+=(0)
	done
	checklist screen_groups G_NAMES G_STATES G_DETAILS || return 1
	GROUPS_ON=()
	for group in "${!GROUPS_ALL[@]}"; do ((G_STATES[group])) && GROUPS_ON+=("${GROUPS_ALL[group]}"); done
	return 0
}

screen_repos() {
	title "$(t '¿Añado algún repositorio?' 'Shall I add any repository?')"
	dim "$(t 'Son de terceros y opcionales: sus paquetes no los revisa Arch Linux.' 'They are third-party and optional: Arch Linux does not review their packages.')"
	printf '\n'
}

choose_repos() {
	local i ids=()
	R_NAMES=() R_STATES=() R_DETAILS=()
	if ! repo_enabled archlinuxcn; then
		ids+=(archlinuxcn)
		R_NAMES+=("archlinuxcn   $(t 'paquetes de AUR ya compilados' 'AUR packages already built')")
		R_DETAILS+=("$(t 'Trae la fuente Maple Mono y yay. Sin él, se compilan desde AUR.' 'Brings the Maple Mono font and yay. Without it they are built from the AUR.')")
	fi
	if ! repo_enabled blackarch; then
		ids+=(blackarch)
		R_NAMES+=("BlackArch     $(t 'herramientas de seguridad' 'security tools')")
		R_DETAILS+=("$(t 'Solo añade el repositorio; no instala ninguna herramienta.' 'Only adds the repository; it does not install any tool.')")
	fi
	((${#ids[@]})) || return 0
	for i in "${ids[@]}"; do [[ " ${REPOS[*]} " == *" $i "* ]] && R_STATES+=(1) || R_STATES+=(0); done
	checklist screen_repos R_NAMES R_STATES R_DETAILS || return 1
	REPOS=()
	for i in "${!ids[@]}"; do ((R_STATES[i])) && REPOS+=("${ids[i]}"); done
	return 0
}

print_summary() {
	local group names=() spec new=()
	for group in "${GROUPS_ON[@]}"; do names+=("$(group_name "$group")"); done
	for group in "${REPOS[@]}"; do repo_enabled "$group" || new+=("$group"); done
	title "$(t 'Esto es lo que voy a hacer' 'This is what I am going to do')"
	good "$(t "Ya tienes ${#HAVE[@]} de los ${#SPECS[@]} paquetes" "You already have ${#HAVE[@]} of the ${#SPECS[@]} packages")"
	good "$(t "Instalar ${#OFFICIAL[@]} de los repositorios y ${#AUR[@]} de AUR" "Install ${#OFFICIAL[@]} from the repositories and ${#AUR[@]} from the AUR")"
	for spec in "${MISSING[@]}"; do bad "${spec%% |*}: $(t 'ya no existe; lo omito' 'no longer exists; I skip it')"; done
	printf '\n'
	local list
	printf -v list ', %s' "${names[@]}"
	((${#names[@]})) || list=''
	field "$(t Grupos Groups)" "$(t Esencial Essential)$list"
	field "$(t Repositorios Repositories)" "${new[*]:-$(t 'ninguno nuevo' 'none new')}"
	field "$(t Sistema System)" "$(t 'se actualiza entero antes de instalar' 'fully updated before installing')"
	field "$(t 'Tus archivos' 'Your files')" "$(t 'los que cambien se guardan como .backup-FECHA' 'the ones replaced are kept as .backup-DATE')"
	[[ ${SHELL:-} == */zsh ]] || field "$(t Terminal Terminal)" "$(t 'zsh pasa a ser tu intérprete' 'zsh becomes your shell')"
	if chosen personal; then warn "$(t 'El perfil personal pone el nombre y el correo de lethc en tus commits' "The personal profile puts lethc's name and email in your commits")"; fi
	((${#AUR[@]})) && dim "$(t 'Los paquetes de AUR los mantienen usuarios y se instalan sin revisarlos uno a uno.' 'AUR packages are maintained by users and installed without reviewing each one.')"
	printf '\n'
}

make_plan() {
	say "$(t 'Revisando los nombres de los paquetes…' 'Checking the names of the packages…')"
	load_specs "${GROUPS_ON[@]}"
	resolve "${SPECS[@]}" || die "$(t 'AUR no responde, así que no sé qué paquetes existen. Prueba en unos minutos' 'The AUR does not answer, so I cannot tell which packages exist. Try in a few minutes')"
}

screen_summary() { print_summary; say "$(t 'Te pediré la contraseña una vez. Después no hay más preguntas. ¿Empiezo?' 'I will ask for the password once. After that, no more questions. Shall I start?')"; }

screen_end() {
	if ((${#FAILED[@]})); then
		title "$(t 'Instalación terminada, con cosas pendientes' 'Installation finished, with something left')"
	else
		title "$(t 'Hyprland está listo' 'Hyprland is ready')"
	fi
	good "$(t "$INSTALLED de ${#CHECKED[@]} paquetes instalados" "$INSTALLED of ${#CHECKED[@]} packages installed")"
	if ((${#FAILED[@]})); then
		print_failures
		printf '\n'
		dim "$(t 'Para verlo otra vez:   ./install.sh --fallos' 'To see it again:     ./install.sh --failed')"
		dim "$(t 'Para reintentarlo:     ./install.sh --reintentar' 'To try it again:     ./install.sh --retry')"
	fi
	[[ -e $PENDING ]] && warn "$(t 'Los plugins se instalan solos la primera vez que entres en Hyprland' 'The plugins install themselves the first time you enter Hyprland')"
	[[ -s $STATE/backups.txt ]] && dim "$(t 'Copias de lo anterior: ' 'Previous files:      ')${STATE/#$HOME/\~}/backups.txt"
	printf '\n'
	dim "$(t 'Super + Espacio abre el buscador y Super + Enter la terminal.' 'Super + Space opens the search and Super + Enter the terminal.')"
	printf '\n'
}

finish() {
	CHECKED=("${SPECS[@]}")
	[[ $ACTION == retry && $PLUGINS_LATER == 0 ]] || rm -f -- "$PENDING"
	((PLUGINS_LATER)) && leave_for_login plugins
	clear_screen
	if ((!INTERACTIVE || ASSUME_YES)); then
		screen_end
		((${#FAILED[@]} == 0))
		exit
	fi
	local options actions
	while :; do
		options=("$(t Salir Exit)") actions=(exit)
		((${#FAILED[@]})) && options+=("$(t 'Reintentar lo que falló' 'Try again what failed')") actions+=(retry)
		options+=("$(t 'Ver el registro' 'See the log')" "$(t 'Reiniciar el equipo' 'Restart the computer')") actions+=(log reboot)
		menu screen_end "${options[@]}"
		((CHOICE < 0)) && CHOICE=0
		case "${actions[CHOICE]}" in
		exit) clear_screen; screen_end; ((${#FAILED[@]} == 0)); exit ;;
		retry) cleanup; exec "$ROOT/install.sh" --retry --lang "$UI_LANG" ;;
		log) "${PAGER:-less}" +G "$LOG" ;;
		reboot) systemctl reboot ;;
		esac
	done
}

# ── Actions ─────────────────────────────────────────────────────────────────
check_system() {
	((EUID != 0)) || die "$(t 'Ejecútalo con tu usuario, sin sudo: la contraseña se pide cuando hace falta' 'Run it as your user, without sudo: it asks for the password when needed')"
	command -v pacman >/dev/null || die "$(t 'Solo funciona en Arch Linux y distribuciones basadas en ella' 'It only works on Arch Linux and distributions based on it')"
	[[ $(uname -m) == x86_64 ]] || die "$(t 'Solo está preparado para equipos x86_64' 'It is only prepared for x86_64 computers')"
	command -v sudo >/dev/null || die "$(t 'Falta sudo' 'sudo is missing')"
	command -v curl >/dev/null || die "$(t 'Falta curl' 'curl is missing')"
	ONLINE=0
	curl -fsI --max-time 10 https://archlinux.org >/dev/null 2>&1 && ONLINE=1
	FREE_GB=$(df --output=avail -BG -- "$HOME" | tail -1 | tr -dc 0-9)
}

start() {
	((ONLINE)) || die "$(t 'No hay conexión a internet' 'There is no internet connection')"
	mkdir -p -- "$STATE" "$CACHE"
	# Two at once break each other: hyprpm and yay share their build folders.
	exec 9>"$STATE/.lock"
	flock -n 9 || die "$(t 'Ya hay otra instalación en marcha' 'Another installation is already running')"
	case "$1" in
	new)
		: >"$LOG"
		rm -f -- "$DONE_STEPS" "$FAILURES" "$STATE/backups.txt"
		FAILED=()
		save_choices
		;;
	resume) load_failures ;;
	esac
	ask_password
	quiet_sudo
	check_lock
	stay_awake
}

# leave_for_login STEP...: installer/first-login continues with these and with the
# ones that did not run.
leave_for_login() {
	local id
	for id in "$@" check; do sed -i "/^$id\$/d" "$DONE_STEPS"; done
	: >"$PENDING"
}

install_all() {
	start "$1"
	if ((BEFORE_LOGIN)); then
		run_steps place repos official links services
		leave_for_login links services
		say "$(t 'El resto se instala al iniciar sesión.' 'The rest is installed on the first login.')"
		exit 0
	fi
	run_steps "${STEPS_ALL[@]}"
	finish
}

retry() {
	local row kind id step steps=() wanted=()
	load_failures || { good "$(t 'No quedó nada pendiente' 'Nothing was left to do')"; exit 0; }
	load_choices || default_choices
	start retry
	for row in "${FAILED[@]}"; do
		IFS=$'\t' read -r kind id _ step <<<"$row"
		if [[ $kind == package ]]; then
			ONLY_SPECS+=("$id")
			wanted+=(official helper aur)
		else
			wanted+=("$step")
		fi
	done
	# With only steps left, no package has to be looked at.
	for step in "${STEPS_ALL[@]}"; do [[ " ${wanted[*]} " == *" $step "* ]] && steps+=("$step"); done
	RETRYING=("${FAILED[@]}")
	FAILED=()
	run_steps "${steps[@]}" check
	finish
}

interactive() {
	local options actions
	while :; do
		options=("$(t 'Instalar lo recomendado' 'Install the recommended set')" "$(t 'Elegir qué instalar' 'Choose what to install')" "$(t 'Simular, sin cambiar nada' 'Simulate, without changing anything')")
		actions=(recommended choose simulate)
		if [[ -s $CHOICES && -s $DONE_STEPS ]] && ! grep -qx check "$DONE_STEPS"; then
			options=("$(t 'Continuar la instalación anterior' 'Continue the previous installation')" "${options[@]}") actions=(resume "${actions[@]}")
		fi
		[[ -s $FAILURES ]] && options+=("$(t 'Reintentar lo que falló' 'Try again what failed')") actions+=(retry)
		options+=("$(t Salir Exit)") actions+=(exit)
		menu screen_home "${options[@]}"
		((CHOICE < 0)) && exit 0
		case "${actions[CHOICE]}" in
		resume) ACTION=resume; load_choices; clear_screen; install_all resume ;;
		retry) ACTION=retry; clear_screen; retry ;;
		recommended) default_choices ;;
		choose) choose_groups || continue ;;
		simulate)
			choose_groups || continue
			choose_repos || continue
			clear_screen
			make_plan
			clear_screen
			simulate
			exit 0
			;;
		exit) exit 0 ;;
		esac
		choose_repos || continue
		clear_screen
		((ONLINE)) || die "$(t 'No hay conexión a internet' 'There is no internet connection')"
		make_plan
		menu screen_summary "$(t 'Sí, instalar' 'Yes, install')" "$(t 'Cambiar algo' 'Change something')" "$(t Salir Exit)"
		case "$CHOICE" in
		0) clear_screen; ACTION=install; install_all new ;;
		2) exit 0 ;;
		esac
	done
}

simulate() {
	print_summary
	((${#OFFICIAL[@]})) && say "$(t 'De los repositorios:' 'From the repositories:')" && printf '%s ' "${OFFICIAL[@]}" | fold -sw 78 | sed 's/^/  /' && printf '\n\n'
	((${#AUR[@]})) && say "$(t 'De AUR:' 'From the AUR:')" && printf '%s ' "${AUR[@]}" | fold -sw 78 | sed 's/^/  /' && printf '\n\n'
	good "$(t 'Simulación: no se ha cambiado nada' 'Simulation: nothing was changed')"
}

main() {
	parse_options "$@"
	trap cleanup EXIT
	quiet_keys
	if [[ $ACTION == failed ]]; then
		load_failures || { good "$(t 'No quedó nada pendiente' 'Nothing was left to do')"; exit 0; }
		print_failures
		printf '\n'
		dim "$(t 'Para reintentarlo: ./install.sh --reintentar' 'To try it again: ./install.sh --retry')"
		exit 0
	fi
	check_system
	case "$ACTION" in
	simulate) ((ONLINE)) || die "$(t 'No hay conexión a internet' 'There is no internet connection')"; make_plan; simulate ;;
	resume)
		load_choices || die "$(t 'No hay ninguna instalación a medias' 'There is no installation left halfway')"
		load_failures || true
		install_all resume
		;;
	retry) retry ;;
	*)
		if ((ASSUME_YES)); then
			((ONLINE)) || die "$(t 'No hay conexión a internet' 'There is no internet connection')"
			ACTION=install
			install_all new
		fi
		((INTERACTIVE)) || die "$(t 'Hace falta una terminal para preguntar. Sin preguntas: ./install.sh --si' 'A terminal is needed to ask. Without questions: ./install.sh --yes')"
		interactive
		;;
	esac
}

main "$@"
