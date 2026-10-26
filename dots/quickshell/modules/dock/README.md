# Dock de Quickshell

Dock integrado con la paleta del escritorio, disponible por defecto en ambas pantallas. Cuando el monitor no tiene ventanas visibles, el dock permanece a la vista; también cuando todas sus ventanas están minimizadas. Se consideran el workspace actual, las ventanas fijadas y los espacios especiales abiertos, independientemente en cada monitor. Al abrir o restaurar una ventana vuelve al ocultamiento automático: mantén el cursor en el borde inferior durante el tiempo configurado para mostrarlo. En fullscreen, incluido el de reproductores web, el dock se oculta siempre en esa pantalla y el sensor queda desactivado, incluso con el ocultamiento automático apagado. Al salir de fullscreen se recupera el modo configurado. Las ventanas maximizadas permiten mostrarlo normalmente.

## Secciones y controles

1. **Fijadas:** al iniciarse por primera vez copia las aplicaciones fijadas del launcher. Después conserva su propia lista y orden.
2. **Recientes:** aplicaciones usadas o abiertas, excluyendo las fijadas. El punto indica que siguen ejecutándose; las aplicaciones recientes cerradas pueden abrirse de nuevo.
3. **Descargas, ventanas minimizadas y Papelera:** Descargas inicia esta sección; cada ventana minimizada muestra una captura estática con el icono de su aplicación en la esquina inferior derecha. Papelera siempre queda al final.

| Acción | Resultado |
| --- | --- |
| Clic en una aplicación | La abre si está cerrada o recupera su última ventana utilizada y la trae al frente si es flotante, conservando su tamaño y posición. Clics sucesivos recorren sus ventanas; en Telegram, un visor multimedia abierto conserva la prioridad sobre la ventana principal de su mismo proceso y workspace. |
| Mayús + clic | Solicita otra ventana/instancia a la aplicación mediante su entrada de escritorio. Cada aplicación decide si permite otra instancia. |
| Clic derecho | Abre el menú para fijar/quitar, activar o minimizar sus ventanas. |
| Clic central en una aplicación abierta | Minimiza su ventana activa o una de sus ventanas visibles. |
| Arrastrar una aplicación fijada sobre otra | La coloca antes de la aplicación de destino y guarda el orden. |
| Clic en una ventana minimizada | La restaura a su workspace de origen, la enfoca y la trae al frente si es flotante. |
| Clic en Descargas/Papelera | Abre esa ubicación en el gestor de archivos. No elimina archivos. |

Las aplicaciones sin entrada `.desktop` también aparecen mientras están abiertas, con un icono genérico cuando no se puede resolver otro. Para fijarlas o lanzarlas de nuevo necesitan una entrada de escritorio.

El orden de recientes depende del uso y no se arrastra. Clic derecho → **Excluir de recientes** oculta esa aplicación de esta sección, incluso si se vuelve a abrir. La lista se guarda en `excludedRecents` dentro de `state/dock-state.json`; los estados anteriores se cargan con una lista vacía. La exclusión no afecta a las fijadas, las ventanas minimizadas ni el historial del launcher. Para recuperarla, busca la aplicación en el launcher y usa clic derecho → **Mostrar en recientes**; también está disponible en el menú de un icono fijado del dock. El límite de miniaturas evita que muchas ventanas ocupen toda la pantalla; las restantes se restauran desde «Más ventanas minimizadas».

## Personalización

Clic derecho en una línea separadora o en el margen vacío del dock abre sus ajustes: **Ocultar automáticamente**, **Ampliar iconos al pasar el cursor** y **Posición en la pantalla → Izquierda / Abajo / Derecha**. Las marcas muestran el estado actual. Los cambios se guardan en `config/dock.json` para ambas pantallas. El menú del icono de una aplicación sigue mostrando sus propias acciones.

Edita **`config/dock.json`**, relativo a la raíz de Quickshell. Los cambios se recargan automáticamente. La paleta sigue `core/Theme.qml`; no hace falta duplicar los colores del tema.

```json
{
  "enabled": true,
  "position": "bottom",
  "monitor": "all",
  "iconSize": 48,
  "magnification": 1.45,
  "magnificationEnabled": true,
  "separatorWidth": 28,
  "spacing": 12,
  "padding": 10,
  "margin": 10,
  "radius": 22,
  "autoHide": true,
  "edgeSize": 2,
  "showDelay": 100,
  "hideDelay": 650,
  "animationDuration": 180,
  "recentLimit": 5,
  "maxMinimized": 8
}
```

