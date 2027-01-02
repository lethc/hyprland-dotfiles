# What the installer does, step by step. Every step can run again safely.
# shellcheck shell=bash

STEPS_ALL=(place repos official helper aur links themes services plugins check)

step_name() {
	case "$1" in
	place) t 'Carpeta de la configuración' 'Configuration folder' ;;
	repos) t 'Repositorios y actualización' 'Repositories and update' ;;
	official) t 'Paquetes oficiales' 'Official packages' ;;
	helper) t 'Ayudante de AUR' 'AUR helper' ;;
	aur) t 'Paquetes de AUR' 'AUR packages' ;;
	links) t 'Enlaces de configuración' 'Configuration links' ;;
	themes) t 'Fuentes, temas e iconos' 'Fonts, themes and icons' ;;
	plugins) t 'Plugins de Hyprland' 'Hyprland plugins' ;;
	services) t 'Servicios y sesión' 'Services and session' ;;
	check) t 'Comprobación final' 'Final check' ;;
	esac
}

chosen() { [[ " ${GROUPS_ON[*]} " == *" $1 "* ]]; }

# ── Folder ──────────────────────────────────────────────────────────────────
# The configuration refers to itself as ~/.config/hypr. From any other folder, a
# copy goes there and the previous ~/.config/hypr is kept under another name.
step_place() {
	local target="$CONFIG/hypr"
	if [[ "$ROOT" -ef "$target" ]]; then
		detail "$(t 'ya está en su sitio' 'already in place')"
		return 0
	fi
	mkdir -p -- "$CONFIG"
	set_aside "$target" || return 1
	detail "$(t 'copiando…' 'copying…')"
	run cp -a -- "$ROOT" "$target" || return 1
	ROOT=$target
	detail '~/.config/hypr'
}

# ── Repositories ────────────────────────────────────────────────────────────
add_archlinuxcn() {
	repo_enabled archlinuxcn && return 0
	local backup
	backup="/etc/pacman.conf.$STAMP"
	sudo cp -n /etc/pacman.conf "$backup" || return 1
	printf '\n[archlinuxcn]\nServer = https://repo.archlinuxcn.org/$arch\n' | sudo tee -a /etc/pacman.conf >/dev/null || return 1
	if sudo pacman -Sy --noconfirm; then
		sudo pacman -S --needed --noconfirm archlinuxcn-keyring && return 0
		# New installations do not trust yet the packager who signs the keyring, whose
		# key comes with archlinux-keyring. This is the step archlinuxcn documents.
		sudo pacman-key --lsign-key farseerfc@archlinux.org &&
			sudo pacman -S --needed --noconfirm archlinuxcn-keyring && return 0
	fi
	# Half configured, it would make every later pacman fail.
	sudo cp "$backup" /etc/pacman.conf
	return 1
}

# The checksum BlackArch publishes in https://blackarch.org/downloads.html
BLACKARCH_SHA256=dc0737cc75d64d03e9ec2212f989f17cdcf0162c2db5980e256093e293abfb8b
add_blackarch() {
	repo_enabled blackarch && return 0
	local folder status
	folder=$(mktemp -d) || return 1
	curl -fsSL --retry 2 --max-time 60 https://blackarch.org/strap.sh -o "$folder/strap.sh" || { rm -rf "$folder"; return 1; }
	if ! sha256sum --check --status <<<"$BLACKARCH_SHA256  $folder/strap.sh"; then
		echo 'strap.sh does not match the known checksum: not running it'
		rm -rf "$folder"
		return 3
	fi
	# Without a terminal it does not stop to ask about the upgrade, which comes later.
	sudo env TERM="${TERM:-xterm}" setsid -w bash "$folder/strap.sh"
	status=$?
	rm -rf "$folder"
	((status == 0)) && repo_enabled blackarch
}

