#!/usr/bin/env bash
# Reproduce el menú global de ESTA configuración en otra instalación de Arch.
# Copiar primero el repositorio completo de Quickshell; ejecutar como usuario.
# Referencia local, 2026-10-17 (versiones informativas, no se fijan):
# quickshell 0.3.2-1; hyprland 0.56.2-4; plasma-integration 6.8.0-1;
# qt6-{base,declarative,wayland,svg} 6.12.0; python 3.14.8-1;
# python-gobject 3.58.1-1; glib2 2.90.1-1; dbus 1.16.2-1.
# Todos eran paquetes de repositorios oficiales (pacman -Qn).
# appmenu-glib-translator-git-debug era externo (AUR o local), pero NO es
# una dependencia del puente: no se instalan paquetes -debug. GTK es opcional.
# Fuentes: https://archlinux.org/packages/extra/x86_64/quickshell/
# https://archlinux.org/packages/extra/x86_64/plasma-integration/
# https://wiki.archlinux.org/title/System_maintenance#Partial_upgrades_are_unsupported
set -euo pipefail

SCRIPT_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)
PACKAGES=(hyprland quickshell qt6-base qt6-declarative qt6-wayland qt6-svg
          plasma-integration python python-gobject glib2 dbus)
INSTALL=false
CONFIGURE=false
CHECK=false
DRY_RUN=false
WITH_DOLPHIN=false
WITH_GTK=false

usage() {
    cat <<'HELP'
Uso: ./setup-global-menu-arch.sh [opciones]
  --check          Comprobar paquetes, archivos y sesión (por defecto).
  --install        Instalar dependencias oficiales con pacman -Syu --needed.
  --configure      Generar config/global-menu-session.lua, sin editar Hyprland.
  --with-dolphin   Incluir Dolphin como aplicación KDE para la prueba.
  --with-gtk       Compilar y activar el exportador GTK 2/3 para todas las apps compatibles.
  --dry-run        Mostrar acciones sin instalar ni escribir archivos.
  --help           Mostrar esta ayuda.

Otra PC, después de copiar esta configuración completa a ~/.config/quickshell:
  ./setup-global-menu-arch.sh --install --configure --with-dolphin

Después debes cargar el fragmento generado desde la configuración Lua de
Hyprland, ANTES de iniciar las aplicaciones Qt, e iniciar Quickshell una sola
vez. Se imprimen las instrucciones al final. No ejecutar todo el script con sudo.
HELP
}
for option in "$@"; do
    case "$option" in
        --check) CHECK=true ;;
        --install) INSTALL=true ;;
        --configure) CONFIGURE=true ;;
        --with-dolphin) WITH_DOLPHIN=true ;;
        --with-gtk) WITH_GTK=true ;;
        --dry-run) DRY_RUN=true ;;
        --help|-h) usage; exit 0 ;;
        *) printf 'Opción desconocida: %s\n' "$option" >&2; usage >&2; exit 2 ;;
    esac
done
if ! "$INSTALL" && ! "$CONFIGURE"; then CHECK=true; fi
if "$WITH_DOLPHIN"; then PACKAGES+=(dolphin); fi
if "$WITH_GTK"; then PACKAGES+=(base-devel git meson ninja gtk2 gtk3); fi
command -v pacman >/dev/null || { printf 'Se requiere Arch Linux y pacman.\n' >&2; exit 1; }
if (( EUID == 0 )) && { "$INSTALL" || "$CONFIGURE"; }; then
    printf 'Ejecuta este script como tu usuario; solo pacman utilizará sudo.\n' >&2
    exit 1
fi

instructions() {
    cat <<'INFO'

Configuración de la sesión en la otra PC:
1. Carga config/global-menu-session.lua desde tu configuración Lua de Hyprland
   antes del autostart. Si copiaste el repositorio a ~/.config/quickshell:

   local config_dir = os.getenv("XDG_CONFIG_HOME") or (os.getenv("HOME") .. "/.config")
   dofile(config_dir .. "/quickshell/config/global-menu-session.lua")

   El fragmento establece QT_QPA_PLATFORMTHEME=kde y carga el fragmento GTK
   opcional generado con --with-gtk (GTK3_MODULES). Se conserva GTK_USE_PORTAL.

   Comprueba que otra línea posterior no lo sustituya por qt6ct u otro tema.
   Si usas Hyprland con configuración clásica, la línea equivalente es:
   env = QT_QPA_PLATFORMTHEME,kde

2. Inicia ESTA configuración de Quickshell una sola vez desde tu autostart.
   Si ya hay un arranque de qs, no añadas otro. Comando para inicio manual:
INFO
    printf '   qs -p %q\n' "$SCRIPT_DIR/shell.qml"
    cat <<'INFO'

   Su lógica de ventanas usa la API Lua de Hyprland; la configuración completa
   requiere una versión que la admita, como la utilizada en esta PC.
   No inicies global-menu.py por separado: Quickshell administra el puente.

3. Cierra la sesión y vuelve a entrar tras cambiar el entorno. Abre Dolphin
   u otra aplicación Qt/KDE con barra de menús y enfoca su ventana. Algunas
   aplicaciones ya abiertas necesitan reiniciarse para exportar sus menús.

4. Diagnóstico de ESTA instancia:
INFO
    printf '   qs ipc -p %q call globalmenu status\n' "$SCRIPT_DIR/shell.qml"
    cat <<'INFO'

   available=true indica que la aplicación enfocada exporta un menú utilizable.
   No es necesario instalar Plasma completo, ejecutar plasmashell/kded ni otro
   registrador. Si ya existe uno, el puente no lo reemplaza.

Límites:
- Esto prepara el menú global, no instala todos los servicios de tu escritorio.
  La configuración completa también tiene audio, red, fuentes, iconos y temas
  propios: consulta README.md y copia sus recursos y configuración por separado.
- --with-gtk compila appmenu-gtk-module en el directorio del usuario y activa
  GtkMenuBar de GTK 2/3 por defecto, conservando los menús GMenu nativos.
  Usa GTK3_MODULES para GTK 3 sin cambiar el enlazador ni los esquemas de la sesión. GTK 4 y los menús
  de hamburguesa requieren una barra GMenu exportada por la propia aplicación.
- Si un proceso exporta varios menús y no puede asociarse la ventana, se oculta.
- No se requiere AUR; las herramientas de compilación son paquetes oficiales.
  El menú interno GTK se oculta con el registrador activo y reaparece si este se cierra.
INFO
}

