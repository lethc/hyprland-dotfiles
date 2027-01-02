# Idioma de la sesión

Quick Settings ofrece **Español** (`es_ES.UTF-8`) e **English (United Kingdom)**
(`en_GB.UTF-8`). La elección es por usuario. No cambia la distribución de teclado,
los métodos de entrada Fcitx, la zona horaria ni el idioma del greeter de SDDM.
Los formatos regionales `LC_TIME`, `LC_NUMERIC`, etc. configurados expresamente se
conservan; sin una excepción regional se utiliza el nuevo `LANG`.

## Alcance y revisión de configuraciones

| Configuración | Integración y momento de aplicación |
| --- | --- |
| Quickshell: barra, dock, calendario, temas, ajustes, lanzador, ventanas y notificaciones | Textos propios y fechas cambian al instante; no se traducen títulos de ventanas, nombres de aplicaciones ni notificaciones recibidas. |
| Hyprland: atajos y aplicaciones hijas | `config/language.lua` lee la preferencia antes del autostart y al cambiarla. No se recarga el layout ni se mueven ventanas. |
| Lanzador/dock y herramientas abiertas por Quickshell | Reciben el entorno seleccionado incluso si Quickshell ya estaba abierto. |
| Servicios systemd y activación D-Bus | Se actualiza el entorno para procesos nuevos. Los portales y servicios residentes conservan su idioma hasta reiniciarlos o cerrar sesión. |
| GTK, KDE/Qt, Dolphin, portales, Clipse, utilidades GNOME | Usan el entorno de sesión; se escriben las preferencias de KDE. Necesitan sus catálogos de traducción y normalmente volver a abrirse. |
| Terminales y herramientas CLI | **Traducir la terminal** permite seguir el idioma de la interfaz (predeterminado) o usar los mensajes originales de cada programa. La integración de Zsh aplica la elección antes del siguiente comando. |
| Firefox y Zen | Se añade un bloque administrado en `user.js` de los perfiles registrados, preservando preferencias ajenas. Se aplica al reiniciar el navegador y requiere el paquete de idioma correspondiente. El instalador declara ambos paquetes de Firefox; Zen gestiona sus paquetes desde su configuración de idioma. |
| VS Code / VSCodium | Si existe `argv.json`, actualiza únicamente `locale`, conservando comentarios y otras opciones. Español requiere la extensión oficial **Spanish Language Pack** (`MS-CEINTL.vscode-language-pack-es`). El inglés incorporado de VS Code usa `en`; no dispone de un catálogo británico independiente. |
| Qutebrowser | Sus diálogos Qt heredan la sesión y `Accept-Language` sigue la preferencia al volver a cargar la configuración. |
| Telegram, Obsidian, Discord y otras apps con idioma propio | El entorno proporciona la preferencia del sistema. Una selección explícita dentro de la app puede prevalecer. No se modifican bases de datos privadas, cuentas ni almacenes Chromium mientras están abiertos. |
| Neovim, Emacs, MPV, Yazi y otras herramientas | Reciben la preferencia al iniciarse; sus plugins, prompts y cadenas sin catálogo no adquieren traducciones que la aplicación no proporciona. |
| Scripts que analizan salida de herramientas | Sus `LC_ALL=C` locales se mantienen deliberadamente para no romper parsers de Wi-Fi/VPN/audio. No fijan el idioma de la interfaz de otras aplicaciones. |

Una variable de idioma no puede traducir todas las aplicaciones ni cambiar el
texto de procesos ya iniciados. Para completar el cambio de sesión, guarda el
trabajo y cierra sesión voluntariamente. El selector nunca cierra aplicaciones.
Las aplicaciones con selector propio deben usar el idioma del sistema o elegir
el mismo idioma manualmente.

## Idioma independiente de la terminal

En **Ajustes rápidos → Idioma de la interfaz → Traducir la terminal**:

- Activado: los comandos siguen Español o English (United Kingdom).
- Desactivado: `LANG=C.UTF-8`, `LC_MESSAGES=C` y `LANGUAGE=C` solicitan los mensajes originales
  de las herramientas, normalmente en inglés. Se elimina `LC_ALL` para que no
  anule la elección, manteniendo Unicode y los formatos
  regionales `LC_TIME`, `LC_NUMERIC`, etc. que hayas configurado expresamente.

La preferencia se guarda en el estado del usuario, fuera del repositorio, y se
conserva al cambiar el idioma del escritorio. Cambiar solo esta opción no escribe
preferencias de aplicaciones, ni modifica el entorno de Hyprland, D-Bus o systemd.
Las aplicaciones que se ejecuten desde la propia terminal sí heredan su entorno.

