# Which packages to install and where each one is today.
# shellcheck shell=bash

GROUPS_ALL=(apps browsers browsers-extra development development-heavy databases creative office communication printing login themes-extra personal)

group_name() {
	case "$1" in
	essential) t 'Esencial' 'Essential' ;;
	apps) t 'Aplicaciones de uso diario' 'Everyday applications' ;;
	browsers) t 'Navegadores' 'Browsers' ;;
	browsers-extra) t 'Más navegadores' 'More browsers' ;;
	development) t 'Programación' 'Development' ;;
	development-heavy) t 'Programación, paquetes grandes' 'Development, large packages' ;;
	databases) t 'Bases de datos' 'Databases' ;;
	creative) t 'Creación' 'Creative' ;;
	office) t 'Oficina y notas' 'Office and notes' ;;
	communication) t 'Comunicación' 'Communication' ;;
	printing) t 'Impresora y escáner' 'Printer and scanner' ;;
	login) t 'Pantalla de inicio de sesión' 'Login screen' ;;
	themes-extra) t 'Temas e iconos extra' 'Extra themes and icons' ;;
	personal) t 'Perfil personal del autor' "Author's personal profile" ;;
	esac
}

group_detail() {
	case "$1" in
	apps) t 'mpv, Zathura, Yazi, visores de imágenes, btop y calculadora' 'mpv, Zathura, Yazi, image viewers, btop and calculator' ;;
	browsers) t 'Zen, Firefox y qutebrowser' 'Zen, Firefox and qutebrowser' ;;
	browsers-extra) t 'Chrome, Vivaldi, Brave, Opera GX, Floorp, Yandex y Ladybird' 'Chrome, Vivaldi, Brave, Opera GX, Floorp, Yandex and Ladybird' ;;
	development) t 'Neovim con su configuración, Node, Python, Rust, Go, Git, VS Code, Zed y Podman' 'Neovim with its configuration, Node, Python, Rust, Go, Git, VS Code, Zed and Podman' ;;
	development-heavy) t 'Java, .NET, PHP, Android Studio, Arduino y Qt Creator: varios GB' 'Java, .NET, PHP, Android Studio, Arduino and Qt Creator: several GB' ;;
	databases) t 'MariaDB, PostgreSQL, MongoDB y DBeaver. No se activan solas' 'MariaDB, PostgreSQL, MongoDB and DBeaver. They are not enabled' ;;
	creative) t 'Blender, Inkscape, Kdenlive, OBS y KolourPaint' 'Blender, Inkscape, Kdenlive, OBS and KolourPaint' ;;
	office) t 'Obsidian, Xournal++, Xmind, FBReader y diccionarios' 'Obsidian, Xournal++, Xmind, FBReader and dictionaries' ;;
	communication) t 'Telegram, Discord y Zoom' 'Telegram, Discord and Zoom' ;;
	printing) t 'CUPS y los controladores de Epson' 'CUPS and the Epson drivers' ;;
	login) t 'SDDM con el tema terminal-red. No cambia otro gestor que ya uses' 'SDDM with the terminal-red theme. It does not replace another manager in use' ;;
	themes-extra) t 'WhiteSur, MacTahoe, Material, Reversal y Zephyr' 'WhiteSur, MacTahoe, Material, Reversal and Zephyr' ;;
	personal) t 'Solo para lethc: su Git, sus teclas y sus repositorios privados' 'Only for lethc: their Git identity, keys and private repositories' ;;
	esac
}

group_default() { case "$1" in apps | browsers | development | login) echo 1 ;; *) echo 0 ;; esac; }

declare -A GROUP_OF CORE
SPECS=()

