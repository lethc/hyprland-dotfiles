# Apertura y tamaño de ventanas

La primera ventana de un espacio vacío se abre flotante y centrada, con un 80% del ancho y alto del monitor. Se respeta el espacio reservado por la barra y el dock; la altura de Hyprbars se incluye en ese tamaño. Los botones nativos de maximizar utilizan la zona flotante **Completa** de Snap; la maximización elegida con el teclado sigue disponible. Las ventanas normales siguientes se abren también flotantes, con un tamaño de hasta el 80% y un desplazamiento escalonado de unos 32–48 píxeles respecto a la ventana anterior del mismo monitor y workspace. La ventana existente conserva exactamente su tamaño y posición; no se divide la pantalla al abrir la segunda, tercera o cuarta aplicación. Al llegar a los bordes se busca otra posición dentro del área útil. Si la nueva ventana taparía por completo una ventana pequeña, se reduce únicamente la nueva para dejar parte de la anterior accesible. Las reglas particulares mantienen su prioridad. El espacio interno `special:quickshell-dock` queda excluido.

- `Super+H/J/K/L`: enfocar la ventana a la izquierda/abajo/arriba/derecha según el layout activo (dwindle, master, scrolling, etc.). Las flechas siguen disponibles como alternativa.
- `Super+Shift+H/J/K/L`: intercambiar la ventana en esas direcciones, igual que `Super+Shift+flechas`.
- `Super+Alt+L`: bloquear la sesión; sustituye a `Super+L`, ahora dedicado a enfocar hacia la derecha.

- `Super+F`: alternar flotante. Al activarlo para la única ventana del espacio, normaliza su tamaño y posición al 80%.
- `Super+Ctrl+C`: salir de maximizada/pantalla completa y recuperar el 80% centrado manualmente.
- `Super+Ctrl+F`: alternar maximizada voluntariamente.
- `Super+Shift+F`: alternar pantalla completa voluntariamente.

La proporción se ajusta en `config/window_geometry.lua`, mediante `geometry.ratio`. La apertura automática se conecta desde `config/window_rule.lua`; los atajos están en `config/keybind.lua`. Los mínimos de tamaño de cada aplicación pueden limitar la reducción.

- `Super+Ctrl+Shift+F`: alternar todas las ventanas del espacio actual entre flotantes y mosaico (si hay alguna flotante, todas pasan a mosaico; si no, todas pasan a flotantes). Excluye las ventanas minimizadas en el dock y los demás espacios. Al volver a flotante, recupera la posición y el tamaño guardados para cada ventana. Estas posiciones se conservan hasta recargar Hyprland.
- `Super+Alt+Espacio`: abrir el selector de layouts de Quickshell para el espacio activo del monitor. El layout anterior aparece primero y el actual al final: atajo + Enter alterna entre los dos últimos. Incluye Flotante (cascada), Dwindle, Scrolling, Master y Monocle. El historial se guarda en `$XDG_STATE_HOME/hypr/workspace-layout-history.json` (por defecto `~/.local/state/hypr/`), fuera del repositorio. Esc cancela sin cambiar el layout ni el historial.
- `Super+Ctrl+L`: alternar el layout del espacio actual entre scrolling y dwindle, conservando los demás espacios. Este ajuste dura hasta recargar Hyprland; las reglas de apertura no cambian.

Al cerrar ventanas de un grupo colocado con Snap y quedar una sola ventana principal flotante en ese workspace y monitor, se amplía automáticamente a la zona **Completa** de Snap Layout: área útil del monitor con sus márgenes, barra y decoración. No entra en fullscreen ni cambia el foco. Los diálogos, visores multimedia, ventanas fijadas y el espacio de minimizadas quedan excluidos; cerrar solo un diálogo no cambia el tamaño de su aplicación. Se conserva cualquier fullscreen que siga abierto y el mosaico elegido manualmente. Una ventana que se mueve, se redimensiona o cambia de espacio durante la comprobación no se recoloca. Las ventanas abiertas libremente en cascada conservan su tamaño y posición al cerrar las demás; moverlas tampoco redimensiona sus vecinas.

Los selectores de archivos y carpetas de XDG Desktop Portal (KDE, GTK, GNOME y otros backends) se tratan como ventanas auxiliares aunque sean de otro proceso y no anuncien una relación de padre. Se conservan flotantes y fuera de la colocación automática; abrirlos o cerrarlos no redistribuye su aplicación. Se centran sobre el padre declarado o, en su ausencia, la aplicación activa/anterior del mismo monitor y workspace. Sin un propietario identificable se centran en el área útil del monitor. La detección se basa en la identidad del portal, no en títulos traducidos como «Abrir», «Guardar» o «Select Project Root».

Las reglas particulares de `config/window_rule.lua` tienen prioridad sobre la geometría automática: si coinciden y especifican flotante/mosaico, tamaño, posición, centrado, pantalla completa/maximización, monitor/workspace, fijación, agrupación o restricciones de tamaño, la ventana queda fuera del reparto. Abrirla o cerrarla tampoco redistribuye las otras ventanas. Esto incluye `clipse-gui`; se conservan sus dimensiones y posición configuradas. Las reglas exclusivamente visuales (color, opacidad, sombras, bordes, animación) y de inactividad o foco no provocan esta exclusión. La detección usa etiquetas dinámicas internas con el mismo selector nativo de cada regla y conserva las etiquetas del usuario. Los atajos y Snap Layout elegidos manualmente siguen disponibles.

