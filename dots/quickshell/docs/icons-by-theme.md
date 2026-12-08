# Iconos que pide Quickshell, por tema de iconos

Generado el 2026-12-08 con `theme/icon_runtime.icon_map` (la misma resolución que usa Quickshell para Nirvana y Flat-Remix) sobre los temas instalados en `~/.local/share/icons`. ✓ = el tema (o los que hereda) lo trae; — = no.

Los glifos Material Symbols (`close`, `settings`, `apps`…) son una fuente, no iconos de tema, y no aparecen aquí.

## 1. Nombres fijos en el código

| Icono | Dónde | Nirvana-Light | Nirvana-Dark | Flat-Remix-Blue-Light | Flat-Remix-Blue-Dark | SeviDDE-dark |
|---|---|---|---|---|---|---|
| `application-x-executable` | respaldo de todo icono de app | ✓ | ✓ | ✓ | ✓ | ✓ |
| `view-grid` | dock | ✓ | ✓ | ✓ | ✓ | ✓ |
| `view-app-grid` | dock (lanzador) | — | — | — | — | — |
| `user-trash` | dock | ✓ | ✓ | ✓ | ✓ | ✓ |
| `user-trash-full` | dock | ✓ | ✓ | ✓ | ✓ | ✓ |
| `folder-downloads` | dock | ✓ | ✓ | ✓ | ✓ | ✓ |
| `dialog-error` | avisos de actualización | ✓ | ✓ | ✓ | ✓ | ✓ |
| `dialog-warning` | avisos de actualización | ✓ | ✓ | ✓ | ✓ | ✓ |
| `system-software-update` | actualizaciones | ✓ | ✓ | ✓ | ✓ | ✓ |
| `appointment-soon` | TickTick | ✓ | ✓ | ✓ | ✓ | ✓ |
| `audio-x-generic` | mezclador de audio | ✓ | ✓ | ✓ | ✓ | ✓ |
| `deepin-launcher` | barra Deepin (la ruta de Nirvana va fija) | ✓ | ✓ | ✓ | ✓ | — |
| `clipse-gui` | menú del escritorio | ✓ | ✓ | ✓ | ✓ | ✓ |
| `nwg-displays` | ajustes de pantallas | ✓ | ✓ | — | — | — |
| `google-chrome` | lanzador | ✓ | ✓ | ✓ | ✓ | ✓ |
| `zen-browser` | búsqueda universal | ✓ | ✓ | ✓ | ✓ | ✓ |
| `e-mail` | emojis | ✓ | ✓ | ✓ | ✓ | ✓ |

## 2. Tipos de archivo y carpetas (siempre de Nirvana)

`scripts/universal_thumbs.py` y `desktop-files.py` buscan estos nombres solo en `Nirvana` y `Nirvana-Fallback`, sea cual sea el tema activo; los nombres de tipo MIME (`application-pdf`, `audio-flac`…) se calculan a partir del archivo.

| Icono | En Nirvana |
|---|---|
| `inode-directory` | ✓ |
| `user-home` | ✓ |
| `folder-desktop` | ✓ |
| `folder-documents` | ✓ |
| `folder-downloads` | ✓ |
| `folder-music` | ✓ |
| `folder-pictures` | ✓ |
| `folder-videos` | ✓ |
| `folder-templates` | ✓ |
| `folder-publicshare` | ✓ |
| `x-office-document` | ✓ |
| `x-office-spreadsheet` | ✓ |
| `x-office-presentation` | ✓ |
| `text-x-generic` | ✓ |
| `text-x-markdown` | ✓ |
| `application-x-generic` | ✓ |
| `audio-x-generic` | ✓ |
| `video-x-generic` | ✓ |
| `image-x-generic` | ✓ |
| `ms-excel` | ✓ |

## 3. Iconos de las aplicaciones instaladas (dock, lanzador, tareas)

Quickshell muestra el `Icon=` de cada `.desktop` visible. Hay 145 aplicaciones, 3 con ruta absoluta (no dependen del tema).

| Tema | Con icono | Sin icono |
|---|---|---|
| Nirvana-Light | 138 / 142 | 4 |
| Nirvana-Dark | 138 / 142 | 4 |
| Flat-Remix-Blue-Light | 126 / 142 | 16 |
| Flat-Remix-Blue-Dark | 126 / 142 | 16 |
| SeviDDE-dark | 124 / 142 | 18 |

Los que faltan se resuelven con el tema por defecto de Qt o muestran `application-x-executable`.

### Aplicaciones sin icono, por tema

**Nirvana-Light** (4)

`dev.zellij.Zellij` (Zellij), `preferences-desktop-tablet` (Wacom Tablet finder), `mongodb-compass` (MongoDB Compass), `start-here-kde-plasma` (Welcome Center)

**Nirvana-Dark** (4)

Igual que Nirvana-Light.

**Flat-Remix-Blue-Light** (16)

`vscode` (Visual Studio Code), `dev.zellij.Zellij` (Zellij), `epsonscan2` (Epson Scan 2), `nirvana-gtk-lshw` (LSHW), `megabasterd` (MegaBasterd), `mongodb-compass` (MongoDB Compass), `nwg-displays` (Displays Settings), `nwg-look` (GTK Settings), `nirvana-plasma-theme-tools` (Plasma Global Theme Explorer), `nirvana-plasma-theme-tools` (Plasma Theme Explorer), `nirvana-plasma-theme-tools` (Qt6 Settings), `tintero` (Tintero), `tintero-mesa` (Tintero Mesa), `xgps` (xgps), `xgpsspeed` (xgpsspeed), `xiaomitool` (XiaoMiTool V2)

**Flat-Remix-Blue-Dark** (16)

Igual que Flat-Remix-Blue-Light.

**SeviDDE-dark** (18)

`anki` (Anki), `dev.zellij.Zellij` (Zellij), `epsonscan2` (Epson Scan 2), `nirvana-gtk-lshw` (LSHW), `preferences-desktop-tablet` (Wacom Tablet finder), `hwloc` (Hardware Locality lstopo), `mongodb-compass` (MongoDB Compass), `nwg-displays` (Displays Settings), `nwg-look` (GTK Settings), `start-here-kde-plasma` (Welcome Center), `nirvana-plasma-theme-tools` (Plasma Global Theme Explorer), `nirvana-plasma-theme-tools` (Plasma Theme Explorer), `nirvana-plasma-theme-tools` (Qt6 Settings), `tintero` (Tintero), `tintero-mesa` (Tintero Mesa), `xgps` (xgps), `xgpsspeed` (xgpsspeed), `xiaomitool` (XiaoMiTool V2)
