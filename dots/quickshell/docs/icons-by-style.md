# Iconos de cada estilo de escritorio de Quickshell

Los cinco estilos del selector «Escritorio» (Skyline, Groundwork, Deepin / UOS, Kali Linux e i3) comparten
servicios, ventanas emergentes y controles; lo que cambia es qué barra, dock y lanzador se dibujan y qué
tema de iconos se aplica. Este listado sale de leer el código (`core/DesktopStyle*.qml`, `modules/`, `panels/`,
`widgets/`, `theme/icon_runtime.py`), no de ejecutar Quickshell.

Hay dos clases de iconos:

- **Iconos de tema**: se piden por nombre y los resuelve el tema de iconos activo (Nirvana, Flat-Remix, SeviDDE).
- **Glifos Material Symbols Rounded**: son una fuente (`apps`, `close`, `settings`…) y no cambian con el tema.

## Resumen

| Estilo (`id`) | Tema de iconos | Barra | Dock | Iconos de aplicaciones en | Lanzador |
|---|---|---|---|---|---|
| Skyline (`current`) | `Nirvana-Light` / `Nirvana-Dark` | superior | sí | barra (`Taskbar`) y dock | `AppLauncher` |
| Groundwork (`bottom`) | `Nirvana-Light` / `Nirvana-Dark` | inferior | no | barra (`BottomTasks`) | `AppLauncher` |
| Deepin / UOS (`deepin`) | `Nirvana-Light` / `Nirvana-Dark` | inferior (`DeepinBar`) | no | barra (`BottomTasks`) | `DeepinLauncher` |
| Kali Linux (`kali`) | `Flat-Remix-Blue-Light` / `-Dark` | superior compacta | sí | barra (`Taskbar`) y dock | `AppLauncher` |
| i3 (`i3`) | `Nirvana-Light` / `Nirvana-Dark` | inferior (`I3Bar`, `I3Tabs`) | no | ninguno (solo texto) | `AppLauncher` |

`theme/icon_runtime.selected_theme` elige el tema: `current`, `bottom`, `deepin` e `i3` → `Nirvana-<modo>` y `kali` →
`Flat-Remix-Blue-<modo>`. El modo es el de la paleta activa. Es el valor por defecto de cada estilo: en
Ajustes → Tema del escritorio → «Iconos de …» se puede elegir otro set (SeviDDE, WhiteSur…) y el estilo lo recuerda.

Para Nirvana y Flat-Remix, Quickshell resuelve los nombres con el mapa `icon-map.json`
(`icon_runtime.icon_map`); con SeviDDE y SeviDDE-dark usa `Quickshell.iconPath`, o sea el tema de iconos de Qt.

## Iconos de tema fijos en el código

| Icono | Dónde | Estilos |
|---|---|---|
| `application-x-executable` | respaldo de cualquier icono de aplicación (barra, dock, tareas) | todos |
| `view-grid`, `view-app-grid` | botón de aplicaciones del dock | Skyline, Kali |
| `user-trash`, `user-trash-full` | papelera del dock | Skyline, Kali |
| `folder-downloads` | carpeta de descargas del dock | Skyline, Kali |
| `deepin-launcher` | botón del lanzador de la barra Deepin (ruta fija a `Nirvana/places/64`; con Nirvana como tema es el mismo icono; si falta, se usa el glifo `apps`) | Deepin / UOS |
| `dialog-error`, `dialog-warning`, `system-software-update` | avisos de actualizaciones | todos |
| `audio-x-generic` | mezclador de audio cuando una app no trae icono | todos |
| `clipse-gui`, `nwg-displays` | menú del escritorio y ajustes de pantallas | todos |

Todos resuelven en `Nirvana-*`, Flat-Remix y SeviDDE salvo `view-app-grid`, que no existe en ninguno de los
tres: el dock cae en su respaldo. `nwg-displays` solo lo traen los temas Nirvana.

Aparte, la búsqueda universal y los iconos del escritorio buscan los tipos de archivo (`folder-*`,
`x-office-*`, `text-x-markdown`, `inode-directory`, `user-home`, MIME calculados como `application-pdf`…)
**siempre en Nirvana**, con cualquier estilo. Su lista está en [icons-by-theme.md](icons-by-theme.md).

## Iconos de aplicaciones

Cada estilo muestra el `Icon=` de los `.desktop` visibles (145 en tu equipo) en la barra de tareas y, en Skyline y
Kali, en el dock. Cuántas resuelve cada tema:

| Estilo | Tema | Aplicaciones con icono | Sin icono |
|---|---|---|---|
| Skyline, Groundwork, Deepin / UOS, i3 | Nirvana-Light / Dark | 138 / 142 | Zellij, Wacom Tablet finder, MongoDB Compass, Welcome Center |
| Kali Linux | Flat-Remix-Blue-Light / Dark | 126 / 142 | 16 (lista en [icons-by-theme.md](icons-by-theme.md)) |
| Cualquiera, si se elige SeviDDE | SeviDDE / SeviDDE-dark | 124 / 142 | 18 (lista en [icons-by-theme.md](icons-by-theme.md)) |

En i3 la barra no dibuja iconos de aplicaciones; sí aparecen en el lanzador y en el selector de ventanas.

## Glifos Material Symbols por estilo

**Comunes a todos los estilos** (módulos de la barra, bandeja, popups de estado, menú rápido, lanzador;
lista parcial, los que aparecen escritos literalmente en el código):
`add_circle`, `apps`, `check`, `checklist`, `close`, `desktop_windows`, `hourglass_empty`, `language`, `lock`,
`memory`, `monitoring`, `palette`, `picture_in_picture`, `power_settings_new`, `present_to_all`, `remove`,
`restart_alt`, `settings`, `speed`, `sticky_note_2`, `storage`, `swap_horiz`, `system`, `task_alt`,
`verified_user`, `wallpaper`, `warning`, `widgets`.

**Dock** (Skyline y Kali; menú del dock y de sus iconos): `add`, `apps`, `close`, `description`,
`desktop_windows`, `download`, `file_copy`, `folder_open`, `folder_shared`, `home`, `image`, `keep`, `movie`,
`music_note`, `open_in_new`, `remove`, `visibility`; el menú de ajustes usa `check`.

**Groundwork**: ninguno propio; la barra inferior reutiliza los comunes y los iconos de aplicaciones.

**Deepin / UOS**: `search` y `view_agenda` en la barra, `apps` como respaldo del icono del lanzador, y en
`DeepinLauncher` `description`, `desktop_windows`, `folder`, `image` y `power_settings_new`. Las caras de los controles
usan `widgets` como glifo por defecto.

**Kali Linux**: ninguno propio; cambia colores y proporciones, y comparte barra y dock con Skyline.

**i3**: ninguno; `I3Bar` e `I3Tabs` son texto en `DejaVu Sans Mono` (con flechas `↓ ↑` en la velocidad de red).

## Límites

- Los nombres que se construyen en tiempo de ejecución (iconos de notificaciones, de la bandeja, de los menús
  globales de las aplicaciones, tipos MIME) no se pueden enumerar leyendo el código.
- La lista de glifos incluye solo los literales con la forma `icon: "nombre"` o `text: "nombre"` en componentes con la
  fuente Material; los catálogos que los componen por otra vía (p. ej. `ControlCatalog.js`) pueden tener más.