`terminal.sh` carga `terminal-environment.sh`; `.zshrc` lo registra en `precmd` y
`preexec` sin reemplazar los hooks existentes. Las terminales abiertas antes de
instalar esta integración necesitan abrirse otra vez o ejecutar `source ~/.zshrc`.
Los procesos que ya están ejecutándose conservan su idioma.

También puede seleccionarse por CLI:

```bash
python3 ~/.config/hypr/language/manager.py terminal original
python3 ~/.config/hypr/language/manager.py terminal interface
```

El instalador ya ejecuta `manager.py render`, que genera ambos entornos respetando
la preferencia guardada. No se necesitan paquetes adicionales.

## Texto fijo de Rofi, Hyprlock y scripts

`ui_strings.py` es el catálogo común de textos propios en español e inglés
británico. El selector genera variables de Rofi y un include de Hyprlock, de
forma independiente de las paletas: cambiar de tema no vuelve a fijar el idioma.

- **Rofi:** los temas principales y de búsqueda usan `HYPR_LANG_SEARCH*` con
  valores Rasi de tipo string. Los scripts de búsquedas, archivos, marcadores,
  sesiones, portapapeles y fondos consultan el catálogo. Se conserva el icono del
  prompt y se mantienen los nombres de archivos, consultas, URLs e identificadores
  usados para ejecutar acciones. Los prompts personalizados de bookmenu se respetan.
- **Hyprlock:** contraseña, acceso denegado, huella y fecha siguen el selector.
  `generated/hyprlock.conf` contiene únicamente textos, sin colores. La adaptación
  conserva la geometría, PAM, huella habilitada, tiempos de reintento y las demás
  opciones de bloqueo. Un bloqueo que ya esté abierto conserva los mensajes hasta
  la próxima apertura; no se termina ni reinicia un bloqueo activo.
- **Notificaciones propias:** capturas, OCR, batería y fecha/hora consultan las
  traducciones al producir el mensaje. El observador de batería lee la selección
  en cada notificación, sin fijar el idioma de todo el bucle. Los parsers de ACPI
  continúan usando `LC_ALL=C`.

`manager.py render` prepara los includes y adapta la configuración de Hyprlock
sin cambiar el idioma seleccionado ni reiniciar aplicaciones. El instalador lo
invoca automáticamente. Si no existe configuración de Hyprlock, usa
`templates/hyprlock.conf.in`; si existe, conserva sus ajustes y guarda una copia
original antes de insertar las referencias al catálogo.

Los scripts Bash/POSIX pueden cargar `language/session.sh` y utilizar
`hypr_text clave [argumentos]`. No se traducen los identificadores de acciones.
El entorno para shells vive en `environment.sh`; Hyprland lee
`environment.conf` como datos literales, sin ejecutar código shell. El estado y
los includes generados están fuera del repositorio y no se suben a GitHub.

## Estado y seguridad

`~/.local/state/hypr-language/` contiene el estado, el entorno y las copias de
seguridad originales. Se respeta `XDG_STATE_HOME` y `XDG_CONFIG_HOME`. Las
preferencias se escriben atómicamente; un fallo de escritura revierte las
preferencias modificadas. Los fallos de propagación a servicios se muestran en
el panel, sin fingir que esos servicios ya cambiaron.

El gestor genera `~/.config/environment.d/90-hypr-language.conf`, la preferencia
`~/.config/locale.conf`, `plasma-localerc` y la sección `Locale` de `kdeglobals`.
Conserva el resto de sus ajustes. Limpia el override `LC_ALL` para permitir que
`LANG` y `LC_MESSAGES` surtan efecto. No necesita privilegios para cambiar de
idioma una vez generadas ambas locales.

```bash
python3 ~/.config/hypr/language/manager.py status
python3 ~/.config/hypr/language/manager.py set es
python3 ~/.config/hypr/language/manager.py set en_GB
qs ipc call language status
qs ipc call settings open language
```

`install.sh` genera `es_ES.UTF-8` y `en_GB.UTF-8` y elige uno de los dos la primera
vez, según el idioma del sistema. También instala `qt5-translations`, `qt6-translations`, `firefox-i18n-es-es` y
`firefox-i18n-en-gb`. Si falta una locale, el selector informa del error sin
escribir una preferencia inválida. La instalación de paquetes sí necesita sudo.

Pruebas sin tocar preferencias reales:

```bash
python3 -m unittest discover -s language/tests
QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner \
  -input dots/quickshell/tests/qml/tst_language.qml
```

Referencias de las interfaces utilizadas:

- [Entorno de servicios systemd](https://www.freedesktop.org/software/systemd/man/latest/environment.d.html).
- [Entorno de activación D-Bus](https://dbus.freedesktop.org/doc/dbus-update-activation-environment.1.html).
- [Idioma de VS Code y argv.json](https://code.visualstudio.com/docs/configure/locales).
- [Negociación de locales de Firefox](https://firefox-source-docs.mozilla.org/intl/locale.html).
