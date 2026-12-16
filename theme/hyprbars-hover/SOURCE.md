# hyprbars: hover individual

Fuente original: https://github.com/hyprwm/hyprland-plugins
Revisión instalada: d2427d4d15b36df40468f5a58bbd67cdba19835d.
`source.tar.xz` conserva el código original y su licencia BSD-3-Clause.
Todo es opcional. Ajustes > Ventanas > Efectos > «Botones de la barra de título»
guarda en `quickshell/state/hyprland.json` qué parches se cargan; sin ninguno
(por defecto) queda el plugin oficial de hyprpm:
- `hyprbarsIndividualHover` → `hover.patch`
- `hyprbarsGlossyButtons` → `glossy.patch`: botones con degradado, aro y brillo
  (textura de cairo por botón, guardada por tamaño, color y sombra). La sombra
  solo se dibuja sobre una barra oscura: con la barra clara (luma del color de
  la barra ≥ 0,5) solo ensuciaba el fondo. Las apps GTK copian la misma cara
  (`gtk_window_buttons.py`).
Se pueden combinar; la versión que informa el plugin cargado es `1.0-hover`,
`1.0-glossy` o `1.0-hover+glossy`.
`hover.patch` muestra el icono únicamente en su botón, excluye el espacio entre
círculos del hover y actualiza la barra al entrar/salir de cada botón.
Las acciones de clic y arrastre no se modifican.

`python3 theme/ensure-hyprbars-hover.py` sin argumentos iguala el plugin cargado
a los ajustes guardados. Con alguno activo compila contra los headers instalados,
comprueba su coincidencia con Hyprland y sustituye el plugin solo tras compilar.
Si falla la carga, restaura el plugin anterior. El autostart ejecuta este paso
tras hyprpm; después de un `hyprpm reload` manual, vuelve a ejecutarlo.
Una actualización de la API de Hyprland puede requerir actualizar esta fuente;
el plugin oficial permanece activo si no se puede construir la corrección.

Comprobación nativa: cerrar muestra solo ×, maximizar solo □, minimizar solo −;
al mover el cursor al espacio entre círculos o fuera del grupo no queda ningún
símbolo visible. Se verificó sin activar las acciones de los botones.