# load_specs GROUP...: reads the lists into SPECS, without repeats.
load_specs() {
	local group line name
	SPECS=() GROUP_OF=() CORE=()
	for group in essential "$@"; do
		[[ -f "$ROOT/installer/packages/$group.txt" ]] || continue
		while IFS= read -r line || [[ -n $line ]]; do
			line=${line%%#*}
			read -r line <<<"$line"
			[[ -n $line ]] || continue
			name=${line#!}
			[[ -n ${GROUP_OF[$name]:-} ]] && continue
			GROUP_OF[$name]=$group
			[[ $line == !* ]] && CORE[$name]=1
			SPECS+=("$name")
		done <"$ROOT/installer/packages/$group.txt"
	done
}

# The names of "a | b", in order, in ALTERNATIVES.
alternatives() { read -ra ALTERNATIVES <<<"${1//|/ }"; }

# Installed by that name or provided by another package. Prints the ones that are not.
not_installed() { (($#)) && LC_ALL=C pacman -T -- "$@" 2>/dev/null; return 0; }

# resolve SPEC...: fills HAVE, OFFICIAL, AUR and MISSING, and SPEC_OF[package].
# Fails if the AUR does not answer: "I could not ask" is not "it does not exist".
declare -A SPEC_OF
resolve() {
	local -A official=() absent=() in_aur=() unknown=()
	local spec name names=() ask=() found i
	HAVE=() OFFICIAL=() AUR=() MISSING=() SPEC_OF=()
	while IFS= read -r name; do official[$name]=1; done < <(LC_ALL=C pacman -Slq 2>/dev/null)
	# A repository chosen now but not configured yet.
	if [[ " ${REPOS[*]} " == *' archlinuxcn '* ]] && ! repo_enabled archlinuxcn; then
		while IFS= read -r name; do official[$name]=1; done < <(
			curl -fsSL --max-time 60 https://repo.archlinuxcn.org/x86_64/archlinuxcn.db 2>/dev/null |
				bsdtar -tf - 2>/dev/null | sed -n 's|-[^-/]*-[^-/]*/$||p'
		)
	fi
	for spec in "$@"; do alternatives "$spec" && names+=("${ALTERNATIVES[@]}"); done
	while IFS= read -r name; do [[ -n $name ]] && absent[$name]=1; done < <(not_installed "${names[@]}")
	for name in "${names[@]}"; do
		[[ -n ${absent[$name]:-} && -z ${official[$name]:-} && -z ${unknown[$name]:-} ]] || continue
		# Not a package, but another one may provide it (awww provides swww).
		if LC_ALL=C pacman -Sp --print-format %n -- "$name" &>/dev/null; then official[$name]=1; else unknown[$name]=1; fi
	done
	ask=("${!unknown[@]}")
	for ((i = 0; i < ${#ask[@]}; i += 50)); do
		local query=()
		for name in "${ask[@]:i:50}"; do query+=(--data-urlencode "arg[]=$name"); done
		found=$(curl -fsS --get --retry 2 --max-time 30 "${query[@]}" "${AUR_URL:-https://aur.archlinux.org}/rpc/v5/info" 2>/dev/null) || return 1
		while IFS= read -r name; do in_aur[$name]=1; done < <(grep -o '"Name":"[^"]*"' <<<"$found" | cut -d'"' -f4)
	done
	for spec in "$@"; do
		alternatives "$spec"
		for name in "${ALTERNATIVES[@]}"; do
			[[ -z ${absent[$name]:-} ]] && HAVE+=("$spec") && continue 2
		done
		for name in "${ALTERNATIVES[@]}"; do
			[[ -n ${official[$name]:-} ]] && OFFICIAL+=("$name") && SPEC_OF[$name]=$spec && continue 2
		done
		for name in "${ALTERNATIVES[@]}"; do
			[[ -n ${in_aur[$name]:-} ]] && AUR+=("$name") && SPEC_OF[$name]=$spec && continue 2
		done
		MISSING+=("$spec")
	done
	return 0
}

repo_enabled() { grep -q "^[[:space:]]*\[$1\]" /etc/pacman.conf; }

# Why the last command failed, from what it wrote after byte $1 of the log.
# One word; reason_text explains it.
reason_from_log() {
	local text
	text=$(tail -c "+$(($1 + 1))" "$LOG")
	case "$text" in
	*'target not found'* | *'No AUR package found'* | *'could not find all required packages'*) echo missing ;;
	*'No space left'* | *'not enough free disk space'*) echo space ;;
	*'conflicting files'* | *'are in conflict'* | *'conflicting dependencies'* | *'exists in filesystem'*) echo conflict ;;
	*'could not satisfy dependencies'* | *'unable to satisfy dependency'*) echo depends ;;
	*'signature'*'trust'* | *'invalid or corrupted package'* | *'PGP signature'*'could not be verified'* | *'unknown public key'*) echo signature ;;
	*'failed retrieving file'* | *'Could not resolve host'* | *'Failure while downloading'* | *'Connection timed out'*) echo download ;;
	*'A failure occurred in'* | *'Aborting...'* | *'error making'*) echo build ;;
	*) echo other ;;
	esac
}

reason_text() {
	case "$1" in
	missing) t 'ya no existe con ese nombre' 'no longer exists under that name' ;;
	space) t 'no queda espacio en el disco' 'the disk is full' ;;
	conflict) t 'choca con otro paquete instalado' 'conflicts with an installed package' ;;
	depends) t 'le falta una dependencia' 'one of its dependencies is missing' ;;
	signature) t 'no se pudo verificar su firma' 'its signature could not be verified' ;;
	download) t 'no se pudo descargar' 'could not be downloaded' ;;
	build) t 'no se pudo compilar' 'could not be built' ;;
	changed) t 'el script oficial cambió; revísalo y ejecútalo a mano' 'the official script changed; review it and run it by hand' ;;
	session) t 'necesita una sesión de Hyprland abierta' 'needs a running Hyprland session' ;;
	*) t 'error; mira el registro' 'error; see the log' ;;
	esac
}