- `position`: `bottom`, `left` o `right`. La orientación, los separadores, las etiquetas, los menús y la dirección del arrastre se adaptan.
- `monitor`: `all`, `focused` o un nombre concreto, por ejemplo `HDMI-A-1` o `eDP-1`.
- `iconSize`: tamaño base en píxeles, entre 24 y 80. Se reduce automáticamente cuando falta espacio.
- `magnification`: escala máxima entre 1 y 1.8. El valor 1 desactiva la ampliación.
- `magnificationEnabled`: activa o desactiva el efecto sin perder la escala configurada. Si se reactiva con escala 1, se recupera la escala inicial 1.45.
- `separatorWidth`: espacio de cada separador a lo largo del dock, entre 16 y 64 px; 28 px por defecto para facilitar el clic derecho.
- `spacing`, `padding`, `margin` y `radius`: separación entre iconos, espacio interior, distancia al borde y redondeado.
- `autoHide`: al desactivarlo el dock queda fijo y reserva su área para las ventanas en mosaico o maximizadas. En fullscreen se oculta y libera esa reserva. En modo automático no reserva espacio.
- `edgeSize`: grosor del sensor del borde, entre 1 y 8 píxeles.
- `showDelay`, `hideDelay`, `animationDuration`: milisegundos de espera y animación.
- `recentLimit`: máximo de aplicaciones recientes, entre 0 y 12.
- `maxMinimized`: número de ventanas minimizadas mostradas individualmente, entre 1 y 20.

Evita listas fijadas excesivamente largas, especialmente en pantallas pequeñas con orientación vertical. Reduce tamaño, separación o número de iconos para ese caso.

## Animación de lámpara

Al minimizar desde el dock, Super+M, Hyprbar o un botón nativo de la aplicación, una captura de la ventana se estrecha y se absorbe hacia su icono durante aproximadamente medio segundo. El dock se muestra durante el efecto; se adapta a su posición inferior, izquierda o derecha y al monitor de origen. La captura vive solo en la GPU y se libera al terminar. No intercepta el ratón ni el teclado. Si no hay captura, el dock está desactivado o hay fullscreen, se minimiza normalmente. La cola serializada y un límite de espera evitan bloquear las acciones si la captura falla. Restaurar conserva su comportamiento actual.

El efecto usa `assets/shaders/dock-genie.vert.qsb` y `.frag.qsb`; sus fuentes GLSL están al lado. Si se editan, recompila con `/usr/lib/qt6/bin/qsb --qt6 -o archivo.qsb archivo`.

## Minimizar y restaurar en Hyprland

Las ventanas se mueven silenciosamente a **`special:quickshell-dock`**. No se muestra ese workspace, no se selecciona en la barra y sus ventanas se excluyen de la lista de tareas y del selector superior. La aplicación sigue ejecutándose.

Las miniaturas usan `ScreencopyView` y el protocolo nativo `hyprland-toplevel-export-v1`: capturan únicamente la ventana correspondiente, incluso en el workspace reservado, sin mostrarlo ni enfocar la ventana. La imagen permanece en memoria durante la vida del elemento; no se guardan capturas en disco ni se mantiene un flujo de vídeo. Al recrearse el elemento o recargar Quickshell se solicita otra captura. Si el compositor o la ventana no ofrecen una imagen, se muestra una representación de ventana con el icono de la aplicación. No se requieren paquetes nuevos.

El dock recuerda el workspace de origen y si la ventana estaba fijada. La operación comprueba la dirección y el PID de la ventana, y utiliza el selector explícito `address:` con la API Lua de Hyprland. Restaurar devuelve la ventana al workspace guardado; si se encuentra una ventana en el workspace reservado sin registro de origen, vuelve al workspace normal actual.

Usa el menú del dock, la nueva acción **«Minimizar en el dock»** del menú de tareas superior o el comando IPC. Los botones de minimizar propios de las aplicaciones también utilizan este mecanismo cuando envían una solicitud nativa de Wayland (`xdg_toplevel.set_minimized`) o XWayland (`WM_CHANGE_STATE` / `_NET_WM_STATE_HIDDEN`). El puente nativo observa la petición de esa ventana y la entrega a la misma cola del dock, con su animación y registro de origen; no busca iconos ni depende del idioma, tema o posición del botón. Las direcciones se validan junto con PID e identidad estable, tanto al recibir la petición como antes de ejecutar el movimiento. Las peticiones repetidas se agrupan y una ventana recién abierta no se descarta por datos de interfaz pendientes de actualizar.

Las aplicaciones que se ocultan directamente en su bandeja o se cierran sin solicitar minimizar mantienen ese comportamiento propio. El puente comparte el SDK y el compilador ya usados por Snap; no necesita paquetes nuevos.

```bash
qs ipc call dock status
qs ipc call dock reveal
qs ipc call dock hide
qs ipc call dock minimizeActive
qs ipc call dock restore '0x...'
```

`reveal` muestra el dock unos segundos en la pantalla enfocada para probarlo; se ignora durante fullscreen. `hide` retira esa presentación cuando el ocultamiento automático está activado. `status` devuelve el estado, errores, aplicaciones fijadas y direcciones de las ventanas minimizadas.

