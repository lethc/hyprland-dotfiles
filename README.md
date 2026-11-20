# hyprland-dotfiles

<img width="1916" height="1080" alt="imagen" src="https://github.com/user-attachments/assets/8eac978f-bf2a-4e8f-b506-62cc6d42d15c" />


## Esquinas de las ventanas

Las ventanas de Hyprland usan un radio de 20 px, igual que los paneles principales
de Quickshell. La regla para ventanas en mosaico conserva ese radio y sigue
omitiendo sus sombras. Los menús compactos usan 12 px y el dock, 24 px.

## Gestos del trackpad

Los gestos se definen en `config/gestures.lua`.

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
La distancia es de 300 unidades y el umbral de confirmación del 35 %.
Los paneles conservan sus animaciones de apertura y cierre; Snap usa su
transición de geometría y la minimización utiliza la animación del dock.
