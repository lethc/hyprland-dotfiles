# Paletas compartidas del escritorio

La fuente de colores es `palettes/*.json`. Quickshell, Hyprland, Canon.nvim y
los adaptadores de aplicaciones consumen esos mismos colores semánticos.
Los archivos de configuración se conectaron una vez mediante includes o
enlaces; cambiar una paleta solo regenera los colores y el estado compartido.

## Sombras de menús Qt en Hyprland

Darkly entrega sus sombras de menús al compositor con KWindowShadow. Hyprland
no anuncia ese protocolo KDE. `qt-menu-shadow/` aporta el estilo
`NirvanaDarkly`, que conserva Darkly y dibuja la sombra dentro del área
transparente de QMenu, sin depender del compositor. Incluye submenús y adapta
la intensidad al fondo claro/oscuro. No afecta a las sombras de ventanas.
En ambos modos, `decoration.blur.popups_ignorealpha = 0.4` excluye la sombra
semitransparente del desenfoque del compositor y evita un halo alrededor del
menú, también en su zona inferior más densa.

`python3 ~/.config/hypr/theme/install-menu-shadows` compila e instala el
complemento en `$XDG_DATA_HOME/hypr-theme/qt6/plugins`. Requiere Darkly, CMake
y Qt6 Widgets; el instalador principal incluye estos pasos.

Darkly permanece seleccionado en KDE y qt6ct como alternativa segura. Hyprland
y la activación D-Bus reciben juntos `QT_PLUGIN_PATH` y
`QT_STYLE_OVERRIDE=NirvanaDarkly`. El dock y el buscador leen esas mismas
variables de `$XDG_STATE_HOME/hypr-theme/menu-shadow-environment.json` antes
de lanzar una aplicación, aunque Quickshell se iniciara antes de la instalación.
Así se evita seleccionar un estilo personalizado que el proceso no pueda cargar.
Las aplicaciones Qt abiertas necesitan reabrirse para recibir el entorno.

El instalador respalda qt6ct.conf y el estilo original de KDE en
`$XDG_STATE_HOME/hypr-theme/`. Tras una actualización incompatible de Qt, vuelve
a ejecutar el instalador.

## Uso

El escritorio principal tipo macOS utiliza **Nirvana-Light/Nirvana-Dark** según
el modo de la paleta. Groundwork, Deepin / UOS e i3 usan también Nirvana. El estilo Kali conserva Flat Remix;
SeviDDE sigue disponible en cualquier estilo desde Ajustes. El dock, el buscador y las
notificaciones consultan el mapa de iconos heredados del tema activo.
Los identificadores de Dolphin (`org.kde.dolphin` y `dolphin`) usan el dibujo
original `dde-file-manager`, también al reinstalar el tema.
`nirvana-icons/tools/nirvana_interface.py` compone ambas variantes con los iconos de interfaz
originales de Sevi, incluidos menús, herramientas y «Modificado hoy/ayer».
`Nirvana-Interface` contiene el set compartido; `Nirvana-Light` superpone los
recursos originales de Sevi claro, con trazos oscuros. Los snapshots Sevi
incluyen autores y licencia y no requieren otro tema instalado. Ninguna variante
hereda la interfaz Bloom; los dibujos de aplicaciones y carpetas se conservan.
La barra «Lugares» utiliza los SVG simbólicos originales de Deepin, con nombres
distintos de las carpetas azules. `configure-dolphin.py` adapta los marcadores
existentes sin cambiar su orden y asigna iconos explícitos a las seis carpetas
habituales de Inicio. Conserva las propiedades anteriores en
`$XDG_STATE_HOME/hypr-theme/dolphin-icons-backup.json`; las vistas previas se
desactivan solo en la vista de Inicio para mostrar sus iconos de carpeta.

### Carpetas con el color de acento

