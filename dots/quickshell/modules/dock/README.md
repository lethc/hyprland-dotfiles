# Dock de Quickshell

Los iconos de aplicaciones usan suavizado y filtrado mipmap para reducir los
PNG de alta resolución sin bordes dentados, también durante la ampliación.
Se conserva la imagen original disponible para el zoom y las pantallas HiDPI.

Dock integrado con la paleta del escritorio, disponible por defecto en ambas pantallas. Cuando el monitor no tiene ventanas visibles, el dock permanece a la vista; también cuando todas sus ventanas están minimizadas. Se consideran el workspace actual, las ventanas fijadas y los espacios especiales abiertos, independientemente en cada monitor. Al abrir o restaurar una ventana vuelve al ocultamiento automático: mantén el cursor en el borde inferior durante el tiempo configurado para mostrarlo. En fullscreen, incluido el de reproductores web, el dock se oculta siempre en esa pantalla y el sensor queda desactivado, incluso con el ocultamiento automático apagado. Al salir de fullscreen se recupera el modo configurado. Las ventanas maximizadas permiten mostrarlo normalmente.

## Secciones y controles

1. **Aplicaciones:** acceso fijo al buscador universal en modo Apps, con búsqueda y navegación por teclado. No altera las fijadas.
2. **Fijadas:** al iniciarse por primera vez copia las aplicaciones fijadas del launcher. Después conserva su propia lista y orden.
3. **Recientes:** aplicaciones usadas o abiertas, excluyendo las fijadas. El punto indica que siguen ejecutándose; las aplicaciones recientes cerradas pueden abrirse de nuevo.
4. **Pila de carpeta, ventanas minimizadas y Papelera:** la pila (Descargas por defecto) inicia esta sección; cada ventana minimizada muestra una captura estática con el icono de su aplicación en la esquina inferior derecha. Papelera siempre queda al final.

| Acción | Resultado |
| --- | --- |
| Clic en Aplicaciones | Abre/cierra el buscador universal en modo Apps en ese monitor; si estaba en otra categoría, cambia a Apps. Enter lanza la selección. |
| Clic en una aplicación | La abre si está cerrada o recupera su última ventana utilizada y la trae al frente si es flotante, conservando su tamaño y posición. Clics sucesivos recorren sus ventanas; en Telegram, un visor multimedia abierto conserva la prioridad sobre la ventana principal de su mismo proceso y workspace. |
| Mayús + clic | Solicita otra ventana/instancia a la aplicación mediante su entrada de escritorio. Cada aplicación decide si permite otra instancia. |
| Clic derecho | Abre el menú con las acciones de la aplicación, sus archivos recientes, fijar/quitar y sus ventanas. |
| Clic central en una aplicación abierta | Minimiza su ventana activa o una de sus ventanas visibles. |
| Arrastrar una aplicación fijada sobre otra | La coloca antes de la aplicación de destino y guarda el orden. |
| Clic en una ventana minimizada | La restaura a su workspace de origen, la enfoca y la trae al frente si es flotante. |
| Clic en la pila de Descargas | Despliega o recoge sus archivos recientes. Clic en un archivo lo abre. |
| Clic central en la pila | Abre la carpeta en el gestor de archivos. |
| Clic derecho en la pila | Carpeta mostrada, orden, aspecto del icono y vista. |
| Clic en Papelera | La abre en el gestor de archivos. No elimina archivos. |

Las aplicaciones sin entrada `.desktop` también aparecen mientras están abiertas, con un icono genérico cuando no se puede resolver otro. Para fijarlas o lanzarlas de nuevo necesitan una entrada de escritorio.

### Menú de una aplicación

El clic derecho muestra lo mismo que una barra de tareas:

- **Sus propias acciones**, las que declara en su archivo `.desktop`: ventana privada, perfiles,
  documento nuevo, sesiones… Si no declara ninguna, no aparecen. «Abrir nueva ventana» usa la suya
  cuando ya está abierta. Una acción privada con el mismo comando que la ventana normal se
  descarta, salvo en Opera, donde se añade `--private` (`services/DockActions.js`).
- **Recientes:** hasta 5 archivos que abrió esa aplicación y que aún existen, según la lista
  compartida del escritorio (`~/.local/share/recently-used.xbel`, leída por
  `scripts/recent-files.py`). No aparecen los marcados como privados ni los de aplicaciones que no
  se registran en ella.
- **Fijar o quitar**, excluir de recientes y, por cada ventana, ir a ella, minimizarla o cerrarla;
  con varias, también **Cerrar todas las ventanas**.