step_repos() {
	local status
	detail "$(t 'claves de Arch' 'Arch keys')"
	run sudo pacman -Sy --needed --noconfirm archlinux-keyring || true
	if [[ " ${REPOS[*]} " == *' archlinuxcn '* ]]; then
		detail archlinuxcn
		run add_archlinuxcn || fail repo archlinuxcn "$(reason_from_log "$LOG_FROM")"
	fi
	if [[ " ${REPOS[*]} " == *' blackarch '* ]]; then
		detail BlackArch
		run add_blackarch
		status=$?
		((status == 3)) && fail repo blackarch changed
		((status != 0 && status != 3)) && fail repo blackarch "$(reason_from_log "$LOG_FROM")"
	fi
	# Installing on top of an outdated system is what breaks an Arch: update first.
	detail "$(t 'actualizando el sistema…' 'updating the system…')"
	if ! run sudo pacman -Syu --noconfirm; then
		STOP_REASON=$(t "No se pudo actualizar el sistema. Ejecuta «sudo pacman -Syu», resuelve lo que diga y vuelve con ./install.sh --continuar" "The system could not be updated. Run 'sudo pacman -Syu', solve what it says and come back with ./install.sh --resume")
		return 2
	fi
	detail ''
}

# ── Packages ────────────────────────────────────────────────────────────────
refresh_plan() {
	load_specs "${GROUPS_ON[@]}"
	((${#ONLY_SPECS[@]})) && SPECS=("${ONLY_SPECS[@]}")
	resolve "${SPECS[@]}"
}

install_official() {
	local name total=$#
	(($#)) || { detail "$(t 'nada que instalar' 'nothing to install')"; return 0; }
	# All at once is much faster. If one of them stops the group, one by one.
	PROGRESS_TOTAL=$total
	detail "$total"
	run sudo pacman -S --needed --noconfirm -- "$@"
	local status=$?
	PROGRESS_TOTAL=0
	if ((status == 0)); then
		detail "$total $(t de of) $total"
		return 0
	fi
	local at=0
	for name in "$@"; do
		at=$((at + 1))
		detail "$at $(t de of) $total   $name"
		run sudo pacman -S --needed --noconfirm -- "$name" || fail package "${SPEC_OF[$name]:-$name}" "$(reason_from_log "$LOG_FROM")"
	done
	detail "$total $(t revisados checked)"
}

step_official() {
	local spec
	detail "$(t 'buscando los paquetes…' 'looking for the packages…')"
	if ! refresh_plan; then
		STOP_REASON=$(t 'AUR no responde. Prueba más tarde con ./install.sh --continuar' 'The AUR does not answer. Try later with ./install.sh --resume')
		return 2
	fi
	for spec in "${MISSING[@]}"; do fail package "$spec" missing; done
	install_official "${OFFICIAL[@]}"
}

step_helper() {
	local folder
	for AUR_HELPER in yay paru; do
		command -v "$AUR_HELPER" >/dev/null && { detail "$AUR_HELPER"; return 0; }
	done
	AUR_HELPER=yay
	detail "$(t 'instalando yay…' 'installing yay…')"
	if pacman -Si yay &>/dev/null && run sudo pacman -S --needed --noconfirm yay; then
		detail yay
		return 0
	fi
	folder=$(mktemp -d) || return 1
	run git clone --depth 1 https://aur.archlinux.org/yay-bin.git "$folder/yay-bin" &&
		run bash -c 'cd -- "$1" && makepkg -si --noconfirm' _ "$folder/yay-bin"
	local status=$?
	rm -rf -- "$folder"
	if ((status != 0)); then
		fail task yay "$(reason_from_log "$LOG_FROM")"
		AUR_HELPER=
		return 1
	fi
	detail yay
}

step_aur() {
	local name at=0 total
	detail "$(t 'buscando los paquetes…' 'looking for the packages…')"
	if ! refresh_plan; then
		STOP_REASON=$(t 'AUR no responde. Prueba más tarde con ./install.sh --continuar' 'The AUR does not answer. Try later with ./install.sh --resume')
		return 2
	fi
	# With rustup just installed there is no compiler yet, and some packages need it.
	if command -v rustup >/dev/null && ! rustup default &>/dev/null; then
		detail Rust
		run rustup default stable || fail task rust "$(reason_from_log "$LOG_FROM")"
	fi
	total=${#AUR[@]}
	((total)) || { detail "$(t 'nada que instalar' 'nothing to install')"; return 0; }
	for AUR_HELPER in yay paru ''; do [[ -z $AUR_HELPER ]] || command -v "$AUR_HELPER" >/dev/null && break; done
	if [[ -z $AUR_HELPER ]]; then
		for name in "${AUR[@]}"; do fail package "${SPEC_OF[$name]}" other; done
		return 1
	fi
	for name in "${AUR[@]}"; do
		at=$((at + 1))
		detail "$at $(t de of) $total   $name"
		run "$AUR_HELPER" -S --needed --noconfirm --sudoloop -- "$name" ||
			fail package "${SPEC_OF[$name]}" "$(reason_from_log "$LOG_FROM")"
	done
	detail "$total $(t revisados checked)"
}

# ── Links ───────────────────────────────────────────────────────────────────
# Moves what is there to NAME.backup-DATE. Nothing of the user is deleted.
set_aside() {
	local path=$1 backup n=0
	[[ -e $path || -L $path ]] || return 0
	backup="$path.backup-$STAMP"
	while [[ -e $backup || -L $backup ]]; do n=$((n + 1)) backup="$path.backup-$STAMP-$n"; done
	mv -- "$path" "$backup" || return 1
	printf '%s\n' "$backup" >>"$STATE/backups.txt"
}

link() {
	local source=$1 target=$2
	[[ -e $source ]] || { echo "missing in the repository: $source"; return 1; }
	[[ $target -ef $source ]] && return 0
	mkdir -p -- "$(dirname -- "$target")" || return 1
	set_aside "$target" || return 1
	ln -sT -- "$source" "$target"
}

link_dots() {
	local dots="$CONFIG/hypr/dots" name status=0
	for name in quickshell rofi television tridactyl herdr tmux qutebrowser zathura mpv foot ghostty kitty \
		waybar swaync gitui newsboat bat bookmenu yazi Kvantum hyprcapture xdg-desktop-portal \
		electron-flags.conf code-flags.conf mimeapps.list; do
		link "$dots/$name" "$CONFIG/$name" || status=1
	done
	link "$dots/.scripts" "$HOME/.scripts" || status=1
	link "$dots/.inputrc" "$HOME/.inputrc" || status=1
	link "$dots/.zshrc" "$HOME/.zshrc" || status=1
	link "$dots/.scripts/utils/linkhandler" "$HOME/.local/bin/linkhandler" || status=1
	link "$dots/.scripts/zellijs/fzj" "$HOME/.local/bin/fzj" || status=1
	link "$dots/.scripts/zellijs/zs" "$HOME/.local/bin/zs" || status=1
	link "$dots/gtk/RoseMidnight" "$HOME/.themes/RoseMidnight" || status=1
	link "$dots/gtk/Material-Red-Dark" "$HOME/.themes/Material-Red-Dark" || status=1
	link "$dots/quickshell-settings.desktop" "$DATA/applications/quickshell-settings.desktop" || status=1
	link "$CONFIG/hypr/theme/hypr-theme.service" "$CONFIG/systemd/user/hypr-theme.service" || status=1
	return $status
}

first_wallpaper() {
	local folder="$CONFIG/hypr/dots/.scripts/utils/wallpaper/variables" images=("$CONFIG"/hypr/assets/Wallpapers_default/*)
	[[ -s $folder/temp/background ]] && return 0
	[[ -f ${images[0]} ]] && bash "$folder/set_env" background "${images[0]}"
}

clone_once() { [[ -e $2 ]] || git clone --depth 1 -- "$1" "$2"; }

# The language selector offers these two, and a locale has to exist to be used.
both_locales() {
	local locale available missing=0
	available=$(locale -a 2>/dev/null)
	for locale in es_ES en_GB; do
		grep -qix "$locale\.utf-\?8" <<<"$available" && continue
		missing=1
		grep -q "^$locale.UTF-8" /etc/locale.gen || echo "$locale.UTF-8 UTF-8" | sudo tee -a /etc/locale.gen >/dev/null
	done
	((missing == 0)) || sudo locale-gen
}

# Only the first time: afterwards the language is the one chosen in Settings.
first_language() {
	python3 "$CONFIG/hypr/language/manager.py" render || return 1
	python3 "$CONFIG/hypr/language/manager.py" status | grep -q '"configured": true' && return 0
	python3 "$CONFIG/hypr/language/manager.py" set "$(t es en_GB)"
}

step_links() {
	detail "$(t 'guardando copia de lo anterior' 'keeping a copy of the previous files')"
	command -v xdg-user-dirs-update >/dev/null && run xdg-user-dirs-update
	run link_dots || fail task links other
	run first_wallpaper || fail task wallpaper other
	detail "$(t 'menú global y tema' 'global menu and theme')"
	run both_locales || fail task locales other
	run first_language || fail task language other
	run bash "$CONFIG/quickshell/setup-global-menu-arch.sh" --configure --with-gtk || fail task global-menu "$(reason_from_log "$LOG_FROM")"
	run python3 "$CONFIG/hypr/theme/install-app-integration" || fail task palette other
	detail tmux, yazi
	run clone_once https://github.com/tmux-plugins/tpm "$CONFIG/tmux/plugins/tpm" || fail task tmux-plugins "$(reason_from_log "$LOG_FROM")"
	if command -v ya >/dev/null; then
		local plugin
		for plugin in yazi-rs/plugins:smart-enter yazi-rs/plugins:git josephschmitt/auto-layout; do
			grep -qs "\"$plugin\"" "$CONFIG/yazi/package.toml" && continue
			run ya pkg add "$plugin" || fail task "yazi:$plugin" "$(reason_from_log "$LOG_FROM")"
		done
	fi
	if chosen development; then
		detail Neovim
		run clone_once https://github.com/lethc/nvim-dotfiles.git "$CONFIG/nvim" || fail task nvim-dotfiles "$(reason_from_log "$LOG_FROM")"
	fi
	detail ''
}

# ── Themes ──────────────────────────────────────────────────────────────────
# Pinned revision and checksums: an upstream rename cannot break the installer.
install_google_sans_flex() (
	set -e
	fc-list --format '%{family}\n' | grep -Fq 'Google Sans Flex' && exit 0
	source='https://raw.githubusercontent.com/google/fonts/bd8f81ddb5c74d5c8897b36ad88b440266245103/ofl/googlesansflex'
	staging=$(mktemp -d)
	trap 'rm -rf -- "$staging"' EXIT
	cd -- "$staging"
	curl -fL --retry 3 --connect-timeout 20 --max-time 180 -o GoogleSansFlex.ttf "$source/GoogleSansFlex%5BROND%2Copsz%2Cslnt%2Cwdth%2Cwght%5D.ttf"
	curl -fL --retry 3 --connect-timeout 20 --max-time 180 -o OFL.txt "$source/OFL.txt"
	sha256sum --check <<'SUMS'
a9ac770798857d5e8ac593ced42b22e40a7c08cec98319f92b0eccc2783a77ba  GoogleSansFlex.ttf
fc13d69f63e36d284b6e383d4d1463d8ad404f0aa065e57cf961252d51063137  OFL.txt
SUMS
	mkdir -p -- "$DATA/fonts/google-sans-flex"
	install -m 644 -- GoogleSansFlex.ttf OFL.txt "$DATA/fonts/google-sans-flex/"
	fc-cache -f "$DATA/fonts/google-sans-flex"
)

# theme_from URL [ARGUMENT...]: clones or updates a theme and runs its install.sh.
theme_from() (
	url=$1
	shift
	folder="$CACHE/themes/$(basename -- "$url" .git)"
	if [[ -d $folder/.git ]]; then
		git -C "$folder" pull --ff-only || true
	else
		git clone --depth 1 -- "$url" "$folder" || exit 1
	fi
	cd -- "$folder" && bash ./install.sh "$@"
)

default_cursor() {
	local file="$HOME/.icons/default/index.theme"
	[[ -s $file ]] && return 0
	mkdir -p -- "$(dirname -- "$file")"
	printf '[Icon Theme]\nName=Default\nComment=Default Cursor Theme\nInherits=Bloom\n' >"$file"
}

step_themes() {
	local hub=https://github.com
	detail 'Google Sans Flex'
	run install_google_sans_flex || fail task google-sans-flex "$(reason_from_log "$LOG_FROM")"
	detail 'Nirvana'
	run theme_from $hub/lethc/nirvana-icons.git || fail task nirvana-icons "$(reason_from_log "$LOG_FROM")"
	detail 'SeviDDE'
	run theme_from $hub/lethc/SeviDDE.git || fail task SeviDDE "$(reason_from_log "$LOG_FROM")"
	detail 'Flat Remix'
	run bash "$CONFIG/hypr/theme/install-flat-remix" || fail task flat-remix "$(reason_from_log "$LOG_FROM")"
	run default_cursor
	detail 'Dolphin'
	run python3 "$CONFIG/hypr/theme/configure-dolphin.py" || fail task dolphin other
	detail "$(t 'sombras de los menús Qt' 'Qt menu shadows')"
	run python3 "$CONFIG/hypr/theme/install-menu-shadows" || fail task menu-shadows build
	if chosen login; then
		detail 'SDDM'
		run login_theme || fail task sddm-theme "$(reason_from_log "$LOG_FROM")"
	fi
	if chosen themes-extra; then
		local entry words
		for entry in 'vinceliuice/WhiteSur-gtk-theme -m -l' 'vinceliuice/MacTahoe-gtk-theme -b -l' \
			'Fausto-Korpsvart/Material-GTK-Themes --tweaks darker' 'vinceliuice/WhiteSur-icon-theme' \
			'yeyushengfan258/Reversal-icon-theme'; do
			read -ra words <<<"$entry"
			detail "${words[0]#*/}"
			run theme_from "$hub/${words[0]}.git" "${words[@]:1}" || fail task "${words[0]#*/}" "$(reason_from_log "$LOG_FROM")"
		done
		detail Zephyr
		run clone_once $hub/Rudraksh88/zephyr-icons.git "$DATA/icons/Zephyr" || fail task zephyr-icons "$(reason_from_log "$LOG_FROM")"
		for entry in KanagawaDragon RoseMidnight; do
			run link "$CONFIG/hypr/dots/Kvantum-themes/darkly-themes/$entry.colors" "$DATA/color-schemes/$entry.colors" || true
		done
		run clone_once $hub/Rudraksh88/zephyr-kvantum.git "$CONFIG/Kvantum/Zephyr" || fail task zephyr-kvantum "$(reason_from_log "$LOG_FROM")"
	fi
	# The palette again, now that the icons it asks for are there.
	run python3 "$CONFIG/hypr/theme/theme-manager.py" refresh || true
	detail ''
}

login_theme() (
	set -e
	folder="$CACHE/themes/ascii-cybersigilist-sddm"
	[[ -d $folder ]] || git clone --depth 1 https://github.com/lethc/ascii-cybersigilist-sddm.git "$folder"
	sudo mkdir -p /usr/share/sddm/themes /etc/sddm.conf.d
	sudo cp -r "$folder/terminal-red" /usr/share/sddm/themes/
	[[ -e /etc/sddm.conf.d/theme.conf ]] || printf '[Theme]\nCurrent=terminal-red\n' | sudo tee /etc/sddm.conf.d/theme.conf >/dev/null
)

# ── Plugins ─────────────────────────────────────────────────────────────────
# hyprpm asks to trust each repository: choosing to install answers for these two.
add_plugin() {
	local url=$1 name=$2 state
	state=$(hyprpm list 2>/dev/null | sed 's/\x1b\[[0-9;]*m//g' | grep -A1 "Plugin $name\$")
	# hyprpm keeps a failed one in its list and never builds it again by itself.
	if [[ $state == *'failed to build'* ]]; then
		hyprpm remove "$url" < <(yes) || return 1
		state=''
	fi
	[[ -n $state ]] || hyprpm add "$url" < <(yes) || return 1
	hyprpm enable "$name"
}

# hyprpm builds in $XDG_RUNTIME_DIR/hyprpm, which is memory: a tenth of it, too little
# for HyprCapture's OpenCV with 8 GB or less. A link takes the work to the disk until
# the next start of the session.
build_on_disk() {
	local place="${XDG_RUNTIME_DIR:-/run/user/$UID}/hyprpm"
	[[ -L $place ]] && mkdir -p -- "$(readlink -- "$place")" && return
	rm -rf -- "$place" && mkdir -p -- "$CACHE/hyprpm" && ln -s -- "$CACHE/hyprpm" "$place"
}

step_plugins() {
	if ! command -v hyprpm >/dev/null; then
		fail task hyprpm missing
		return 1
	fi
	# hyprpm only works inside Hyprland. From a console or another desktop, the
	# first login does this step (installer/first-login).
	if [[ -z ${HYPRLAND_INSTANCE_SIGNATURE:-} ]]; then
		PLUGINS_LATER=1
		detail "$(t 'al entrar en Hyprland' 'on the first login')"
		return 0
	fi
	detail "$(t 'cabeceras de Hyprland' 'Hyprland headers')"
	run build_on_disk || true
	if ! run hyprpm update; then
		fail task hyprpm "$(reason_from_log "$LOG_FROM")"
		return 1
	fi
	detail hyprbars
	run add_plugin https://github.com/hyprwm/hyprland-plugins hyprbars || fail task hyprbars "$(reason_from_log "$LOG_FROM")"
	detail "HyprCapture · $(t 'de 15 a 40 minutos' '15 to 40 minutes')" # it builds its own OpenCV
	# Its echo canceller compiles TensorFlow Lite for more than half an hour, only to
	# record the microphone. Left out; "hyprcapture-install-aec" adds it at any time.
	HYPRCAPTURE_AEC_OFFLINE=1 run add_plugin https://github.com/gfhdhytghd/HyprCapture hyprcapture || fail task hyprcapture "$(reason_from_log "$LOG_FROM")"
	run hyprpm reload -n || true
	run python3 "$CONFIG/hypr/theme/ensure-hyprbars-hover.py" || true
	detail ''
}

# ── Services ────────────────────────────────────────────────────────────────
enable_login() {
	local current
	current=$(readlink /etc/systemd/system/display-manager.service 2>/dev/null)
	[[ -z $current ]] || { echo "keeping the current login manager: $current"; return 0; }
	sudo systemctl enable sddm.service
}

step_services() {
	detail "$(t 'red, Bluetooth y audio' 'network, Bluetooth and audio')"
	run sudo systemctl enable NetworkManager.service bluetooth.service power-profiles-daemon.service || fail task services other
	chosen printing && { run sudo systemctl enable cups.socket || fail task cups other; }
	chosen login && { run enable_login || fail task sddm other; }
	# SwayNC would take the notifications before Quickshell. The link is what
	# "systemctl --user mask" makes, and it also works without a session.
	if [[ ! -e $CONFIG/systemd/user/swaync.service && ! -L $CONFIG/systemd/user/swaync.service ]]; then
		mkdir -p -- "$CONFIG/systemd/user"
		ln -s /dev/null "$CONFIG/systemd/user/swaync.service"
	fi
	run systemctl --user daemon-reload || true
	if [[ $(getent passwd "$(id -un)" | cut -d: -f7) != */zsh ]] && command -v zsh >/dev/null; then
		detail zsh
		run sudo usermod --shell /usr/bin/zsh "$(id -un)" || fail task shell other
	fi
	chosen personal && step_personal
	detail ''
}

# Only for the author: their identity, keys and private repositories.
step_personal() {
	local dots="$CONFIG/hypr/dots" project
	detail "$(t 'perfil personal' 'personal profile')"
	run link "$dots/.gitconfig" "$HOME/.gitconfig" || fail task gitconfig other
	run link "$dots/claude/settings.json" "$HOME/.claude/settings.json" || fail task claude other
	run link "$dots/freetube.desktop" "$DATA/applications/freetube.desktop" || true
	run sudo python3 "$CONFIG/hypr/theme/install-zsh-root.py" || fail task root-prompt other
	if command -v keyd >/dev/null; then
		run sudo ln -sfT "$dots/keyd/default.conf" /etc/keyd/default.conf && run sudo systemctl enable --now keyd || fail task keyd other
	fi
	# RTL8821CE Wi-Fi + Bluetooth chip: power saving makes the headphones stutter.
	run bash -c 'printf "[connection]\nwifi.powersave = 2\n" | sudo install -Dm644 /dev/stdin /etc/NetworkManager/conf.d/wifi-powersave.conf' || fail task wifi other
	run systemctl --user enable --now syncthing.service || fail task syncthing session
	if ! gh auth status &>/dev/null; then
		fail task private-repositories other
		return
	fi
	mkdir -p -- "$HOME/Projects/App-Productivity"
	for project in inkwell FlashCardApp; do
		[[ -e $HOME/Projects/App-Productivity/$project ]] && continue
		run gh repo clone "lethc/$project" "$HOME/Projects/App-Productivity/$project" || fail task "$project" "$(reason_from_log "$LOG_FROM")"
	done
	[[ -x $HOME/Projects/App-Productivity/FlashCardApp/install.sh ]] && { run "$HOME/Projects/App-Productivity/FlashCardApp/install.sh" || fail task flashcards build; }
}

# ── Check ───────────────────────────────────────────────────────────────────
# What counts is what pacman says is installed, not how the commands ended.
step_check() {
	local spec name row kind id kept=()
	load_specs "${GROUPS_ON[@]}"
	declare -A absent=() noted=()
	local names=()
	for spec in "${SPECS[@]}"; do alternatives "$spec"; names+=("${ALTERNATIVES[@]}"); done
	while IFS= read -r name; do [[ -n $name ]] && absent[$name]=1; done < <(not_installed "${names[@]}")
	INSTALLED=0
	for row in "${FAILED[@]}"; do
		IFS=$'\t' read -r kind id _ <<<"$row"
		if [[ $kind == package ]]; then
			# Installed since, or no longer in the lists.
			{ spec_present "$id" || [[ -z ${GROUP_OF[$id]:-} ]]; } && continue
			noted[$id]=1
		fi
		kept+=("$row")
	done
	FAILED=("${kept[@]}") RETRYING=()
	for spec in "${SPECS[@]}"; do
		if spec_present "$spec"; then INSTALLED=$((INSTALLED + 1)); elif [[ -z ${noted[$spec]:-} ]]; then fail package "$spec" other; fi
	done
	save_failures
	detail "$INSTALLED $(t de of) ${#SPECS[@]} $(t paquetes packages)"
}

spec_present() {
	local name
	alternatives "$1"
	for name in "${ALTERNATIVES[@]}"; do [[ -z ${absent[$name]:-} ]] && return 0; done
	return 1
}