En los estilos que usan Nirvana, las carpetas azules (`folder`, `folder-documents`,
`user-home`, `inode-directory`…) y el icono del gestor de archivos (Dolphin, Archivos/Nautilus,
Thunar…) siguen el acento de la paleta. `folder_tint.py` gira el
matiz de los azules de esos SVG hasta el del acento en OKLCH (y baja el croma si el acento es
apagado). Hacerlo en OKLCH mantiene el brillo *percibido*: girando en HSL un verde lima o un
turquesa serían unas tres veces más luminosos que el azul original y las carpetas
deslumbrarían. Blancos, grises y emblemas de otros colores no cambian. El resultado es un tema
generado, `Nirvana-Accent-A` o `-B`, que hereda de `Nirvana-Light`/`Nirvana-Dark`, está
oculto en los selectores y se guarda en `$XDG_DATA_HOME/icons`; los temas originales no se
modifican. Como GTK y Dolphin solo recargan iconos cuando cambia el *nombre* del tema, cada
acento nuevo se escribe en el nombre que no está en uso y se selecciona; el mismo acento
conserva su nombre, salvo que se vuelvan a instalar los iconos, para tomar sus dibujos
nuevos. Con el azul original de Deepin (`deepin-dark`, `deepin-light`) se usa el tema normal. Escritorio, GTK, Dolphin y los demás leen el nombre del tema seleccionado
(`iconTheme`), así que no requieren ajustes propios.

Recorrer los miles de iconos de un tema tarda alrededor de medio segundo, así que la lista
(`icon_runtime.IconMaps`) se guarda en `$XDG_STATE_HOME/hypr-theme/icon-maps` y solo se rehace
cuando cambian los iconos instalados. Un acento nuevo recorre únicamente los del tema generado.
`theme-manager.py refresh` la descarta.

Con los colores del fondo de pantalla, `dots/.scripts/utils/wallpaper/wallpaper` avisa al gestor
en cuanto lo cambia; el servicio lo revisa además cada pocos segundos, por si lo cambia otro programa.

Solo cambia los iconos que Nirvana dibuja en azul: las carpetas amarillas de Sevi
(`folder-open`, `folder-download`, `folder-home`, `folder-image`…) y los demás iconos
conservan su color. Tampoco cambian las carpetas a las que se da un color propio (`folder-red`,
`folder-green`, `folder-blue`…, las del diálogo «Crear nueva carpeta» de Dolphin): el tema
generado lleva una copia de cada una tal como la dibuja Nirvana.

### Iconos de cada estilo

En **Ajustes → Personalización → Tema del escritorio**, el grupo «Iconos de …» elige el
set del estilo activo y, si es Nirvana, activa o desactiva las carpetas con el color de
acento. Cada estilo recuerda su elección en `dots/quickshell/state/appearance.json`:

```json
"iconSets": {"i3": "sevi"},
"adaptiveFolders": {"current": false}
```

Sin entrada se usa el valor por defecto: Nirvana en Skyline, Groundwork, Deepin e i3, y Flat
Remix en Kali; las carpetas adaptativas están activas. Los sets son
`nirvana`, `sevi`, `flat-remix`, `whitesur`, `reversal` y `breeze`, y solo se ofrecen los
que tienen instaladas las variantes clara y oscura (el modo lo decide la paleta). Desde la
terminal:

```bash
python3 ~/.config/hypr/theme/theme-manager.py icons i3 --set sevi
python3 ~/.config/hypr/theme/theme-manager.py icons current --adaptive off
```

Si el set elegido se desinstala, el estilo vuelve a su valor por defecto. El interruptor
global anterior, `"folderColor": "original"`, sigue desactivando las carpetas adaptativas
en los estilos que no tengan su propia entrada.

### Cursor de carga

