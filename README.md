# hyprland-dotfiles

<img width="1916" height="1080" alt="imagen" src="https://github.com/user-attachments/assets/8eac978f-bf2a-4e8f-b506-62cc6d42d15c" />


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