Al cerrar Kitty u otro cliente cuyo proceso ya se haya desconectado, el cierre se identifica por su dirección e identidad estable aunque Hyprland ya indique PID `-1`. Así, la ventana principal restante recupera la zona Completa; se mantienen las exclusiones de diálogos y reglas particulares y la protección frente a identidades reutilizadas.

`Super+rueda arriba/abajo` recorre los espacios normales con ventanas del monitor bajo el cursor; `Super+Ctrl+izquierda/derecha` usa el monitor enfocado. Se ordenan primero los espacios numéricos (1, 2, …, 10) y después los espacios con nombre, incluidos los extra. Al llegar a un extremo se continúa desde el otro. Se omiten espacios vacíos y especiales, incluido el de minimizadas; nunca se trasladan espacios desde otro monitor. Con un solo monitor se recorren los espacios presentes en él.

Al sacar una ventana de un grupo colocado con Snap mediante arrastre, recupera el 80% del monitor conservando el punto de agarre. El cambio de tamaño no salta: la ventana se transforma en unos 190 ms (12 pasos de 16 ms con una curva que frena al final, `geometry.restore_steps`; con 0 vuelve el salto inmediato), y el puntero conserva la misma posición relativa dentro del marco en cada paso. Si se suelta el botón a medias, la ventana cae en el tamaño final, y si se suelta sobre una zona de Snap, la animación se cancela y manda la zona. Vale para cualquier arrastre desde Hyprbars o la zona superior de la ventana, incluida la celda Completa. Un clic sin movimiento no cambia el tamaño. Las ventanas principales que quedan se redistribuyen: una usa la zona Completa y varias forman una cuadrícula adaptada al número y al área disponible. La ventana extraída queda flotante libre y no vuelve al reparto al abrir otra aplicación; elegir una zona de Snap la reincorpora. Al pasar a otro monitor adapta su tamaño y al soltar se mantiene dentro del área útil. Los diálogos, portales, ventanas fijadas, pantallas completas, mosaico manual y reglas particulares siguen protegidos. El seguimiento nativo distingue mover de redimensionar y valida dirección, PID e identidad estable. Tras recargar, se reconocen las celdas alineadas con los bordes del área útil.

La redistribución de un grupo de Snap de tres ventanas principales usa una mitad completa a la izquierda y dos cuartos apilados a la derecha, ocupando el área útil sin dejar un cuadrante vacío. Con cuatro ventanas de Snap se utiliza una cuadrícula simétrica de 2 × 2 al redistribuir el grupo tras extraer una ventana. Estas formas siguen disponibles en ambos monitores al elegir Snap manualmente; abrir aplicaciones ya no activa este reparto. El selector de Snap permite elegir manualmente la variante invertida, con la mitad grande a la derecha.

El módulo de layout de Quickshell permite elegir **Flotante (cascada)**,
**Dwindle**, **Scrolling**, **Master** o **Monocle** para el workspace visible
en su monitor. El menú se abre al pasar el cursor y no toma el foco. Elegir
un layout nativo convierte las ventanas principales en mosaico y suspende
su colocación flotante automática; las ventanas nuevas siguen ese modo.
Volver a Flotante recupera la colocación escalonada. Diálogos, visores, ventanas
fijadas y reglas particulares quedan excluidos. La elección es independiente
por workspace y dura hasta recargar Hyprland. `Super+Ctrl+L` utiliza el mismo
motor al alternar Dwindle/Scrolling.

Al arrastrar una ventana hasta los primeros 24 píxeles del borde superior se
muestra el selector de Snap y se previsualiza **Completa**. Soltar en ese borde
sin elegir otra zona ocupa el área útil del monitor, respetando barra, dock,
márgenes y Hyprbars; no activa fullscreen. Soltar sobre una zona del selector
aplica esa zona. Alejarse del borde y soltar fuera de las zonas cancela el ajuste.
La previsualización cambia con una transición de 180 ms y el movimiento y
redimensionado de ventanas usan una curva suave de 240 ms sin rebote.

El arrastre desde la barra termina al soltar el mismo botón que lo inició
(normalmente el izquierdo). Si se suelta en el borde superior, Completa se
aplica con esa única suelta, sin que la ventana siga al cursor ni requiera otro
clic. El puente conserva el evento original para la aplicación y Hyprland;
solo cierra un MOVE flotante propio que todavía siga activo.

## Botones de maximizar

Los botones nativos Wayland y XWayland y el botón de Hyprbar amplían la ventana
al mismo rectángulo **Completa** usado al soltar en el borde superior. Conservan
el modo flotante, los márgenes, la barra y la reserva del dock, con la animación
de movimiento existente. Se comunica el estado de maximizada a la aplicación, sin activar el fullscreen
interno del compositor. Las peticiones de restaurar y las de XWayland alternan
según la geometría real, incluso si el estado de las decoraciones difiere.
Una segunda pulsación recupera su geometría anterior; si esta ya no está
disponible o la ventana cambió de monitor/workspace, vuelve al 80% centrado.
Las solicitudes nativas se validan por dirección, PID e identidad estable y se
aplican al monitor de esa ventana, sin cambiar el foco ni mover sus vecinas.
El fullscreen de vídeo y los atajos de maximización nativa siguen disponibles.

Al minimizar al dock se guardan también las coordenadas y dimensiones del cliente,
su estado flotante/mosaico y su monitor. Restaurar desde un icono de aplicación o
una miniatura recupera ese rectángulo; solo se ajusta para caber en los límites
actuales si cambió el área disponible. La animación inversa queda confinada al
monitor de destino y no redimensiona ni recoloca las demás ventanas.