Mientras se genera y aplica una paleta (cambio de fondo de pantalla, de paleta, de modo, de
estilo o de iconos) el puntero muestra la animación de carga: `busy_cursor.py` cambia con
`hyprctl setcursor` a un tema generado, `HyprBusy`, en el que todas las formas son la animación
`progress` del cursor activo (`wait` o `left_ptr_watch` si no la tiene), y al terminar devuelve el
cursor y el tamaño de `gsettings`. Los ciclos del servicio que no cambian nada no lo muestran. Un
archivo `busy-cursor.json` en el estado guarda el cursor que hay que restaurar, de modo que si el
gestor se interrumpe, el siguiente lo devuelve. Para desactivarlo, `"busyCursor": false` en
`dots/quickshell/state/appearance.json`.

Para instalar o actualizar Nirvana en otro equipo:

```bash
python3 ~/.config/hypr/theme/install-nirvana
```

`install-nirvana` descarga `github.com/lethc/nirvana-icons` (clon superficial
en un directorio temporal) y ejecuta su `tools/install_theme.py --source`, que
construye los cinco temas desde el checkout; este repositorio no guarda copias
del arte ni de las herramientas. Solo necesita red, `git` y Python 3.12 o posterior: los PNG y los glifos de
Dolphin vienen ya hechos en el repositorio, sin Pillow ni `librsvg`. Las pruebas del
constructor están en `nirvana-icons/tests`.

Opciones: `--ref RAMA_O_TAG` (por defecto `main`), `--repo URL_O_RUTA` (o la
variable `NIRVANA_ICONS_REPO`) y `--source DIR` para usar un checkout existente
sin clonar, p. ej. `--source ~/Projects/nirvana-icons` al probar iconos nuevos.
Las demás opciones, como `--destination`, pasan al instalador.

Los SVG de `icons/` se conservan como vectores; los nombres que aún no tienen
SVG usan sus PNG ya hechos de `raster/`, que el constructor copia. El
repositorio ya no depende de archivos DCI. Se instala sin sudo en
`$XDG_DATA_HOME/icons` y conserva los demás temas. El paquete no cambia cursores.

El botón de paleta de la barra abre el selector con clic izquierdo. Clic
derecho recorre las paletas. El selector también activa/desactiva el horario.

```bash
~/.config/hypr/dots/.scripts/Hyprland/theme-switcher.sh list
~/.config/hypr/dots/.scripts/Hyprland/theme-switcher.sh ocean
~/.config/hypr/dots/.scripts/Hyprland/theme-switcher.sh bloody-carmine
~/.config/hypr/dots/.scripts/Hyprland/theme-switcher.sh light
~/.config/hypr/dots/.scripts/Hyprland/theme-switcher.sh dark
~/.config/hypr/dots/.scripts/Hyprland/theme-switcher.sh auto on
~/.config/hypr/dots/.scripts/Hyprland/theme-switcher.sh status
```

`light` y `dark` son alias de `rose-dawn` y `rose-midnight`. Cambiar un tema
manualmente desactiva el horario hasta volver a habilitarlo. El horario
inicial es 07:00 claro y 17:00 oscuro, con la zona horaria del sistema.
El servicio de usuario `hypr-theme.service` se inicia con Hyprland, revisa
cada minuto y evita instancias duplicadas. Cada revisión ejecuta un proceso
corto que carga la versión actual del gestor y sus adaptadores; así una
actualización del código no deja reglas antiguas de iconos en memoria que
puedan deshacer una selección manual. El gestor también es el único encargado
de seleccionar los iconos al iniciar sesión; autostart no impone otro tema.

Después de actualizar la implementación del propio servicio, reinícialo:

```bash
systemctl --user restart hypr-theme.service
```

Para registrar el servicio de usuario en una instalación nueva:

```bash
mkdir -p ~/.config/systemd/user
ln -s ~/.config/hypr/theme/hypr-theme.service ~/.config/systemd/user/hypr-theme.service
systemctl --user daemon-reload
```

Para cambiar las paletas/horas automáticas:

```bash
python3 ~/.config/hypr/theme/theme-manager.py schedule \
  --day-theme rose-dawn --night-theme ocean \
  --day-start 07:00 --night-start 17:00
```