if "$INSTALL"; then
    printf 'Dependencias oficiales (se actualizará el sistema con pacman):\n'
    printf '  %s\n' "${PACKAGES[@]}"
    if "$DRY_RUN"; then
        printf '[simulación] sudo pacman -Syu --needed'
        printf ' %q' "${PACKAGES[@]}"
        printf '\n'
    else
        command -v sudo >/dev/null || { printf 'Falta sudo.\n' >&2; exit 1; }
        # Mantener la actualización completa de Arch. Pacman conserva sus preguntas.
        sudo pacman -Syu --needed "${PACKAGES[@]}"
    fi
fi

if "$CONFIGURE"; then
    target="$SCRIPT_DIR/config/global-menu-session.lua"
    fragment='-- Cargar antes del autostart de aplicaciones Qt/KDE.
hl.env("QT_QPA_PLATFORMTHEME", "kde")
local base = os.getenv("XDG_CONFIG_HOME") or (os.getenv("HOME") .. "/.config")
local gtk_session = base .. "/quickshell/config/gtk-global-menu-session.lua"
local file = io.open(gtk_session, "r")
if file then file:close(); dofile(gtk_session) end'
    if "$DRY_RUN"; then
        printf '[simulación] Crear %s con:\n%s\n' "$target" "$fragment"
    else
        mkdir -p -- "$SCRIPT_DIR/config"
        if [[ -L "$target" ]]; then
            printf 'Se conserva el enlace existente: %s\n' "$target" >&2
            exit 1
        fi
        if [[ -e "$target" ]] && ! cmp -s -- "$target" <(printf '%s\n' "$fragment"); then
            printf 'Ya existe un fragmento diferente; se conserva: %s\n' "$target" >&2
            exit 1
        fi
        if [[ ! -e "$target" ]]; then
            printf '%s\n' "$fragment" > "$target"
        fi
        printf 'Fragmento listo: %s\n' "$target"
    fi
fi

if "$WITH_GTK" && "$CONFIGURE"; then
    if "$DRY_RUN"; then
        printf 'Compilar GTK: %q\n' "$SCRIPT_DIR/scripts/build-gtk-appmenu.sh"
        printf 'Activar GTK por defecto: python3 %q enable-global\n' "$SCRIPT_DIR/scripts/gtk-global-menu.py"
    else
        "$SCRIPT_DIR/scripts/build-gtk-appmenu.sh"
        python3 "$SCRIPT_DIR/scripts/gtk-global-menu.py" enable-global
    fi
fi

failures=0
if "$CHECK" || { "$INSTALL" && ! "$DRY_RUN"; }; then
    printf '\nPaquetes instalados y origen local:\n'
    for package in "${PACKAGES[@]}"; do
        if version=$(pacman -Q "$package" 2>/dev/null); then
            if pacman -Qn "$package" >/dev/null 2>&1; then
                origin='repositorio oficial'
            else
                origin='externo: AUR o compilación local'
            fi
            printf '  OK %s [%s]\n' "$version" "$origin"
        else
            printf '  FALTA %s\n' "$package"
            failures=$((failures + 1))
        fi
    done
    for file in shell.qml services/GlobalMenuState.qml scripts/global-menu.py \
                modules/bar/GlobalMenuBar.qml modules/bar/GlobalMenuPopup.qml \
                modules/bar/GlobalMenuColumn.qml scripts/global_menu_gtk.py scripts/gtk-global-menu.py; do
        if [[ ! -f "$SCRIPT_DIR/$file" ]]; then
            printf '  FALTA archivo de configuración: %s\n' "$file"
            failures=$((failures + 1))
        fi
    done
    if command -v python >/dev/null && python -c 'from gi.repository import Gio, GLib, GLibUnix' 2>/dev/null; then
        printf '  OK Python/Gio/GLib/GLibUnix\n'
    else
        printf '  FALTA Python con python-gobject funcional\n'
        failures=$((failures + 1))
    fi
    printf '\nQT_QPA_PLATFORMTHEME actual: %s\n' "${QT_QPA_PLATFORMTHEME:-sin definir}"
    if [[ -n ${DBUS_SESSION_BUS_ADDRESS:-} ]] && command -v qs >/dev/null; then
        printf 'Diagnóstico del puente (si Quickshell ya está ejecutándose):\n'
        qs ipc -p "$SCRIPT_DIR/shell.qml" call globalmenu status || \
            printf 'No se encontró el puente activo de esta configuración.\n'
    else
        printf 'Comprueba el puente dentro de una sesión gráfica con D-Bus.\n'
    fi
fi
instructions
if (( failures > 0 )); then
    printf '\nFaltan %d requisitos; usa --install o copia la configuración completa.\n' "$failures" >&2
    exit 1
fi