Para asignar un atajo, elige una combinación libre en tu configuración Lua de Hyprland. Por ejemplo:

```lua
hl.bind(config.main_mod .. " + M", hl.dsp.exec_cmd("qs ipc call dock minimizeActive"))
```

La creación del dock no modifica tus atajos existentes.

## Organización del código

| Archivo | Responsabilidad |
| --- | --- |
| `core/DockConfig.qml` | Preferencias, validación, seguimiento y guardado del JSON; conserva opciones ajenas y no guarda una configuración ilegible. |
| `services/DockState.qml` | Aplicaciones, orden persistido, recientes, ventanas minimizadas y cola de acciones. Una instancia para todo el escritorio. |
| `services/NativeMinimize.js` | Validación de solicitudes nativas, identidades y detección de duplicados. |
| `scripts/dock-minimize-bridge.hpp` | Observa las solicitudes reales Wayland/XWayland; se compila dentro del puente de Snap. |
| `modules/dock/DockWindow.qml` | Una ventana por pantalla, distribución, orientación, sensor del borde, regiones de entrada y ocultamiento. |
| `modules/dock/DockReservation.qml` | Reserva de espacio nativa sin entrada de ratón, solo para el modo fijo y fuera de fullscreen. |
| `modules/dock/DockItem.qml` | Icono o miniatura, ampliación, indicador, tooltip y arrastre. |
| `modules/dock/DockThumbnail.qml` | Captura estática de la ventana y distintivo de su aplicación; se crea únicamente para elementos minimizados. |
| `modules/dock/DockMenu.qml` | Menús de aplicaciones y ventanas. |
| `modules/dock/DockSettingsMenu.qml` | Ajustes del dock y submenú de posición, abiertos desde el fondo o separadores. |
| `scripts/dock-window.py` | Operaciones verificadas sobre una ventana de Hyprland mediante JSON. |
| `scripts/dock-system.py` | Ubicación real de Descargas, estado de la papelera del usuario y apertura de carpetas. |
| `state/dock-state.json` | Lista de fijadas, recientes y origen de ventanas minimizadas. Ignorado por Git. |
| `tests/test_dock_window.py` | Validación de direcciones, identidad, movimientos y restauración. |

`DockWindow` usa la capa overlay para permitir una presentación explícita mediante IPC sobre ventanas a pantalla completa y no reserva zona exclusiva. Su máscara de entrada cubre únicamente el dock visible y el sensor del borde, dejando pasar los clics en el resto de su superficie transparente. Los menús se abren con el serial del clic real y no capturan el teclado del escritorio mientras el dock está inactivo.

Los datos del launcher y del historial de notificaciones conservan sus archivos actuales. Dolphin debe estar instalado para la papelera. Esta se abre directamente con `dolphin trash:/`, sin depender del manejador de URL del navegador; no se implementa vaciado automático. El contador refleja la papelera del usuario, sin escanear discos externos.

## Verificación

Desde la raíz de la configuración:

```bash
python -m unittest discover -s tests -p 'test_dock*.py'
qs log --no-color -t 80
qs ipc call dock status
```

También se comprobaron con una instancia temporal: borde y ocultamiento, ampliación, menús con clic real, arrastre persistido, anclaje inferior/izquierdo/derecho y minimización/restauración de una ventana temporal. No es necesario instalar herramientas de entrada adicionales para utilizar el dock.

Referencias de API: [máscaras de entrada de Quickshell](https://quickshell.org/docs/v0.3.2/types/Quickshell/QsWindow/), [Hyprland en Quickshell](https://quickshell.org/docs/v0.3.2/types/Quickshell.Hyprland/Hyprland/), [dispatchers Lua de Hyprland](https://wiki.hypr.land/configuring/core/dispatchers/) y [arrastre interno de Qt Quick](https://doc.qt.io/qt-6/qml-qtquick-drag.html).

La reserva usa el cuerpo del dock en reposo, su margen y 6 px de separación; no incluye el área transparente adicional de ampliación y tooltips. Una capa independiente con `exclusiveZone` permite mantener el dock visual en el borde sin desplazarlo por su propia reserva. Fullscreen libera esa franja y desactiva tanto el sensor como la región de interacción, sin cambiar la preferencia guardada. Las ventanas flotantes mantienen su colocación libre, como el resto de las capas del escritorio.

El menú de clic derecho de Descargas incluye accesos a la carpeta personal, Escritorio, Documentos, Imágenes, Música, Vídeos, Plantillas y Público. Resuelve cada carpeta con `xdg-user-dir`, respetando las rutas y los nombres configurados por el usuario; no crea ni mueve directorios.

El menú de una aplicación termina con **Cerrar ventana**. Si hay varias, muestra una acción **Cerrar · título** por ventana al final de la lista, incluidas las minimizadas. Usa la petición normal de cierre y las comprobaciones de dirección/PID existentes; no termina a la fuerza todos los procesos de la aplicación.