## Botones de las ventanas GTK

**Posición.** Ajustes > Ventanas > Efectos > "Posición de los botones" guarda `windowButtonsSide` en
`quickshell/state/hyprland.json` y ejecuta `window_buttons_side.py`. Por defecto es `right`: minimizar, maximizar
y cerrar a la derecha. Con `left` van a la izquierda en el orden de macOS: cerrar, minimizar, maximizar. Los
colores son los mismos en ambos lados (rojo cierra, amarillo minimiza, verde maximiza).

- Hyprbar: `config/plugin/bar.lua` lee el lado (`user_settings.window_buttons_side()`), fija
  `bar_buttons_alignment` y añade los botones empezando por el más cercano al borde. El script recarga la
  configuración, así que cambia al instante.
- GTK 3 y 4: `gtk-decoration-layout` en las plantillas `templates/gtk{3,4}-settings.ini` (`{{DECORATION_LAYOUT}}`,
  `:minimize,maximize,close` o `close,minimize,maximize:`). GTK 4 y libadwaita toman antes el valor de gsettings
  (`org.gnome.desktop.wm.preferences button-layout`), que el script deja con el mismo texto. Las apps abiertas lo
  siguen al reabrirlas.
- Zen y Firefox siguen el layout de GTK al arrancar.

**Colores.** Hyprbar y GTK pintan los mismos tres: `window_buttons()` en `adapters.py` los calcula,
`theme-manager.py` los escribe en `colors.lua` (`windowMinimize`, `windowMaximize`, `windowClose`,
que lee `config/variable.lua`) y `gtk{3,4}-palette.css` (`rm_window_*`). En los temas claros, el rojo,
el amarillo y el verde de la paleta son tintas para texto sobre un fondo pálido (luminosidad OKLCH
0,50) y daban discos oscuros y apagados; cada uno conserva su matiz pero sube a la luminosidad y el
croma de un botón iluminado (rojo 0,70, amarillo 0,84, verde 0,77), como los de macOS. Los temas
oscuros usan los de la paleta, atenuados un 12 % en Deepin oscuro.

Las apps GTK y GNOME dibujan sus propios botones y siguen la misma regla que
Hyprbar: círculos de 14 px separados 9 px (`size` y `bar_button_padding` de
`config/plugin/bar.lua`; si cambias esos valores, cambia también el tamaño en
`gtk-3.0/widgets.css` y `gtk-4.0/widgets.css`) y, al señalar cualquiera, los
tres símbolos. Con los botones brillantes de Ajustes → Efectos, `window-buttons.css`
les da además el degradado y el aro fino de Hyprbar. Con **Ajustes →
Efectos → Mostrar solo el símbolo del botón señalado**,
`ensure-hyprbars-hover.py` también genera `gtk-N.0/window-buttons.css` (no
versionado) para que aparezca solo el del botón bajo el cursor. Las apps leen
el cambio al volver a abrirse (las que quedan en segundo plano, como Nautilus
con `nautilus -q`).

Zen Browser pinta los suyos con el mismo aspecto desde `templates/zen-userChrome.css` (círculos de
14 px, cara iluminada, aro fino y el símbolo al señalar el grupo). Su CSS se lee al arrancar Zen, así que los colores
de los botones, a diferencia del resto de la paleta, se actualizan en el siguiente arranque. Siempre llevan la cara
brillante; no siguen el interruptor de Ajustes → Efectos. Firefox no está integrado.

GTK 4 y libadwaita no necesitan nada más. GTK 3 solo marca el botón señalado,
no su grupo, así que `gtk-window-buttons/module.c` es un módulo mínimo que
añade la clase `window-buttons-hover`. `gtk_window_buttons.py` lo compila (hace
falta `gcc` y las cabeceras de GTK 3) en
`~/.local/share/hypr-theme/gtk3-window-buttons.so`, y `config/env.lua` lo añade
a `GTK3_MODULES`. En un equipo nuevo hay que cerrar sesión una vez después del
primer arranque para que las apps lo carguen.

