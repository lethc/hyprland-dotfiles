# hyprland-dotfiles

Escritorio completo para Arch Linux sobre Hyprland: la barra, el buscador, el dock, las
notificaciones y los ajustes están hechos en Quickshell y comparten tema, iconos e idioma
con las aplicaciones. Se instala con un solo programa, en cualquier distribución basada en Arch.

<img width="1916" height="1080" alt="imagen" src="https://github.com/user-attachments/assets/8eac978f-bf2a-4e8f-b506-62cc6d42d15c" />

Así queda recién instalado, con el buscador abierto:

<img src="assets/screenshots/launcher.webp" alt="Escritorio recién instalado con la barra, el dock y el buscador universal">

## Qué incluye

- **Barra y paneles** en [Quickshell](dots/quickshell/README.md): buscador universal, dock,
  centro de control, calendario, notificaciones, grabación de pantalla, vista de ventanas y Alt+Tab.
- **Ajustes con ventana propia**: pantallas, teclado, trackpad, audio, aspecto e idioma (español o inglés).
- **11 temas de color** que cambian a la vez Hyprland, la barra, GTK, Qt y las terminales, con
  modo claro y oscuro por horario ([theme](theme/README.md)).
- **Configuración de aplicaciones**: foot, kitty, ghostty, tmux, Zsh, mpv, Zathura, Yazi, qutebrowser y otras.
- **Iconos** [Nirvana](https://github.com/lethc/nirvana-icons) y [SeviDDE](https://github.com/lethc/SeviDDE).

## Instalación

Necesitas Arch Linux o una distribución basada en ella (x86_64), conexión a internet y un usuario con
`sudo`. No hace falta tener Hyprland ni ningún escritorio.

```bash
sudo pacman -S --needed git curl
git clone https://github.com/lethc/hyprland-dotfiles.git
cd hyprland-dotfiles
./install.sh
```

¿El equipo aún no tiene Arch? [archlinux-installer](https://github.com/lethc/archlinux-installer)
instala el sistema desde cero.

<img src="assets/screenshots/installer.webp" width="700" alt="Pantalla del instalador donde se marcan los grupos de aplicaciones">

El instalador pregunta qué grupos de aplicaciones quieres, enseña el resumen y no cambia nada hasta
que lo confirmas. Después pide la contraseña una vez y no vuelve a preguntar.

- **Tu configuración anterior no se borra**: lo que se sustituye queda al lado, con el nombre
  `.backup-FECHA`. La lista está en `~/.local/state/hypr-install/backups.txt`.
- **Un paquete que falla no detiene el resto.** Al final se ve cuáles no se instalaron, por qué y si
  son imprescindibles.
- **Se puede cortar con Ctrl+C** y seguir después desde el mismo punto.
- **Los plugins de Hyprland se instalan solos la primera vez que entras en la sesión**, en una terminal que
  se abre para eso. Tardan entre 15 y 40 minutos porque se compilan; mientras tanto puedes usar el escritorio.

| Orden | Qué hace |
| --- | --- |
| `./install.sh --simular` | Muestra lo que instalaría, sin cambiar nada |
| `./install.sh --continuar` | Sigue una instalación a medias |
| `./install.sh --fallos` | Enseña qué no se instaló y por qué |
| `./install.sh --reintentar` | Instala solo lo que falló |
| `./install.sh --si --grupos apps,browsers` | Instala sin preguntar los grupos indicados |

`./install.sh --ayuda` explica todas las opciones y grupos. El registro completo queda en
`~/.local/state/hypr-install/registro.log`.

### Repositorios opcionales

| Repositorio | Para qué | Por defecto |
| --- | --- | --- |
| [archlinuxcn](https://www.archlinuxcn.org/archlinux-cn-repo-and-mirror/) | Paquetes de AUR ya compilados, como la fuente Maple Mono | Sí |
| [BlackArch](https://blackarch.org/) | Herramientas de seguridad. Solo añade el repositorio | No |

Son de terceros: Arch Linux no revisa sus paquetes. El script oficial de BlackArch se ejecuta solo si coincide
con la suma SHA-256 conocida.

### Qué paquetes instala

Cada grupo es una lista en [`installer/packages`](installer/packages), con un paquete por línea. No indica si
viene de los repositorios o de AUR: el instalador lo averigua en el momento, así que un paquete que
cambia de sitio no rompe nada. `a | b` significa «el primero que exista».

El grupo `personal` contiene la identidad de Git y los repositorios privados del autor: no lo marques.

## Primeros pasos

| Atajo | Acción |
| --- | --- |
| Super + Espacio | Buscador universal |
| Super + Enter | Terminal |
| Super + Tab | Ventanas y espacios |

El teclado usa la distribución del sistema (`localectl set-x11-keymap`) o, si no hay ninguna, la
española; se cambia en **Ajustes**. Las pantallas se llaman `HDMI-A-1` y `eDP-1` en `config/variable.lua`:
si las tuyas tienen otro nombre (`hyprctl monitors`), cámbialo ahí para que funcione el reparto de espacios.

## Estructura

| Carpeta | Contenido |
| --- | --- |
| `hyprland.lua`, `config/` | Configuración de Hyprland: atajos, reglas, espacios y gestos |
| `dots/` | Configuración de cada aplicación, enlazada desde `~/.config` |
| `dots/quickshell/` | Barra, paneles, buscador y ajustes |
| `theme/`, `language/` | Temas e idioma compartidos por todo el escritorio |
| `installer/`, `install.sh` | El instalador y sus listas de paquetes |

## Esquinas de las ventanas

Las ventanas de Hyprland usan un radio de 20 px, igual que los paneles principales
de Quickshell. La regla para ventanas en mosaico conserva ese radio y sigue
omitiendo sus sombras. Los menús compactos usan 12 px y el dock, 24 px.

## Gestos del trackpad

En Quickshell, abre **Ajustes → Dispositivos → Gestos del trackpad** para
invertir la dirección, ajustar la sensibilidad o reasignar una acción.
Puedes elegir **Desactivado** en cualquier gesto. Los cambios se aplican al
momento y se guardan para la siguiente sesión. La tabla muestra las acciones
predeterminadas de `config/gestures.lua`.

| Gesto | Acción |
| --- | --- |
| Tres dedos horizontalmente | Cambiar entre workspaces del monitor enfocado |
| Tres dedos hacia arriba | Ventanas y espacios (Super + Tab) |
| Tres dedos hacia abajo | Buscador universal (Super + Espacio) |
| Cuatro dedos hacia arriba | Snap Completa |
| Cuatro dedos hacia abajo | Minimizar en el dock |
| Pellizco hacia dentro con cuatro dedos | Centrar la ventana al 80 % |
| Super + tres dedos a izquierda/derecha | Enfocar la ventana de ese lado |

El desplazamiento de workspaces sigue los dedos con la animación nativa y
recorre los espacios existentes del monitor, incluidos los que tienen nombre.
La distancia predeterminada es de 300 px y el umbral de confirmación del 35 %.
Los paneles conservan sus animaciones de apertura y cierre; Snap usa su
transición de geometría y la minimización utiliza la animación del dock.

## Espacios de cada monitor

`config/workspace_homes.lua` reparte los espacios. Con el monitor externo conectado, el
1–10 está siempre en él y el portátil se queda con los tres extra (`K:extra`, `L:extraOne`
y `M:extraTwo`, en `Super + Alt + 1/2/3`). Sin él, el portátil los tiene todos. Al conectarlo,
los demás espacios pasan solos al externo y el que se estaba usando sigue a la vista allí.

Las ventanas flotantes se ajustan a la pantalla a la que llega su espacio (`config/window_fit.lua`):
las encajadas con Snap llenan la misma zona y las libres conservan su proporción de la pantalla. Los
diálogos y las ventanas fijadas o con tamaño propio solo se reducen si no caben. Al volver al
monitor anterior sin haberlas tocado, recuperan su sitio exacto. Lo mismo ocurre al enviar una sola
ventana a otro monitor con un atajo (`Super + Shift + número` y los de los espacios extra y especiales).