El orden de recientes depende del uso y no se arrastra. Clic derecho → **Excluir de recientes** oculta esa aplicación de esta sección, incluso si se vuelve a abrir. La lista se guarda en `excludedRecents` dentro de `state/dock-state.json`; los estados anteriores se cargan con una lista vacía. La exclusión no afecta a las fijadas, las ventanas minimizadas ni el historial del launcher. Para recuperarla, busca la aplicación en el launcher y usa clic derecho → **Mostrar en recientes**; también está disponible en el menú de un icono fijado del dock. El límite de miniaturas evita que muchas ventanas ocupen toda la pantalla; las restantes se restauran desde «Más ventanas minimizadas».

Al abrir una aplicación desde el dock, el salto del icono mantiene el dock visible
unos 900 ms. Si el cursor ya salió, se oculta al terminar ese efecto sin sumar
el retraso normal de ocultamiento. Si sigues sobre el dock, conserva su interacción.

## Pila de carpeta

Funciona como las pilas del Dock de macOS. Al desplegarla, el icono se convierte
en una flecha y un clic fuera, Escape o un cambio de espacio de trabajo la
recogen. Nada se mueve ni se borra desde ella.

- **Abanico:** los archivos suben desde el icono, el primero abajo, hasta los que
  caben (10 como máximo). La fila superior abre la carpeta e indica cuántos quedan.
  Solo con el dock abajo; a los lados se usa la cuadrícula.
- **Cuadrícula** y **Lista:** panel con desplazamiento de hasta 240 elementos y el
  botón **Abrir carpeta**.
- **Automático:** abanico si todo cabe en él; si no, cuadrícula.

Clic derecho sobre el icono:

| Opción | Valores (predeterminado en negrita) |
| --- | --- |
| Ordenar por | Nombre, **Fecha de incorporación**, Fecha de modificación, Fecha de creación, Tipo |
| Mostrar como | Carpeta (icono de la carpeta), **Pila** (los tres primeros archivos apilados) |
| Ver contenido como | **Abanico**, Cuadrícula, Lista, Automático |
| Carpeta | **Descargas**, Carpeta personal, Escritorio, Documentos, Imágenes, Música, Vídeos, Plantillas, Público |

Elegir otra carpeta sustituye la de la pila (icono, nombre y contenido) y la
despliega. Solo aparecen las que existen. Las rutas salen de `xdg-user-dir`; si
una apunta a la carpeta personal (la forma XDG de desactivarla) se usa la
convencional, como `~/Documents`. No se crean ni mueven directorios.

Linux no guarda la fecha en que un archivo llegó a una carpeta: «Fecha de
incorporación» usa la hora de cambio (`ctime`), que se actualiza al guardarlo o
moverlo allí, y también al renombrarlo o cambiar sus permisos.

Los archivos ocultos no se muestran. Las imágenes son su propia vista previa; para
vídeos y PDF se generan con `ffmpeg` y `pdftoppm` en la misma caché que los iconos
del escritorio. Un lanzador `.desktop` nunca se ejecuta desde la pila: se señala
en Dolphin. La lista se actualiza cuando aparecen o desaparecen elementos.

```bash
qs ipc call stack toggle
qs ipc call stack status
```

## Personalización

Clic derecho en una línea separadora o en el margen vacío del dock abre sus ajustes: **Ocultar automáticamente**, **Ampliar iconos al pasar el cursor** y **Posición en la pantalla → Izquierda / Abajo / Derecha**. **Más opciones del Dock…** abre Ajustes → Personalización → Dock, con el resto. Las marcas muestran el estado actual. Los cambios se guardan en `state/dock-config.json` para ambas pantallas, fuera del control de versiones. El menú del icono de una aplicación sigue mostrando sus propias acciones.

Para editar tus preferencias manualmente, usa **`state/dock-config.json`**, relativo a la raíz de Quickshell. Solo necesita contener las opciones que quieras cambiar. Los valores restantes proceden de **`config/dock.json`**, que se mantiene versionado como base y nunca se escribe desde la interfaz. Ambos archivos se recargan automáticamente. Un archivo personal inválido se conserva y bloquea el guardado hasta corregirlo.

Por ejemplo, para desactivar la ampliación basta con `{"magnificationEnabled": false}` en el archivo personal. La regla existente de `.gitignore` para `state/` cubre este archivo; no se versionan preferencias individuales. La paleta sigue `core/Theme.qml`; no hace falta duplicar los colores del tema.

La configuración completa admite estas opciones:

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
  "maxMinimized": 8,
  "stackFolder": "downloads",
  "stackSort": "added",
  "stackDisplay": "stack",
  "stackView": "fan"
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
- `stackFolder`: `downloads`, `home`, `desktop`, `documents`, `pictures`, `music`, `videos`, `templates` o `public`.
- `stackSort`: `name`, `added`, `modified`, `created` o `kind`.
- `stackDisplay`: `folder` o `stack`.
- `stackView`: `fan`, `grid`, `list` o `auto`.