La misma variable lleva `colorreload-gtk-module` (de `kde-gtk-config`) si está
instalado, para que las ventanas GTK 3 abiertas tomen los colores al cambiar de
tema: GTK 3 ignora `GTK_MODULES` y `gtk-modules` cuando existe `GTK3_MODULES`.

## Zen Browser

Zen lee `userChrome.css` una sola vez, al arrancar, así que el archivo no lleva ningún color
escrito: cada rol es una palabra de color del sistema que Gecko resuelve desde el tema GTK en uso
(`templates/zen-userChrome.css`). El gestor reescribe ese tema y le cambia el nombre en cada cambio de
paleta, de fondo de pantalla o de modo, y Zen se repinta solo, sin reiniciar. Hace falta reabrir Zen
una vez para cargar el CSS y que se abra con el módulo `colorreload` (véase `APPLICATIONS.md`).

| Rol | Palabra de color | Origen |
|---|---|---|
| fondo | `Canvas` | exacto |
| texto | `CanvasText` | exacto |
| atenuado | `GrayText` | exacto |
| selección | `Highlight` | exacto |
| acento y tinta sobre el acento | `AccentColor` / `AccentColorText` | exactos; ver abajo |
| acento al señalar | `LinkText` | exacto |
| superficie, superficie alterna, borde | `color-mix()` de las anteriores | aproximado: unos pocos puntos de diferencia |

Gecko no tiene palabra para la superficie, la superficie alterna ni el borde; las proporciones salen de
ajustarlas a todas las paletas. La superficie es más clara que el fondo en claro y más oscura en oscuro,
y se elige con `light-dark()`. La sugerencia elegida con las flechas en la barra de direcciones usa la selección y
el texto, como la pestaña activa, en lugar del color del espacio de Zen. `AccentColor` y `AccentColorText` son el acento y la tinta sobre él, pero
Gecko los entrega al revés en oscuro (toma el primer plano del botón `suggested-action` del tema), así
que `light-dark()` elige el correcto en cada modo. Si un cambio de ese botón en `gtk-3.0/widgets.css`
o una actualización de Zen mueve el reparto, hay que repetir la comprobación: abrir un Zen con un perfil
temporal (`gtk-browser.sh zen --no-remote --profile <carpeta>`) y una hoja que pinte franjas con cada
variable `--hypr-*`, y comparar con la paleta en claro y en oscuro.

## Paletas disponibles

Rosa · medianoche (`rose-midnight`), Rosa · amanecer (`rose-dawn`), Océano ·
aurora (`ocean`) y **Bloody Carmine** (`bloody-carmine`). Esta última integra
la paleta grafito/carmín de AizenVisuals. Su procedencia y las adaptaciones
para mantener el contraste están en [BLOODY-CARMINE.md](BLOODY-CARMINE.md).

## Deepin/UOS

**Deepin/UOS · claro** (`deepin-light`) combina el azul principal `#1F6EE7`
con fondo gris frío `#F4F5F7`, vistas blancas y texto grafito.
**Deepin/UOS · oscuro** (`deepin-dark`) parte del azul de referencia `#024CCA`
y conserva el fondo `#16171A`, con superficies de grafito y texto claro.
El acento se calibró a `#5594ED` para usarlo también en texto e iconos pequeños;
el azul original tenía un contraste de solo 2,11:1 sobre `surface`. Son perfiles
locales inspirados en Deepin/UOS con los colores de referencia indicados,
no una importación de su tema oficial.

En Deepin/UOS oscuro, los círculos rojo, amarillo y verde de Hyprbar usan
el 88 % de la intensidad RGB de la paleta para reducir su luminosidad.

Los contornos de las ventanas son neutros en ambos modos; el azul se reserva
para los controles y acentos de la interfaz.

