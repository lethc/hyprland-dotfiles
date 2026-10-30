# Alternar interfaces conservando los atajos actuales

```bash
~/.scripts/backup_configs/restore_without_quickshell --check
~/.scripts/backup_configs/restore_without_quickshell --toggle
```

También admite `--legacy` (alias `--apply`), `--quickshell`, `--status` y
`--undo RUTA_RESPALDO`. Sin argumentos solo comprueba dependencias. Ejecutar como
el usuario de la sesión, sin sudo. Instalar lo que indique la comprobación; las
aplicaciones principales son `waybar`, `rofi`, `swaync` y `clipse-gui`.

## Qué cambia

El modo alternativo cambia el arranque de Quickshell por Waybar/SwayNC y conecta
los **atajos actuales** a `legacy_actions.py`. Conserva combinaciones, descripciones,
aplicaciones personales, reglas y geometría actuales. No instala mapas históricos
de teclado ni restaura estilos antiguos de Hyprbar. Al volver a Quickshell conserva
también las modificaciones de atajos que hayas hecho en el otro modo.

| Función actual | Alternativa con el mismo atajo |
| --- | --- |
| Lanzador universal / Apps | Rofi drun |
| Ventanas | Selector Wayland con Rofi |
| Portapapeles | Clipse GUI |
| Web, Herdr, marcadores, configuraciones, lugares, fondos | Selectores Rofi |
| Ajustes rápidos | Panel de SwayNC |
| Opciones de sesión | Selector Rofi con confirmación |
| Lista de atajos | Rofi, consultando los atajos vigentes de Hyprland |
| Minimizar | Aparcamiento del adaptador existente; restauración desde el selector de ventanas |
| Reiniciar barra | Reiniciar Waybar |

Escape deja de enviar instrucciones al editor de controles de Quickshell. Los
botones de Hyprbar conservan sus acciones actuales: minimizar pasa por el adaptador
alternativo. Se habilitan las solicitudes nativas de maximizar en ausencia del
puente de Quickshell. Las reservas de barra corresponden a Waybar; sus paneles no
replican todas las funciones del dock, buscador universal o Snap visual de Quickshell.

Solo se incluyen las copias históricas de los seis selectores de Rofi (`5f64d8f`),
porque los scripts habituales se habían convertido en redirecciones a Quickshell.
Los perfiles antiguos que restauraban atajos históricos ya no se reutilizan al
activar el modo alternativo. `--undo` sigue permitiendo una restauración explícita
exacta de un respaldo elegido por el usuario.

## Respaldos y reversión

Antes de cambiar se copian archivos/enlaces a
`~/.config/hypr/backups/desktop-recovery/FECHA/` (ignorado por Git). El script detiene
solo la configuración principal de Quickshell y descarga su puente nativo,
conserva Hyprbars y devuelve las ventanas minimizadas a su origen. Las referencias
de perfiles se guardan atómicamente en `profiles.json` dentro de ese directorio.
Los cambios de autostart persisten tras reiniciar; `--status` describe la
configuración, no la salud de los procesos. Las preferencias personales de
Quickshell/Clipse no se borran, y no se cambian temas, idiomas o monitores.

Los cambios de configuración se verán como modificaciones locales en Git mientras
esté activo el modo alternativo. No se realiza `git reset`. Para volver:

```bash
~/.scripts/backup_configs/restore_without_quickshell --quickshell
```

Si falla una activación, el script recupera la copia previa e intenta arrancar la
interfaz anterior. No inventa una configuración de Quickshell cuando falta un
respaldo válido. Para usarlo desde una TTY, exporta primero los valores correctos
de `HYPRLAND_INSTANCE_SIGNATURE` y `WAYLAND_DISPLAY` de la sesión.

Pruebas sin tocar la sesión:

```bash
cd ~/.config/hypr
python3 -m unittest discover -s tests -p test_desktop_recovery.py
```