Evita listas fijadas excesivamente largas, especialmente en pantallas pequeñas con orientación vertical. Reduce tamaño, separación o número de iconos para ese caso.

## Animación de lámpara

Al minimizar desde el dock, Super+M, Hyprbar o un botón nativo de la aplicación, una captura de la ventana se estrecha y se absorbe hacia su propia miniatura en la sección derecha del dock durante aproximadamente medio segundo. Cada miniatura conserva su captura cuando cambian los otros iconos del dock. Su espacio se reserva antes del efecto, de modo que el destino ya coincide con la posición final de la miniatura. Las miniaturas siguen el orden de minimización; si se supera el límite, las más recientes permanecen visibles y las anteriores pasan a «Más ventanas minimizadas». El relevo se coordina por fotogramas: se congela la captura y se espera a que Qt publique su buffer antes de mover la ventana. El compositor intercambia a la vez la visibilidad de la ventana real y del efecto en ese monitor; al restaurar hace el relevo inverso en la misma operación. La captura no se vuelve a tomar después de ocultar o mover la ventana. El dock se muestra durante el efecto; se adapta a su posición inferior, izquierda o derecha y al monitor de origen. El contenido se captura en la GPU y se libera al terminar. Hyprbar se dibuja por separado en un framebuffer transparente con sus botones y colores reales; esa franja se envía como PNG en memoria y se une al contenido dentro del mismo shader. No se capturan el escritorio ni otras ventanas, ni se guardan imágenes en disco. Las ventanas sin Hyprbar no reciben una barra adicional. No intercepta el ratón ni el teclado. Si no hay captura, el dock está desactivado o hay fullscreen, se minimiza normalmente. La cola serializada y un límite de espera evitan bloquear las acciones si la captura falla.

La capa de preparación se mantiene invisible para evitar destellos, pero el
puente confirma sus solicitudes de fotograma en el monitor correspondiente.
Esto permite publicar la textura antes del relevo incluso cuando Hyprland omite
el dibujo de capas con opacidad cero. Al recrearse una superficie oculta se vuelve
a asignar su monitor antes de preparar la captura.

La comprobación GPU nativa (con el dock sin animaciones en curso y la sesión
desbloqueada) se ejecuta con
`QS_NATIVE_DOCK_TEST=1 python3 -m unittest discover -s tests -p test_dock_native.py`
desde la raíz de Quickshell. Usa una superficie transparente por monitor y una
textura sintética; no captura ventanas ni acepta entrada.

Restaurar reproduce el efecto en sentido inverso, tanto desde un icono fijado o reciente como desde la miniatura de la derecha. Parte del elemento pulsado si está en el monitor de destino; si se pulsa desde otro monitor, usa el icono de esa aplicación en el monitor al que vuelve la ventana. Solo una superficie de animación puede reclamar cada operación. Cada monitor tiene su namespace, dimensiones explícitas y recorte; el efecto nunca atraviesa el otro monitor. La ventana real se mantiene oculta durante la transición y se muestra al terminar, con una limpieza de respaldo por si se recarga la barra. El puente sincroniza de inmediato la visibilidad de esa ventana y termina sus desvanecimientos al moverla entre workspaces, incluyendo la limpieza del workspace anterior. Durante el efecto también se suprimen su blur y su sombra; los cambios de foco no pueden volver a mostrarla. Al terminar se recuperan sus valores de opacidad, sin modificar las animaciones globales. La textura auxiliar no se dibuja como imagen independiente: únicamente el shader presenta la captura. Se espera a que la superficie nativa esté visible antes de preparar la textura y se inicializa el progreso antes del primer fotograma del efecto, evitando el destello previo a restaurar.

El efecto usa `assets/shaders/dock-genie.vert.qsb` y `.frag.qsb`; sus fuentes GLSL están al lado. Si se editan, recompila con `/usr/lib/qt6/bin/qsb --qt6 -o archivo.qsb archivo`.

## Minimizar y restaurar en Hyprland

Las ventanas se mueven silenciosamente a **`special:quickshell-dock`**. No se muestra ese workspace, no se selecciona en la barra y sus ventanas se excluyen de la lista de tareas y del selector superior. La aplicación sigue ejecutándose.

Las miniaturas usan `ScreencopyView` y el protocolo nativo `hyprland-toplevel-export-v1`: capturan únicamente la ventana correspondiente, incluso en el workspace reservado, sin mostrarlo ni enfocar la ventana. La imagen permanece en memoria durante la vida del elemento; no se guardan capturas en disco ni se mantiene un flujo de vídeo. Al recrearse el elemento o recargar Quickshell se solicita otra captura. Si el compositor o la ventana no ofrecen una imagen, se muestra una representación de ventana con el icono de la aplicación. No se requieren paquetes nuevos.