El modo claro conserva el azul `#1F6EE7` y texto blanco en los botones. En
oscuro, el acento calibrado ofrece contraste 4,99:1 sobre las tarjetas y
5,84:1 sobre el fondo; los controles rellenos utilizan texto oscuro `#16171A`
y el hover usa `#7CAEF3`. Las selecciones tienen un fondo azul separado para
mantener legible el texto principal. Los bordes de ventana siguen neutros.
El nombre del workspace mantiene la negrita y el contorno adaptativo, que
con este acento pasa a oscuro y evita el halo blanco sobre letras azules.

Se pueden elegir desde el selector de la barra o con:

```bash
~/.config/hypr/dots/.scripts/Hyprland/theme-switcher.sh deepin-light
~/.config/hypr/dots/.scripts/Hyprland/theme-switcher.sh deepin-dark
```

Ambos perfiles participan en los adaptadores compartidos de GTK, Qt/Kvantum,
Quickshell, Hyprland, terminales y Canon. Para asignarlos al horario existente:

```bash
python3 ~/.config/hypr/theme/theme-manager.py schedule \
  --day-theme deepin-light --night-theme deepin-dark
```

## Añadir una paleta

Duplica uno de los JSON de `palettes`, cambia `id`, `name`, `mode` y sus
colores. El nombre de archivo debe coincidir con `id` (por ejemplo
`bosque.json` con `"id": "bosque"`). `mode` es `light` o `dark`; los colores
son `#RRGGBB`. Se pueden añadir tantas paletas como se desee sin duplicar
scripts ni motores de Neovim.

```bash
~/.config/hypr/dots/.scripts/Hyprland/theme-switcher.sh refresh
~/.config/hypr/dots/.scripts/Hyprland/theme-switcher.sh bosque
```

El daemon descubre paletas nuevas y cambios de archivos sin reiniciarse.
`refresh` vuelve a generar el tema elegido y recarga sus aplicaciones.
El estado y los archivos generados viven en
`$XDG_STATE_HOME/hypr-theme` (`~/.local/state/hypr-theme` por defecto).
No edites esos resultados; edita los JSON o las plantillas.

## Neovim y aplicaciones

Canon utiliza el motor compartido `canon-core` y el colorscheme
`canon-desktop`. Las sesiones abiertas se sincronizan cada segundo. Elegir
otro colorscheme local pausa la sincronización; `<leader>th` o
`:CanonDesktop` la restablece. Los siete nombres antiguos siguen funcionando.

Herdr y Kvantum necesitan plantillas porque no incluyen una paleta externa.
Edita `templates/herdr-base.toml` para cambiar sus opciones y ejecuta
`refresh`. Las opciones de otras aplicaciones siguen en sus configuraciones
habituales. Consulta [APPLICATIONS.md](APPLICATIONS.md) para los mecanismos
de recarga: algunas aplicaciones, incluido Foot, necesitan abrir una nueva
ventana para tomar una paleta diferente.

Los scripts antiguos de `~/Home/Scripts/automation/theme-switcher*.sh` son
ahora entradas compatibles al mismo gestor. `theme.yaml` se conserva como
referencia antigua y ya no controla el escritorio.

## Diagnóstico

```bash
systemctl --user status hypr-theme.service
journalctl --user -u hypr-theme.service -n 30
qs ipc -p ~/.config/quickshell call theme status
cat ~/.local/state/hypr-theme/last-apply.json
```

Los cambios se guardan con escrituras atómicas y un bloqueo compartido. Un
tema inválido se rechaza; el daemon conserva la paleta válida, recupera
salidas borradas y reintenta recargas fallidas. Las copias originales de la
instalación están en el directorio `backups/theme-system-20261011` del chat.

## Pruebas

```bash
PYTHONDONTWRITEBYTECODE=1 python -m unittest discover -s ~/.config/hypr/theme/tests
```

Las pruebas utilizan estado temporal y no cambian la paleta activa ni las preferencias de sesión.

## Prompt Zsh inspirado en Kali

