# Paletas compartidas del escritorio

La fuente de colores es `palettes/*.json`. Quickshell, Hyprland, Canon.nvim y
los adaptadores de aplicaciones consumen esos mismos colores semánticos.
Los archivos de configuración se conectaron una vez mediante includes o
enlaces; cambiar una paleta solo regenera los colores y el estado compartido.

## Uso

El botón de paleta de la barra abre el selector con clic izquierdo. Clic
derecho recorre las paletas. El selector también activa/desactiva el horario.

```bash
~/.config/hypr/dots/.scripts/Hyprland/theme-switcher.sh list
~/.config/hypr/dots/.scripts/Hyprland/theme-switcher.sh ocean
~/.config/hypr/dots/.scripts/Hyprland/theme-switcher.sh light
~/.config/hypr/dots/.scripts/Hyprland/theme-switcher.sh dark
~/.config/hypr/dots/.scripts/Hyprland/theme-switcher.sh auto on
~/.config/hypr/dots/.scripts/Hyprland/theme-switcher.sh status
```

`light` y `dark` son alias de `rose-dawn` y `rose-midnight`. Cambiar un tema
manualmente desactiva el horario hasta volver a habilitarlo. El horario
inicial es 07:00 claro y 17:00 oscuro, con la zona horaria del sistema.
El servicio de usuario `hypr-theme.service` se inicia con Hyprland, revisa
cada minuto y evita instancias duplicadas.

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
