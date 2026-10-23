# Bloody Carmine

Paleta adaptada de [AizenVisuals/bloody-carmine-dotfiles](https://github.com/AizenVisuals/bloody-carmine-dotfiles),
revisión [`803d4e013fa665736aaa689740e34fc7edc6e0e7`](https://github.com/AizenVisuals/bloody-carmine-dotfiles/tree/803d4e013fa665736aaa689740e34fc7edc6e0e7).
Las capturas de referencia coinciden con el fondo `#101115` y el borde neutro
`#35353f` de sus archivos. El perfil se llama `bloody-carmine` y aparece como
**Bloody Carmine** en el selector de Quickshell.

## Colores y procedencia

Las rutas de esta tabla corresponden al repositorio de origen.

| Rol compartido | Color | Fuente |
| --- | --- | --- |
| `background` | `#101115` | README, Waybar, Quickshell y overrides de Kitty |
| `surface` | `#19191f` | Tarjetas de Quickshell y botones de Qt |
| `surfaceAlt` | `#1a1b21` | Pestañas inactivas de Kitty |
| `selection` | `#85364b` | Adaptación local: selección carmín visible sobre grafito |
| `border` | `#35353f` | Waybar, Quickshell y Kitty |
| `inactiveBorder` | `#29272e` | Adaptación local: borde grafito tenue |
| `activeBorder` | `#443d45` | Adaptación local: gris cálido para el borde activo |
| `text` | `#e8e4de` | Texto principal de Waybar, Quickshell y Kitty |
| `muted` | `#aaa5ad` | Texto secundario de Quickshell y Waybar |
| `accent`, `red` | `#d75b6e` | Acento declarado en README, Quickshell y rojo ANSI de Kitty |
| `accentHover` | `#ef8190` | Workspace urgente de Waybar y rojo ANSI brillante de Kitty |
| `onAccent` | `#101115` | Texto sobre workspace urgente de Waybar |
| `orange` | `#ff9262` | `STRAWBERRY_100` del tema GTK derivado de Graphite |
| `yellow` | `#f9e2af` | ANSI de Kitty, base Catppuccin Mocha |
| `green` | `#a6e3a1` | ANSI de Kitty, base Catppuccin Mocha |
| `cyan` | `#94e2d5` | ANSI de Kitty, base Catppuccin Mocha |
| `blue` | `#89b4fa` | ANSI de Kitty, base Catppuccin Mocha |
| `purple` | `#f5c2e7` | Magenta ANSI de Kitty, base Catppuccin Mocha |

El sistema compartido emplea `accent` tanto para texto como para controles
rellenos. Por eso combina el acento original `#d75b6e` con texto oscuro
`#101115`: contraste 5,04:1. La selección anterior `#241820` tenía contraste
1,00:1 contra `surfaceAlt`, por lo que apenas se distinguía. Ahora utiliza
`#85364b`, con contraste 2,15:1 contra la superficie y 6,31:1 con el texto
principal. Los controles usan texto claro sobre una selección fuerte cuando
el acento no alcanza contraste 4,5:1; el acento de la paleta se conserva.

Clipse pinta sus etiquetas URL con `theme_selected_bg_color`, que es un
fondo, no un color de texto. La paleta GTK3 incluye una corrección limitada
a `.main-window .url-link`: enlaces en `accentHover` cuando alcanza contraste
4,5:1 sobre las superficies; usa `accent` o `text` como alternativa en fondos
claros. Los enlaces seleccionados utilizan `text`. El módulo de recarga mantiene esta corrección en la aplicación
residente al cambiar de paleta; no se modifica el paquete de Clipse.

## Uso

```bash
~/.config/hypr/dots/.scripts/Hyprland/theme-switcher.sh bloody-carmine
```

El gestor genera los mismos includes y enlaces de todas las paletas. Canon
consume el estado compartido y conserva lualine con el fondo del editor. El
selector y el horario descubren el perfil sin reiniciar el servicio. Para
elegirlo por la noche con el horario existente:

```bash
python3 ~/.config/hypr/theme/theme-manager.py schedule --night-theme bloody-carmine
```

Las recargas de cada aplicación están descritas en [APPLICATIONS.md](APPLICATIONS.md).

Se importan los valores de color y se conservan las bases GTK, plantillas y
configuraciones propias. Los créditos de Catppuccin y Graphite se documentan
en [THIRD_PARTY.md del origen](https://github.com/AizenVisuals/bloody-carmine-dotfiles/blob/803d4e013fa665736aaa689740e34fc7edc6e0e7/THIRD_PARTY.md).