`dots/zsh/kali-prompt.zsh` reemplaza Powerlevel10k con un prompt de dos líneas:
usuario@equipo, ruta y rama de Git en la primera; `$` (`#` para root) en la segunda.
Un comando fallido muestra su código de salida. Conserva el indicador de Yazi,
los atajos Vim, Atuin y los plugins de sugerencias y resaltado de `.zshrc`.
La referencia visual es [Kali-Like](https://github.com/clamy54/kali-like-zsh-theme);
el código del prompt y su integración con las paletas son propios.

La ruta es blanca en las paletas oscuras; en las claras usa el color de texto de la
paleta (negro si ese tampoco se leyera), en cualquier tema y también con el azul original.

El menú del icono de Arch también controla estos colores:

- **Color del tema**: consume `hypr-theme/current.json` y adapta el contraste del
  acento, marco, Git y errores a la paleta clara u oscura.
- **Azul original de Arch**: usa el azul `#2f8bfe` y cian `#81b3b2`, aproximados de la captura
  de referencia de Kali. No cambia la paleta de las demás aplicaciones.

La preferencia se lee de `quickshell/state/appearance.json`. Los cambios de la paleta, de la
preferencia o de `theme/prompt-colors.py` aparecen al siguiente prompt, también en shells que
llevan días abiertas (herdr las conserva); no se escribe ninguna preferencia desde Zsh. `zstat` evita
releer y analizar los JSON cuando no han cambiado. `theme/prompt-colors.py` solo
emite colores validados; nunca se ejecuta código procedente de esos archivos.

Abre una terminal nueva o ejecuta `source ~/.zshrc` para activar el nuevo prompt.
También se desactivan los hooks de P10k si ya estaban cargados. La configuración
anterior `.p10k.zsh` se conserva, pero no se carga ni se instala su paquete desde
`install-script`. No se añaden dependencias: Zsh, Git y Python ya estaban declarados.

El color de los directorios e iconos de `lsd` (alias `ls`, `ll`, `la`, `lla`),
GNU `ls` y el autocompletado de Zsh sigue también el acento mediante `LS_COLORS`.
En modo original usa el azul de Kali. Solo se sustituye la regla `di`: se
conservan las reglas de ejecutables, enlaces, extensiones y directorios con
permisos especiales. Los listados ya impresos no se recolorean; ejecuta de nuevo
el comando después de cambiar de tema.

`zsh-syntax-highlighting` se carga al final de `.zshrc`, después de Atuin, los
widgets personalizados y el tema. Así conserva sus hooks de redibujado incluso
cuando se desactiva P10k al recargar una terminal que ya estaba abierta.

## Variante de root e instalación en otras PC

El prompt de root usa siempre rojo `#d01020` para el usuario, `#` y directorios,
marco azul `#3d68b2` y la ruta en el color de texto de la terminal. No consulta las
preferencias del escritorio ni ejecuta el adaptador Python de colores como root.

`dots/install-script` enlaza `.zshrc` para el usuario y ejecuta el instalador de
root, además de seleccionar Zsh como shell. El tema compartido se copia a
`/usr/local/share/hypr-zsh/kali-prompt.zsh`, propiedad de root; no se enlaza a una
ruta que el usuario pueda modificar. Se añade un bloque al final de `/root/.zshrc`
y se conserva una copia anterior en `/root/.zshrc.before-hypr-kali`. Si el archivo
anterior era un enlace a una configuración de usuario, se respalda el enlace y
se crea una configuración independiente. Ejecutar el instalador varias veces
actualiza la copia sin duplicar el bloque ni sobrescribir el primer respaldo.

Para actualizar solo la configuración de root en una PC ya instalada:

```bash
sudo python3 ~/.config/hypr/theme/install-zsh-root.py
```

Después abre una nueva sesión de root (`sudo -i`). No hace falta reinstalar toda
la configuración. Las futuras ejecuciones de `install-script` incluyen este paso.