El dock recuerda el workspace de origen, la posición y el tamaño del cliente, el monitor y sus coordenadas de origen, el modo flotante/mosaico, el estado de maximización y si la ventana estaba fijada. La operación comprueba la dirección y el PID de la ventana, y utiliza el selector explícito `address:` con la API Lua de Hyprland. Restaurar devuelve la ventana al workspace guardado y recupera su rectángulo respecto al monitor de destino. Si cambió la disposición de monitores o su área útil, conserva las coordenadas relativas y ajusta el rectángulo a los límites disponibles. Los registros anteriores sin geometría siguen siendo compatibles: mantienen el rectángulo que conserva la ventana aparcada. Si no hay registro de origen, vuelve al workspace normal actual.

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
| `core/DockConfig.qml` | Combina valores predeterminados de solo lectura con preferencias personales; valida y guarda únicamente el JSON ignorado de `state/`. |
| `services/DockState.qml` | Aplicaciones, orden persistido, recientes, ventanas minimizadas y cola de acciones. Una instancia para todo el escritorio. |
| `services/DockAnimation.js` | Selección del monitor de destino, coordenadas locales y reserva/orden de miniaturas para los efectos. |
| `services/NativeMinimize.js` | Validación de solicitudes nativas, identidades y detección de duplicados. |
| `scripts/dock-decoration-capture.hpp` | Captura aislada de la Hyprbar real y validada por dirección, PID e identidad estable, sin imágenes en disco. |
| `scripts/dock-minimize-bridge.hpp` | Observa las solicitudes reales Wayland/XWayland; se compila dentro del puente de Snap. |
| `modules/dock/DockHandoff.qml` | Coordina la captura congelada, los buffers publicados y el inicio de la animación tras la respuesta nativa. |
| `modules/dock/DockWindow.qml` | Una ventana por pantalla, distribución, orientación, sensor del borde, regiones de entrada y ocultamiento. |
| `modules/dock/DockReservation.qml` | Reserva de espacio nativa sin entrada de ratón, solo para el modo fijo y fuera de fullscreen. |
| `modules/dock/DockItem.qml` | Icono o miniatura, ampliación, indicador, tooltip y arrastre. |
| `modules/dock/DockThumbnail.qml` | Captura estática de la ventana y distintivo de su aplicación; se crea únicamente para elementos minimizados. |
| `modules/dock/DockMenu.qml` | Menús de aplicaciones y ventanas. |
| `services/DockStackState.qml` | Contenido de la carpeta de la pila, compartido entre pantallas, e IPC `stack`. |
| `modules/dock/DockStack.qml` | Abanico, cuadrícula y lista desplegados sobre una pantalla. |
| `modules/dock/DockStackMenu.qml` | Menú de clic derecho de la pila. |
| `modules/dock/DockStackIcon.qml`, `DockStackThumb.qml` | Icono del dock y vista previa de cada archivo. |
| `scripts/dock-stack.py` | Lista y ordena la carpeta, genera vistas previas y abre un elemento. |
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

El menú de una aplicación termina con **Cerrar ventana**. Si hay varias, muestra una acción **Cerrar · título** por ventana al final de la lista, incluidas las minimizadas. Usa la petición normal de cierre y las comprobaciones de dirección/PID existentes; no termina a la fuerza todos los procesos de la aplicación.

El material del dock sigue el fondo del tema con transparencia y sin contorno.
Su radio predeterminado es 24 px. El botón Aplicaciones se dibuja con la paleta,
por lo que no necesita un icono externo ni un paquete adicional. Las aplicaciones
siguen ampliándose al pasar el cursor, y los destinos de minimizar/restaurar se
resuelven por identificador, incluyendo el espacio del nuevo icono en la fila.

## Animación al abrir aplicaciones

El fondo rectangular de hover está desactivado; se conserva la ampliación de los
iconos y la indicación de destino durante un arrastre. Al iniciar una aplicación
directamente por el dock, el icono salta dos veces hacia el
interior de la pantalla, con el segundo salto más corto. Funciona también con el
dock a izquierda/derecha. La solicitud se dirige solo al monitor donde se inició
la aplicación y espera 180 ms a que aparezca su icono y se cierre el launcher.

Se conserva el área de clic y la posición lógica del icono: el salto usa una
traslación visual y termina en cero. Traer al frente o restaurar una ventana
existente conserva sus animaciones anteriores. Fullscreen y arrastre cancelan el
salto; las solicitudes repetidas durante sus 700 ms no lo reinician bruscamente.

El salto del icono se activa únicamente al abrir la aplicación desde el dock,
incluida la opción «Abrir nueva ventana» de su menú. Las aperturas desde el
launcher siguen actualizando los recientes, sin solicitar ese salto.
