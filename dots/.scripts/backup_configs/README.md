# Escritorio de emergencia sin Quickshell

Ejecutar como el usuario de la sesión, **sin sudo**:

```bash
~/.scripts/backup_configs/restore_without_quickshell --check
~/.scripts/backup_configs/restore_without_quickshell --toggle
```

`--toggle` detecta el perfil configurado y activa el otro. También puedes elegirlo:

```bash
~/.scripts/backup_configs/restore_without_quickshell --legacy      # alias: --apply
~/.scripts/backup_configs/restore_without_quickshell --quickshell
~/.scripts/backup_configs/restore_without_quickshell --status
```

El primer cambio a legado usa las plantillas incluidas. Los siguientes recuperan
el último estado guardado de cada perfil, conservando los cambios que hagas en
ambos. `--quickshell` no exige instalar SwayNC. Elegir el perfil ya configurado no
reescribe archivos ni crea copias adicionales. `--status` informa la configuración
de autostart, no comprueba que los procesos estén funcionando.

Las referencias se guardan atómicamente en `backups/desktop-recovery/profiles.json`,
fuera de Git. Si no existen, se buscan respaldos anteriores compatibles. Si no hay
un respaldo válido de Quickshell, el script se detiene sin sustituir los archivos.


Sin argumentos equivale a `--check` y no modifica archivos ni procesos. Primero
comprueba dependencias y sintaxis. Actualmente falta SwayNC en este equipo:

```bash
sudo pacman -S --needed waybar rofi-wayland swaync
```

`--apply` copia antes todos los archivos/enlaces que va a reemplazar a
`~/.config/hypr/backups/desktop-recovery/FECHA/`, fuera de Git. Después detiene solo
la configuración principal de Quickshell, descarga su puente nativo (conserva
Hyprbars), devuelve las ventanas minimizadas a su origen, cambia configuraciones,
recarga Hyprland y arranca Waybar/SwayNC. Los cambios de autostart persisten al
reiniciar. Los registros de arranque quedan en ese respaldo. Si falla la recarga,
restaura los archivos y trata de arrancar otra vez Quickshell.

El comando inverso se imprime al terminar:

```bash
~/.scripts/backup_configs/restore_without_quickshell --undo ~/.config/hypr/backups/desktop-recovery/FECHA
```

También guarda una copia del perfil actual antes de deshacer y registra el perfil
restaurado para poder alternar después. No hay `git reset`,
no se eliminan datos personales de Quickshell/Clipse, no se instalan paquetes y
no se cambia el tema, monitor, idioma o versión de Hyprland. Al activar el perfil,
Git mostrará las configuraciones sustituidas como cambios locales: es intencional;
`--undo` recupera sus contenidos anteriores, incluidos cambios sin commit.

## Origen y compatibilidad

No es un downgrade completo del repositorio: los archivos anteriores a la primera
incorporación de Quickshell usaban `hyprland.conf`, incompatible con este escritorio
Lua de Hyprland 0.57. El perfil recupera la interfaz de Waybar/Rofi/SwayNC que sigue
en `dots/` y los atajos/reglas/Hyprbars históricos de `e72e357` (antes del desarrollo
actual). Los seis selectores Rofi se recuperaron de `5f64d8f`, antes de que se
convirtieran en redirecciones a Quickshell. Las copias están incluidas aquí, por
lo que no se necesita descargar nada ni consultar el historial al recuperar.

Adaptaciones: lanzador Rofi, selector de ventanas Wayland basado en IPC y Rofi,
`group.lock()` en lugar de `lock_active()`, acciones de Hyprbar con `hyprctl eval`
y `hl.dispatch`, desplazamiento de columnas antiguo sustituido por foco lateral.
Waybar se habilita para todos los monitores, también cuando solo está la laptop.
Se conservan los helpers actuales de temas/idioma/wallpaper y aplicaciones externas.
El dock y Snap de Quickshell no forman parte de este perfil; Hyprbar recupera sus
acciones antiguas (el botón «−» fijaba la ventana, no la aparcaba en el dock).

Atajos principales recuperados:

| Atajo | Acción |
| --- | --- |
| Super + N | Aplicaciones con Rofi |
| Super + Shift + N | Ventanas Wayland con Rofi |
| Super + V | Clipse GUI |
| Super + B | Marcadores con Rofi |
| Super + Shift + O | Configuraciones con Rofi |
| Super + I | Sesiones Herdr con Rofi |
| Super + Shift + P | Lugares con Rofi |
| Super + Ctrl + P | Wallpapers con Rofi |
| Super + Shift + M | Elegir buscador web |
| Super + M / Y / U | Google / Yandex / Bing |
| Super + Shift + U | Brave |
| Super + Shift + B | Reiniciar Waybar |

Los demás atajos históricos están en `legacy/config/keybind.lua`. Los scripts
personales externos siguen requiriendo las aplicaciones/rutas que ya utilizaban.
Para ejecutar la activación desde una TTY, exporta primero el
`HYPRLAND_INSTANCE_SIGNATURE` y `WAYLAND_DISPLAY` de la sesión correspondiente.

Verificación sin cambiar el escritorio:

```bash
cd ~/.config/hypr
python3 -m unittest discover -s tests -p test_desktop_recovery.py
```
