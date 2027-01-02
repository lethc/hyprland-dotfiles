# Configuración de Quickshell

Barra de Hyprland de 24 px, con una instancia por pantalla, temas compartidos con el escritorio, launcher, notificaciones y ajustes rápidos.

### Módulo de Bluetooth

El control **Bluetooth** tiene un icono propio en la barra (a la izquierda del Wi-Fi; se muestra por defecto y se oculta si no hay adaptador; su ubicación se cambia en Ajustes → Controles). Muestra apagado, sin dispositivos, conectado y, en naranja, **conectado pero sin audio**: un dispositivo puede figurar como conectado solo por Bluetooth de bajo consumo (LE), que no transmite sonido, y entonces PipeWire no crea la tarjeta de audio y todo suena por los altavoces. Un clic abre el panel con cada dispositivo emparejado, su estado de audio, la batería y un botón **Reparar audio** (reconecta si falta el enlace de sonido, activa el perfil de música y usa el dispositivo como salida, moviendo lo que suena). También detecta el perfil apagado y el sonido en otra salida. Lo calcula `scripts/bluetooth-control.py`; ver `AGENTS.md`.

Mientras algo **graba audio** aparece un micrófono en el color de acento, parpadeando, justo a la derecha del control de volumen (esté donde esté) y en todos los estilos; en i3 es el bloque `● REC`. Desaparece en cuanto la grabación para o se pone en pausa, así que no forma parte del orden ni de la galería de controles. Un clic abre una ventana con cada aplicación (y la página, si el navegador la dice: «Zen · Meet»), qué escucha (micrófono o sonido del equipo), por qué dispositivo y su proceso. `services/AudioCaptureState.qml` lo lee de PipeWire: cuentan las aplicaciones con un enlace de grabación **activo**, no los medidores de nivel de un mezclador ni los filtros (supresión de ruido, bucles).

### Grabar la pantalla

El control **Grabar pantalla** está a la izquierda de las actualizaciones. Un clic abre su panel: esta pantalla, o un área o ventana (arrastrar, o pulsar una ventana; Esc cancela), con sonido del equipo, micrófono (apagado mientras no se active) y puntero. Las opciones se recuerdan en `state/screen-recorder.json`. Mientras graba, el control se vuelve rojo con el tiempo: un clic detiene y guarda, y el clic derecho abre el panel con **Pausar**. Si se quitó de la barra, aparece solo mientras graba; en i3 es el bloque `■ 0:42`. Los vídeos van a `~/Videos/Screencasts` (MP4, H.264 y AAC, 60 fps) y una notificación permite verlos o abrir su carpeta. Un área de una ventana es fija: no la sigue si se mueve.

**Mostrar los clics** y **Mostrar las teclas** (apagadas) las dibujan abajo de lo que se graba, también en tu pantalla: pastillas con el texto, los atajos y el botón del ratón, y un anillo donde se hizo clic (acento, izquierdo; naranja, derecho). `scripts/input-watch.py` lee `/dev/input` (hace falta estar en el grupo `input`) solo mientras graba, sin guardar nada, e interpreta los toques del touchpad. No muestra lo que se escribe con la sesión bloqueada, en una terminal que oculta lo que lee (`sudo`, `ssh`), en ventanas de contraseñas (polkit, pinentry, gestores) ni en los campos de contraseña de esta configuración (`core/SecretInput.qml`). **No puede reconocer un campo de contraseña de una página web**: pausa la grabación antes. Lo dibujan `panels/KeysShownPanel.qml` y `panels/ClicksShownPanel.qml`.

`scripts/screen-record.py` usa `gpu-screen-recorder` (y `slurp` para el área) en un proceso aparte, así que recargar la barra no corta el vídeo; mientras graba impide que la pantalla se atenúe o el equipo se suspenda. Cuenta lo que hace en `$XDG_RUNTIME_DIR/hypr-screen-record/state.json`, que lee `services/ScreenRecorderState.qml`. **Super+Shift+R** empieza a grabar el monitor activo con las opciones del panel (o pide el área) y, al repetirlo, detiene y guarda. `qs ipc call screen-recorder start|pause|stop|record|toggle|status` sirve para otros atajos (`record` es ese; `toggle` abre el panel). El micrófono parpadeante (arriba) no cuenta esta grabación, que ya tiene su control.

## Ubicación e instalación

Los archivos viven en `~/.config/hypr/dots/quickshell`, junto al resto de dotfiles.
`~/.config/quickshell` es un enlace a esa carpeta; las rutas de autostart, IPC,
temas, scripts y estado siguen usando esa ubicación habitual.

`~/.config/hypr/install.sh` crea el enlace de forma repetible y respalda
cualquier configuración previa antes de sustituirla. También instala los paquetes
faltantes para Python/Gio, integración KDE del menú global, UPower, WirePlumber,
Bluetooth, Qt Quick, formatos de imagen, compilación de shaders y el exportador GTK.
La tipografía `Google Sans Flex` se descarga del repositorio oficial de Google Fonts,
con revisión fija y verificación SHA-256, solo si aún no está instalada.
Material Symbols se instala mediante el paquete AUR ya declarado. El instalador base aporta
Hyprland con sus headers y `base-devel`; el puente de Snap se compila contra ese SDK.
El instalador configura los fragmentos de sesión y el exportador GTK mediante
`setup-global-menu-arch.sh --configure --with-gtk` después de instalar dependencias.

Los iconos de aplicaciones usan suavizado y mipmap al reducirse o escalarse,
incluidos el buscador, Super+Tab, Quick Settings, la bandeja y los controles
arrastrados a la barra. `widgets/AppIcon.qml` comparte ese comportamiento;
las imágenes de los proveedores de la bandeja conservan sus fuentes originales.

## Temas e idioma en Quick Settings

El botón de tema sustituye a «Vincular dispositivo» y muestra el mismo selector
que la barra, dentro del panel derecho. La vinculación Bluetooth está disponible en «Abrir control» en su menú contextual;
con forma de pastilla también aparece una flecha para abrirla. El desplegable de temas de la barra abre hacia
la derecha y se ajusta al borde de cada monitor.

En horizontal, brillo, volumen y el audio de cada aplicación son una línea fina entre
dos iconos, sin título: el izquierdo silencia (o alterna el brillo), el derecho abre el
mezclador y el porcentaje sale en el tooltip; el tirador aparece con el puntero. Los
demás controles horizontales comparten el cristal de todos y muestran su estado en el
disco del icono.

**Fondo de pantalla** abre el selector de imágenes (`Super + Ctrl + P`). Está en la galería,
sin colocar en ningún sitio por defecto.

Los controles flotan individualmente a la derecha, adaptando su tamaño al monitor y
reservando espacio para el dock. **Editar** desbloquea los controles y abre una galería con
búsqueda y categorías: sistema, aplicaciones instaladas, audio de aplicaciones y
reproductores MPRIS disponibles. «Sin usar» permite recuperar controles retirados.
Los controles de aplicación dependen de lo que publique cada aplicación: acceso
de apertura, volumen de sus streams PipeWire y reproducción mediante MPRIS.

- **Editar** es el único botón: mover, quitar y añadir son el mismo modo, que también
  desbloquea la barra. Al pulsar **Listo**, cerrar la galería o
  cerrar Quicksettings, la barra vuelve a bloquearse. Un arrastre normal no
  activa el modo edición por sí solo.
- Arrastra los controles desde Quicksettings hacia la barra superior sin necesidad
  de entrar en edición del panel, con la barra desbloqueada. La barra se ilumina al aceptar el control y muestra una
  versión compacta. En edición puedes también ordenarlos y llevarlos a la galería.
- Al arrastrar un control sobre el panel, los demás se apartan y el hueco marcado con el
  acento enseña dónde y con qué forma quedará. Fuera del panel, una etiqueta junto al
  puntero dice qué pasará al soltarlo: a la barra, a la galería o que no se moverá.
- Arrastra la esquina inferior derecha para cambiar entre círculo, cuadrado,
  pastilla y pastilla ancha. Clic derecho ofrece también las formas y destinos.
- «Editar la barra…», en el menú de la barra (clic derecho en una zona vacía), la
  desbloquea y abre la galería a la vez, sin abrir Ajustes rápidos: se ordenan y
  retiran los controles, y los de la galería se arrastran únicamente a la barra.
  La edición termina, y la barra vuelve a bloquearse, al cerrar la galería (botón,
  clic fuera o Escape), con «Terminar de editar» en el mismo menú, o sola cuando pasan
  4 segundos sin el puntero en ninguna barra, en la galería ni en ese menú. Mientras se
  arrastra algo no termina, y escribir en el buscador vuelve a empezar la cuenta.
  `ControlCenter.barEditing` y `touchBar()` llevan esa cuenta; la edición desde Ajustes
  rápidos y desde Ajustes no caduca: acaba al salir de ellos. Al iniciar Quickshell la
  barra está siempre bloqueada.
- En la barra desbloqueada, el cursor es una mano abierta y se cierra al empezar a arrastrar.
  Puedes arrastrar inmediatamente o mantener pulsado para sujetar el control;
  la captura se conserva al salir del borde de la barra.
  Tira del control hacia abajo para llevarlo al panel o retirarlo,
  **sin mantener Ctrl**. Soltarlo fuera de ambas zonas lo guarda en la galería.
  Tanto retirarlos como trasladarlos al panel o reordenarlos requieren
  la barra desbloqueada. Con la barra bloqueada no se aceptan
  arrastres que cambien sus controles. Dentro del panel,
  Escape cancela el arrastre.
- Los iconos externos de la bandeja conservan sus propios menús y el reordenamiento
  habitual de la barra; no se convierten en controles del catálogo.

`core/ControlCenter.qml` comparte el catálogo y el arrastre entre ventanas nativas.
Los manejadores de puntero conservan la captura hasta soltar el botón, incluso
al cruzar ventanas o monitores. Los clics, deslizadores y botones de edición
conservan sus gestos propios. El panel evita reclamar el teclado mientras recibe
un arrastre de la barra para conservar la captura del ratón; tampoco se oculta
al cambiar de monitor durante el arrastre. La zona de destino incluye un margen
de 12 píxeles bajo la barra para facilitar la suelta.
`ControlLayout.js` resuelve el empaquetado y las coordenadas globales por monitor.
`widgets/ControlGrid.qml` conserva los controles por ID y anima tamaño, forma y
recolocación durante 220 ms; las zonas de arrastre siguen la geometría visible.
`ControlLayout.landing()` elige, entre los sitios que el control puede ocupar, el más
cercano al puntero; `ControlCenter.drag.landing` lo guarda y es el mismo que se usa al soltar.
Los tooltips y botones pequeños usan superficies redondeadas opacas para mantener
el contraste. La galería reserva un único bloque de hasta dos líneas por nombre.
**Ajustes → Personalización → Controles** integra también la galería dentro de la
ventana normal de configuración, sin sustituir la galería de Ajustes rápidos.
La barra lateral permanece visible en esta página. Muestra los monitores
conectados y una vista previa de cada barra, con los módulos de la izquierda,
la bandeja y los controles de la derecha. En Skyline la vista previa es la barra tal
como está en pantalla: el tema en uso (Clásica, Islas o Mezcla), su fondo sobre el
fondo de pantalla de ese monitor, los planos de los workspaces, el layout y los valores al
momento; mientras se pueden mover los elementos aparecen todos, cada uno en su sitio.
La página lleva la misma cabecera que las demás (volver, «Personalización / Controles»
y cerrar). El botón «Permitir mover elementos»
o el menú contextual de la vista previa activa el mismo modo edición que la
barra real. El cursor se cierra únicamente después de comenzar a arrastrar.
Los módulos de la izquierda y la bandeja solo se reordenan dentro de su sección
y monitor; no se trasladan a Ajustes rápidos ni se eliminan desde la galería.
Su orden se guarda por salida en `state/bar-layout.json`, también ignorado por Git.
Arrastra un control desde la galería a una vista previa para añadirlo, entre
posiciones de la barra para ordenarlo o de un monitor a otro para trasladarlo.
Devuélvelo a la galería o elige «Quitar de esta barra» en el menú contextual de
su icono para quitarlo de esa barra. Un clic en un control de la galería lo añade al monitor
seleccionado. Los cambios se aplican inmediatamente a la barra real; cada monitor
conserva su composición por separado, incluso después de desconectarlo. Cada
vista previa permite restablecer únicamente la composición de ese monitor, tras un segundo clic que lo confirma.
Estos arrastres ocurren dentro de Ajustes; para arrastrar directamente a las
barras reales siguen disponibles las galerías originales y el modo edición.

La distribución se guarda atómicamente en `state/control-center.json`, ignorado por
Git, sin sustituir las preferencias del launcher, dock o barra. La ausencia del
archivo usa los valores iniciales. El campo opcional `monitorBars` guarda las
composiciones por salida sin cambiar las preferencias globales existentes hasta
que se edite cada monitor; un archivo inválido se conserva y se informa
el error. No se necesitan paquetes adicionales.

La galería también se abre con `qs ipc call controls edit` o
`qs ipc call settings open controls`; `qs ipc call controls status` muestra el estado.
`qs ipc call controls geometry` muestra las zonas por monitor y el último destino
de arrastre para diagnosticar problemas de coordenadas.

El nuevo control de idioma alterna entre español e inglés británico. Los textos
propios y el calendario de Quickshell cambian al instante. La preferencia se
propaga a nuevas aplicaciones y servicios; algunas aplicaciones necesitan
reiniciarse o tienen su propio selector. Véase [alcance por aplicación, estado y
pruebas](../../language/README.md).

## Capturas de pantalla

Todos los atajos de captura abren el mismo capturador, con el mismo sonido y la
misma miniatura. La pantalla se congela al pulsar el atajo y se elige sobre esa
imagen, así que sale lo que había en ese instante.

| Atajo | Qué hace |
| --- | --- |
| `Ctrl+Alt+A` | Copia al soltar |
| `Super+Ctrl+A` | Abre el editor con lo elegido |
| `Shift+Impr Pant` | Abre el editor; al terminar, copia y guarda |
| `Super+Shift+A` | Copia y guarda el monitor en uso, sin elegir |
| `Ctrl+Alt+S`, `D`, `I` | Copia el texto de una región (inglés, español, coreano) |

**Al elegir**: arrastrar marca una región y un clic toma la ventana resaltada; con
la rueda se pasa a las que tiene debajo. `F` toma toda la pantalla, `W` solo ventanas y
`D` la captura con desplazamiento. El botón de la carpeta hace que, además de
copiarse, se guarde en `Imágenes/Screenshots`. «Fondo» es lo que se ve detrás de una
ventana translúcida y en sus esquinas.

**En el editor** cada herramienta tiene su letra debajo; pulsar otra vez el botón
muestra las de su familia. `Shift` endereza líneas y hace cuadrados. `Intro` termina,
`Ctrl+S` termina y guarda, `P` fija la imagen sobre las ventanas, `Ctrl+Intro` acaba un
texto y `Esc` cierra lo que esté abierto, o descarta. Los bordes de la región se pueden
mover después de dibujar, y las barras se arrastran por cualquier hueco.

**Con desplazamiento**: se elige una ventana o una parte de ella y se baja con la rueda;
el panel de al lado muestra lo que se va uniendo. Se termina con su botón o con el mismo
atajo. Lo que no se mueve (cabeceras, pies y botones flotantes) sale una sola vez. Si se
baja demasiado rápido avisa y espera a que se vuelva a subir un poco: nunca une dos
trozos que no reconoce. Solo hacia abajo, y hasta 30 000 px de alto.

**La miniatura** abre la imagen con un clic, se puede arrastrar a otra aplicación y, al
pasar el puntero, permite editarla, guardarla o fijarla.

Piezas: `services/ScreenshotState.qml` (estado y trabajos), `modules/screenshot/` (ventanas,
editor y barras; `Region.js` y `Annotations.js` son la geometría, sin QML),
`scripts/screenshot.py` (congela, recorta, une, copia y guarda) y
`scripts/scroll_capture.py` (une lo que se desplaza). Las imágenes que solo se copian
viven un día en `$XDG_RUNTIME_DIR/hypr-screenshot`. Por IPC:
`qs ipc call screenshot take copy|edit|save`, `screen`, `text`, `cancel` y `status`.
`~/.scripts/utils/screenshot` lo llama y, si la barra no está en marcha, usa
hyprshot, slurp y swappy como antes. Se puede probar sin tocar el escritorio:
`python3 -m unittest tests/test_screenshot.py tests/test_scroll_capture.py`.

## Sonidos de capturas y OCR

El script de capturas envía `suppress-sound=true` en los avisos que ya tienen
su propio audio (`Grab.aif` o `Screen_Capture.aif`). Quickshell respeta ese hint
sin depender del título ni del idioma. Las demás notificaciones conservan sus
sonidos y los errores sin captura no reproducen el sonido de éxito.

## Material de la barra superior

La barra de Skyline es un **degradado** por defecto o, si se prefiere, de **cristal** (véase más abajo).
El degradado es el fondo del tema, más oscuro en el borde superior de la pantalla, que se va desvaneciendo hacia abajo —sigue por debajo de la barra hasta dejar el
wallpaper limpio— sin ninguna línea ni borde de blur donde acabe. `widgets/BarSurface.qml` dibuja
su primer tramo (`widgets/BarFadeFill.qml`; opacidad `top · (1 − y/total)^1,4`, con `fadeBase`
0,5 y 96 px más allá de la barra, todo en `core/BarInk.js`), y `modules/bar/BarFadeTail.qml` el resto: una
franja en la capa inferior, bajo las ventanas, con el espacio de nombres `quickshell-bar-fade`. La
franja también rellena el hueco de wallpaper que queda entre la barra y las esquinas redondeadas
de una ventana a pantalla completa. Ni la barra ni la franja piden blur al compositor.
Los controles, indicadores, aplicaciones y menú global comparten resaltados en forma de pastilla
con el contorno de `SurfaceEdge`, animaciones breves y contraste adaptado al tema.
Los demás estilos (Kali, Deepin, barra inferior) conservan su material plano con blur.
Clic derecho en un espacio vacío de la barra → **Fondo de la barra** permite elegir
**Degradado** (por defecto), **Cristal** o **Sin efecto**, que elimina todo el material.

**Cristal** imita el Liquid Glass de Apple con capas de Qt, porque Qt no puede ver lo que hay tras la
ventana para refractarlo (`widgets/BarGlassLayers.qml`): el compositor desenfoca el wallpaper bajo la
barra, encima va un tinte ligero del fondo del tema (`glassTint` 0,3), un brillo suave sobre la mitad
superior y hacia los extremos, y bordes con grosor: una línea clara arriba, otra clara en el borde
inferior y una oscura justo debajo. La sombra que proyecta sobre el wallpaper es la misma franja de
`BarFadeTail`, que arranca en `glassShadow` (0,3) y se apaga en 96 px. Es la única variante que pide
blur: `BarMaterialState` activa `quickshell-bar-glass` (corte alfa 0,1, porque el tinte queda por
debajo del general) y desactiva `quickshell-bar-no-blur`. Las mismas reglas de texto legible valen
para él: el tinte sube hasta la opacidad que pida el wallpaper. La elección
se guarda en `state/appearance.json` (`barMaterial`: `glass`, `gradient` o `none`; los valores
antiguos `clear` pasan a `none` y `standard`/`transparent` a `glass`; sin valor, `gradient`) y se aplica a ambos monitores.
`BarMaterialState` activa la regla de Hyprland `quickshell-bar-no-blur` para el estilo Skyline salvo
en Cristal, conservando el blur de los menús; otra regla (`quickshell-bar-fade`) mantiene sin blur las franjas.
La preferencia se reaplica al iniciar Quickshell o recargar Hyprland; cambiarla
no requiere recrear la barra ni recargar la configuración del compositor.

**Texto legible sobre cualquier fondo.** El degradado es fino (0,37 de opacidad tras el texto) y «Sin efecto» no tiene nada, así que
el texto casi no tiene material que lo proteja: un `Theme.text` claro sobre un wallpaper claro (o
uno oscuro sobre un tema claro) desaparece. `scripts/bar-backdrop.py` (lanzado por
`core/BarBackdropState.qml`) lee con `awww query` la imagen de cada monitor y publica, por
salida, la franja que queda bajo la barra: luminosidad media y percentiles 10 y 90
(`{mean, low, high}`, y la imagen o el color del fondo para la vista previa de Ajustes). `core/BarInk.js` decide con ellos qué hace cada barra:
- **Esquema oscuro en un tema claro.** El esquema del tema claro (texto oscuro sobre un degradado
  claro) es para un wallpaper claro. Si la luminosidad media de la franja es menor de 0,3
  (`BarInk.paleBackdrop`, más o menos L* 61: un bosque, un atardecer), el degradado clarearía el
  fondo sin dar nada, así que la barra pasa al esquema oscuro: el degradado es del color del texto
  del tema (`BarWindow.barTint`, que baja por `BarSurface`, `BarFade`, `BarFadeTail` y
  `BarFadeCorner` hasta `BarFadeFill`/`BarGlassLayers`) y el texto se dibuja claro. Con un
  wallpaper claro no cambia nada, y un tema oscuro nunca cambia de esquema. Las reglas que siguen
  se aplican dentro del esquema elegido (`BarInk.planFor` = `scheme` + `plan`);
- si el texto del tema se lee en toda la franja (contraste ≥ 4,5:1), nada;
- si lo hace el texto invertido, `BarInkLayer` dibuja el texto y los glifos neutros con
  `assets/shaders/bar-ink.frag` (compilado a `.qsb` con `/usr/lib/qt6/bin/qsb --qt6`), que da la
  vuelta a su luminosidad conservando el matiz y deja intactos los iconos de color;
- si el wallpaper es claro y oscuro a la vez (un cielo con el marco oscuro de una ventana),
  ningún texto sirve en toda la franja y el degradado se **oscurece** como el velo de macOS:
  el fondo del tema con una opacidad tras el texto de 0,4 a 0,85, la menor que le da 4,5:1
  (`BarSurface.scrim`; `BarInk.fadeTop` la convierte en la opacidad del borde superior).
  Un fondo de un solo tono medio no lleva velo: se queda con el mejor de los dos textos.

Con un fondo que exige velo, **Sin efecto** queda bloqueado (candado y aviso en el
menú de la barra y en Ajustes → Barra): el texto no tendría dónde apoyarse. La barra muestra
entonces el degradado (`BarBackdropState.material`), pero la elección guardada no cambia y vuelve
sola cuando el wallpaper lo permite. Basta un monitor con ese fondo para bloquearla en todos; el
velo, en cambio, se decide por monitor. La transición dura 240 ms
(texto) y 180 ms (velo) y, si `awww` no responde, la barra conserva el texto y el material del
tema. Los `Text` de la barra usan `renderType: Text.CurveRendering`: dentro de una capa Qt dibuja
el texto alineado a píxel con antialiasing LCD, y su único canal alfa convertiría esos flecos en
halos de color.
El control de Ajustes rápidos se ilumina mientras su panel está abierto. La barra
mantiene 24 px y sus controles 20 px; el orden y los destinos de arrastre conservan
las preferencias guardadas.

## Contorno de las superficies

`widgets/SurfaceEdge.qml` dibuja una línea neutra de un píxel, con un reflejo
suave y un degradado de cinco píxeles hacia el interior. Se adapta a temas claros
y oscuros y deja el centro transparente, conservando el blur del compositor.
`GlassSurface` lo comparte con los paneles, menús, calendario y buscadores;
también se aplica a notificaciones y grupos, controles, botones y dock.
Las zonas vacías, hitboxes e iconos del dock conservan su transparencia.
**Cristal en Skyline.** Los paneles, menús, notificaciones y el dock de Skyline son de cristal:
`Appearance.panelTint` los tiñe con 0,65 de opacidad (0,70 en tema claro; 0,82/0,78 antes), lo
bastante poco para que se vea el wallpaper desenfocado y lo bastante para que el texto llegue a 4,5:1
en el 98 % peor de un wallpaper muy claro y el texto atenuado a unos 4:1 (medido simulando el blur sobre
wallpapers claros, medios y oscuros; con 0,60 el texto atenuado bajaba a 3). Las notificaciones usan
0,62/0,68 y la cascada del menú global 0,60/0,66. Además, con `sheen: 1`, `SurfaceEdge` pinta un brillo suave
sobre la parte superior y la esquina izquierda, como la luz sobre un cristal (`GlassSurface`, el dock y
las tarjetas de notificación). No hay refracción: Qt no puede ver lo que hay detrás de la ventana.
Los demás estilos (Kali, Deepin, barra inferior, i3) conservan su material.
El contorno es decorativo y no captura clics. No añade dependencias ni cambia
las reglas de bordes de las ventanas de aplicaciones de Hyprland.

## Por dónde empezar

1. **`shell.qml`** es el punto de entrada: crea los servicios compartidos, registra los comandos IPC y construye una `BarWindow` por pantalla.
2. **`modules/bar/BarWindow.qml`** dispone las secciones de la barra y determina el monitor, el foco y el workspace actual.
3. Cada sección muestra datos recibidos mediante propiedades y comunica las acciones mediante señales. **`modules/bar/BarPopups.qml`** recibe esas acciones y coordina los menús de esa pantalla.

La raíz contiene el punto de entrada y la documentación. Cada carpeta QML tiene su propio `qmldir` e importa explícitamente las carpetas que necesita. `core/Theme.qml` se registra una sola vez como singleton, y `core/Paths.qml` resuelve los recursos y adaptadores desde la raíz de la configuración.

La distribución inicial de controles sigue la barra de referencia: luz nocturna,
VPN, RAM, disco, CPU, actualizaciones, volumen, batería, red, Ajustes rápidos y fecha.
Tema aparece únicamente en Ajustes rápidos; Energía y Bluetooth quedan disponibles
en la galería. Ctrl+Alt+Suprimir abre el panel de sesión y energía en el centro del
monitor activo; Escape o un clic fuera lo cierran. Cerrar sesión, reiniciar o
apagar requieren un segundo clic de confirmación.

Ajustes rápidos parte de la distribución actual: Wi-Fi en pastilla, micrófono,
reproducción, VPN, notificaciones, brillo, volumen, tema, bloqueo, idioma y resumen
del sistema (en pastilla). Estos valores se aplican cuando no hay preferencias
personales; las ubicaciones y tamaños guardados en `state/` tienen prioridad.

## Estructura de carpetas

```text
quickshell/
├── shell.qml                 # Arranque y comandos IPC
├── README.md                 # Guía de edición
├── config/                   # Valores predeterminados versionados (dock.json)
├── core/                     # Theme y Paths: servicios comunes a toda la interfaz
├── services/                 # Audio/RAM, launcher, red, VPN y filtro de luz azul
├── modules/
│   ├── bar/                  # Composición, secciones y coordinación de menús
│   ├── desktop/              # Iconos de ~/Desktop sobre el fondo, menús y organizador
│   ├── dock/                # Dock, iconos ampliados y menús
│   └── notifications/        # Servidor, historial, tarjetas, grupos y sonidos
├── widgets/                  # Botones, iconos e indicadores reutilizables
├── panels/                   # Launcher, ajustes, calendario, temas y menús
├── scripts/                  # Adaptadores Python del sistema
├── assets/                   # Catálogo de iconos y recursos gráficos
└── state/                    # Favoritos, uso, historial y perfiles VPN (ignorados por Git)
```

Las dependencias siguen esta dirección: los módulos componen paneles y widgets; todos consumen `core` cuando necesitan la paleta o una ruta. Los servicios se crean una vez desde `shell.qml`. No importes el directorio raíz para acceder a tipos de otras carpetas ni registres de nuevo los singletons.

### Rutas y datos persistentes

Usa `Paths.script("system-metrics.py")` para un adaptador y las propiedades `Paths.appIcons`, `Paths.launcherState` o `Paths.notificationHistory` para recursos y estado. Evita `Qt.resolvedUrl("archivo.py")`: al mover un componente cambia el directorio de referencia.

El estado existente se conserva en `state/launcher-state.json` y `state/notification-history.json`. Los perfiles VPN se guardan en `state/vpn-presets.json` cuando se crean. Estos archivos no forman parte del código ni deben sobrescribirse con datos de ejemplo. `state/.gitkeep` mantiene la carpeta en un clon nuevo.

## Escritorio

`modules/desktop/` dibuja los archivos de la carpeta Escritorio (`xdg-user-dir DESKTOP`, normalmente `~/Desktop`) sobre el fondo de pantalla. Cada monitor tiene una superficie transparente en la capa `bottom` (por encima de `awww`, por debajo de las ventanas) con el espacio de nombres `quickshell-desktop`; respeta las zonas exclusivas de la barra y del dock fijo. Los iconos y los widgets aparecen en el monitor elegido en los ajustes (o en el primero de Hyprland) o en todos; el menú contextual funciona en todos.

- **Iconos**: las imágenes se muestran como miniaturas enmarcadas; vídeos y PDF usan la caché freedesktop o una miniatura generada con `ffmpeg`/`pdftoppm` en `~/.cache/quickshell/desktop-thumbs`. Los lanzadores `.desktop` muestran su nombre e icono. Los enlaces llevan un emblema azul y los archivos de solo lectura, un candado.
- **Selección**: clic, Ctrl+clic, Mayús+clic, recuadro arrastrando sobre el fondo y Ctrl+A. Doble clic o Intro abre con GIO; los `.desktop` se lanzan con `gio launch`.
- **Mover**: mantén pulsado el botón izquierdo sobre un icono y arrastra; el cursor pasa a un puño. Un archivo se arrastra con su icono; varios muestran una pila de miniaturas con un contador en la esquina superior izquierda. Soltar sobre una carpeta mueve los archivos a ella; soltar en el escritorio los recoloca conservando la forma del grupo.
- **Teclado**: Supr (papelera), F2 (renombrar en línea), Ctrl+C/X/V, Ctrl+Mayús+N (nueva carpeta), F5, flechas, Esc y Alt+O (ocultar/mostrar colecciones).
- **Menú contextual** (clic derecho, en la capa superior para quedar sobre las ventanas): nueva carpeta, nuevo documento (texto vacío o plantillas de `~/Templates`), seleccionar todo, pegar, actualizar, agrupar por tipo, ordenar por (nombre, fecha de modificación, fecha de creación, tamaño, tipo), widgets, opciones del escritorio, terminal, carpeta Escritorio, ajustes de pantalla (`nwg-displays`) y cambiar fondo (abre el selector de fondos en arco, el mismo de `Ctrl + P`). Sobre un archivo: abrir, cortar, copiar, copiar ruta, renombrar, mostrar en el gestor de archivos y mover a la papelera.
- **Opciones del escritorio…** abre Ajustes → Personalización → **Escritorio**, el único sitio con todas las opciones: activar el widget, tamaño (5 pasos), nombres, orden, organizar automáticamente, widgets de TickTick, monitores y colecciones. **Widgets**, en el mismo menú, muestra u oculta cada uno.
- **Colecciones**: **Agrupar por tipo**, en el clic derecho o en Ajustes, reúne Documentos, Imágenes, Vídeos, Música, Carpetas, Aplicaciones y Otros (según las casillas que aparecen debajo del interruptor) en colecciones translúcidas a la derecha; una colección con más archivos de los que caben se desplaza con la rueda. Arrastrar un archivo fuera de su colección lo deja en el escritorio; **Devolver a su colección** o soltarlo de nuevo en ella lo reincorpora. El botón ⋯ de cada colección permite contraerla, ordenar, ocultar las colecciones o desagrupar.

Las posiciones, el orden, los ajustes y el estado de las colecciones se guardan en `state/desktop.json` (ignorado por Git). `config/desktop.json` define el terminal, el gestor de archivos y la herramienta de pantallas. `scripts/desktop-files.py` vigila la carpeta con inotify y valida cada operación: solo actúa sobre elementos directos del Escritorio, no ejecuta su contenido, envía a la papelera con `gio trash` y usa `wl-copy`/`wl-paste` (`text/uri-list`) para copiar y pegar.

Ajustes → **Escritorio** tiene un interruptor para activar o desactivar todo el widget (iconos y menú contextual); la preferencia se guarda en `state/desktop.json`. `qs ipc call settings open desktop-widget` abre esa página.

### Monitores de los widgets

Con más de un monitor, Ajustes → Escritorio → **Monitores** elige dónde se ven los widgets del escritorio: *Mostrar los widgets en* vale para todos (un monitor o **Todos los monitores**) y los iconos y cada widget de TickTick pueden tener el suyo (*Igual que el general*, todos o uno). Un widget enviado a un monitor desconectado sigue mientras tanto al general.

Cada monitor recuerda sus sitios: el principal escribe los compartidos (`positions`, `order`, `widgetOrder` y la `position` de cada widget) y los demás parten de ellos hasta que se mueve algo allí, que se guarda en `layouts`, por monitor. Con los iconos en varios monitores, un archivo nuevo aparece bajo el puntero en el monitor donde se creó. Las opciones son `monitor`, `allMonitors` y `widgetMonitors` en `state/desktop.json`; las reglas están en `services/DesktopOutputs.js`.

```bash
qs ipc call desktop monitor all '*'              # todos; también un nombre, como HDMI-A-1
qs ipc call desktop monitor countdowns eDP-1     # solo ese widget (o icons, today, week…); '' = igual que el general
```

### Widgets del escritorio

`modules/desktop/WidgetBoard.qml` coloca ocho widgets sobre el fondo, cada uno en el monitor general o en el suyo: **Cuentas regresivas**, **Ahora**, **Hoy**, **Hábitos**, **Semana**, **Progreso** y **Enfoque**, con datos de TickTick, y **Vocabulario**, con tus apuntes. Ajustes → Personalización → **Escritorio** → *Widgets* tiene un interruptor para cada uno y el tamaño, común a todos.

- **Columna**: los que comparten lado se apilan solos, desde arriba a la derecha. Arrastrar uno cambia el orden (el recuadro indica dónde quedará y los demás le hacen sitio) o lo lleva a otra parte, donde se queda solo. Si la columna no cabe en el monitor, las listas largas enseñan menos filas (la rueda recorre el resto) y los widgets que aun así no caben pasan a otra columna, hacia el centro. **Flotante junto al widget** reserva la segunda columna solo si entre las dos no pasan del 40 % del ancho; en un portátil la tapan las ventanas. Las reglas están en `services/DesktopWidgets.js`.
- **Hoy** (`TodayWidget.qml`): las tareas atrasadas y las de hoy, con el color de su prioridad, y las que ya has terminado, tachadas. El círculo completa una tarea y la última línea añade otra para hoy (Intro la envía, Esc la descarta). Para elegir hora, lista o avisos, clic derecho → **Nueva tarea con detalles…**
- **Hábitos** (`HabitsWidget.qml`): los que tocan hoy, con su progreso y los días seguidos. El botón suma un paso hacia el objetivo; en uno ya cumplido, lo borra. TickTick solo permite crearlos en su aplicación.
- **Ahora** (`NowWidget.qml`): la tarea con hora que está en curso o cuánto falta para la siguiente, y lo que viene después. La barra se llena durante la última hora o a lo largo de la tarea.
- **Semana** (`WeekWidget.qml`): un punto por tarea pendiente en cada día (rojo si se pasó) y las próximas. Un clic en un día muestra sus tareas y la rueda cambia de semana. De las tareas que se repiten, TickTick solo envía la próxima.
- **Progreso** (`ProgressWidget.qml`): las tareas terminadas cada día de los últimos siete.
- **Enfoque** (`FocusWidget.qml`): un temporizador de sesiones y descansos, descrito abajo.
- **Vocabulario** (`EnglishWidget.qml`): una palabra de tus apuntes, en el idioma que elijas, con su pronunciación, significado y ejemplo, descrito abajo.
- **Datos**: los mismos de la barra, cada 5 minutos. `ticktick.py today done N` añade lo terminado en los últimos N días (7 con Progreso, 1 solo con Hoy); los hábitos se piden solo mientras su widget está activo. Las reglas de Ahora, Semana y Progreso están en `services/DesktopAgenda.js`.
- **Ratón**: doble clic abre TickTick (o los apuntes, en Vocabulario) y clic derecho abre el menú de cada widget: tamaño, actualizar, opciones y ocultar.

Cada widget guarda `enabled` y `position` en su clave de `state/desktop.json` (`countdown` y, para los demás, su nombre: `now`, `today`, `habits`, `week`, `progress`, `focus` y `english`); el orden está en `widgetOrder` y el tamaño en `widgetSize`.

```bash
qs ipc call desktop widget today off   # countdowns, now, today, habits, week, progress, focus o english; on, off o '' para consultar
```

#### Enfoque

`services/FocusState.qml` lleva un solo temporizador para todos los monitores; las reglas están en `services/FocusTimer.js`. Cada sesión (25 min) da paso sola a un descanso (5 min, o 15 tras la cuarta) y una notificación avisa de cada cambio; la siguiente sesión empieza cuando tú quieras, también desde la notificación.

- **Tarea**: un clic en su nombre, o el clic derecho, permite elegir entre las de hoy. En **Hoy**, el botón ▶ que aparece al pasar por una tarea empieza una sesión con ella.
- **Botones**: empezar o pausar, saltar a la fase siguiente y terminar. El tiempo en pausa no cuenta.
- **Ajustes → Personalización → Escritorio → Enfoque → Opciones**: las duraciones, cuántas sesiones hay hasta el descanso largo y si se guardan en TickTick.
- **TickTick**: las sesiones de 5 minutos o más se envían con `POST /focus` y salen en sus estadísticas. Una que falla se reintenta cada 5 minutos, hasta cinco veces, sin duplicarla. *Hoy* suma también las hechas con el temporizador de TickTick.
- El estado está en `state/focus.json`, así que el temporizador sigue tras reiniciar la barra.

```bash
qs ipc call focus toggle   # empezar, pausar o continuar; también skip, stop y status
```

#### Vocabulario

`services/EnglishState.qml` lee una nota por idioma (por defecto `~/Home/English Words.md`) y vuelve a leerla cada vez que se guarda; nunca escribe en ella. Muestra las filas con significado que están bajo títulos como `## Palabras`, `## Single Words` y `## Phrasal Verbs`; la pronunciación y el ejemplo pueden faltar. Un phrasal verb también puede ir con las demás palabras si su significado empieza por `[phr v]`:

```markdown
whippersnapper (/ˈwɪp.əˌsnæp.əʳ/) = mocoso, e.g. Listen to me, you young whippersnapper!
to bring down (/tə ˌbrɪŋ ˈdaʊn/) = reducir, e.g. It ==brought== his power ==down==.
```

La palabra se busca sola en su ejemplo. Si sale de otra forma (*brought*, de *bring*) o partida, se marca con el resaltado de Obsidian, `==así==`, en uno o varios trozos.

- **Idioma**: con dos listas o más, el título del widget dice cuál se ve y abre el menú para cambiarla; un punto avisa de que otra tiene algo pendiente. En *Compacta* es un botón, y también está en el clic derecho. Las listas son las que se activan con `flashcards add "Nota.md"`, y tardan hasta 5 minutos en salir. El nombre es el subtema de la nota (`deck: "Idiomas::Español::Mis palabras"`), que además le da sus propias palabras nuevas al día. Cada una sigue donde se dejó.
- **Estilos** (`modules/desktop/english/`): *Tarjeta* (por defecto), *Compacta* y *Lista del día* (tres palabras; un clic abre cada una).
- **Tarjeta** sigue a cada palabra y elige cómo enseñarla:
  1. Nueva: entera, con un botón «Leída». No cuenta como respuesta; se pregunta a los 10 minutos.
  2. *Repaso*: la palabra; descubres el significado y dices cuánto te costó. Cada respuesta (*Otra vez*, *Difícil*, *Bien*, *Fácil*) indica cuándo volvería.
  3. *Hueco*: recordada en dos días distintos, el ejemplo sin la palabra, con los mismos botones. Luego se alterna con *Repaso*; un fallo la devuelve a *Repaso*. Las que no salen en su ejemplo se quedan en *Repaso*.
  4. Sin nada pendiente, las que ya conoces, con flechas; no salen las de hoy ni las de mañana. Aquí **Repaso** ofrece cinco nuevas más.

  Los tres iconos de arriba cambian la vista a mano: la tarjeta enseña entera la palabra que se está preguntando y, con las flechas, las que ya conoces. A los 10 minutos vuelve a lo pendiente. Clic derecho deshace la última respuesta.
- **Textos largos**: del ejemplo que no cabe se ve su frase o lo que rodea a la palabra, con «…» donde se cortó. El significado se encoge un poco, pierde sus notas entre paréntesis o pasa a ocupar varias líneas. En *Tarjeta*, una flecha doble avisa de que falta algo: un clic en ese texto enseña el significado y el ejemplo enteros, y otro vuelve. En *Hueco*, la palabra sigue tapada.
- **Progreso**: lo lleva el programa `flashcards` de FlashCardApp (`~/Projects/App-Productivity/FlashCardApp`), que instala el perfil personal de `install.sh`, o su propio `install.sh`; `services/FlashcardsState.qml` solo le pregunta. Queda en `.flashcards`, junto a los apuntes. Sin el programa, la tarjeta enseña palabras al azar.
- **Cambio**: en *Compacta*, cada hora otra palabra al azar; ninguna se repite hasta que han salido todas. Las flechas y la rueda pasan a la siguiente o vuelven a la anterior. En *Tarjeta* solo cambian así las que ya conoces.
- **Opciones**: el estilo, solo palabras o solo phrasal verbs, cada cuánto cambia y la nota, en Ajustes → Personalización → Escritorio → Vocabulario → **Opciones**; el estilo y el grupo, también con clic derecho.
- Las reglas están en `services/English.js` y lo visto, en `state/english.json`.

```bash
qs ipc call english next   # también previous, undo (en Tarjeta) y status
```

### Cuentas regresivas de TickTick

`modules/desktop/CountdownWidget.qml` muestra tus cuentas regresivas de TickTick. Empieza con el estilo **Lista**.

- **Estilos** (`modules/desktop/countdowns/`): Lista, Tarjeta única, Mosaico, Anillos, Línea de tiempo y Número suelto. En Tarjeta única, Anillos y Número suelto la rueda del ratón cambia la cuenta principal. Los anillos se llenan desde la última repetición o, si la cuenta no se repite, desde el día en que se creó.
- **Clic derecho**: además de lo común, el estilo y las cuentas visibles. Los iconos que quedarían debajo de un widget pasan a una celda libre y vuelven cuando se aparta.
- **Ajustes → Personalización → Escritorio → Cuentas regresivas → Opciones**: lo mismo, con una muestra de cada estilo.
- **Datos**: `scripts/ticktick.py countdowns` lee `GET /countdown` cada 5 minutos y calcula la próxima fecha de las que se repiten; tras medianoche se recalcula. La última respuesta queda en `~/.cache/quickshell/ticktick/countdowns.json` (0600) para cuando no hay conexión. La API solo permite leerlas: se crean y editan en TickTick. Tampoco envía los dibujos, solo su nombre; `services/Countdowns.js` elige el icono más parecido.

El estilo y las cuentas ocultas se guardan en `countdown`, dentro de `state/desktop.json`. La regla `order` de `quickshell-bar-fade` (`config/layer_rule.lua`) deja el degradado de la barra por debajo del widget y de los iconos.

```bash
qs ipc call desktop countdowns list   # card, mosaic, rings, timeline, number, on, off; vacío: estado
python3 scripts/ticktick.py countdowns
```

**Nombres de los iconos.** Un nombre blanco sobre un wallpaper claro llega a 1,1:1 de contraste, así que Ajustes → Escritorio → *Nombres de los iconos* ofrece tres estilos (`labelStyle` en `state/desktop.json`): `pill` (Con píldora), `macos` (Con contorno) y `classic` (Clásico, la sombra suave de Deepin). Los dos primeros usan seminegrita, un halo oscuro pegado al trazo y, en `pill`, una placa oscura al 55 % tras cada línea (unos 4,5:1 incluso sobre blanco puro; sus rectángulos son opacos dentro de una capa que se atenúa entera, para que dos líneas que se solapan no dejen costura). Por defecto es `pill` en Skyline, cuyos paneles de cristal acompaña, y `classic` en los demás estilos. Los nombres dentro de una colección conservan la tinta del panel.

IPC: `qs ipc call desktop status`, `enable`, `disable`, `toggle`, `refresh`, `organize`, `ungroup`, `toggleCollections` y `settings`. Puedes asignar Alt+O u otra combinación global a `toggleCollections`; dentro del escritorio ya funciona sin atajo de Hyprland.

Pruebas: `python -m unittest tests.test_desktop_files tests.test_desktop_layout tests.test_desktop_surface tests.test_desktop_widgets tests.test_desktop_agenda tests.test_focus_timer tests.test_focus_state tests.test_english tests.test_english_state tests.test_desktop_monitors tests.test_desktop_personalization`.

## Dock

El dock inferior muestra, en orden, aplicaciones fijadas, recientes, la pila de una carpeta (Descargas), miniaturas de ventanas minimizadas y Papelera. Cada miniatura lleva el icono de su aplicación en la esquina inferior derecha. Acerca el cursor al borde inferior para mostrarlo; clic derecho abre sus acciones y los iconos fijados se pueden arrastrar para reordenarlos.

Clic en la pila despliega los archivos recientes en abanico, cuadrícula o lista; su clic derecho elige carpeta, orden y vista.

Clic derecho sobre un separador o margen vacío abre los ajustes de ocultamiento, ampliación y posición. Los separadores tienen una zona de clic más amplia. Las preferencias personales se guardan en `state/dock-config.json`, ignorado por Git; `config/dock.json` contiene solo los valores predeterminados. Puedes personalizar posición (`bottom`, `left`, `right`), pantalla, tamaño, ampliación y ocultamiento. La [guía del dock](modules/dock/README.md) documenta todos los controles, la minimización mediante un workspace especial y los comandos IPC.

## Mapa del código

### Composición y controles compartidos

| Archivo | Responsabilidad |
| --- | --- |
| `shell.qml` | Arranque, servicios únicos y comandos IPC públicos. |
| `modules/bar/BarWindow.qml` | Distribución de la barra, dimensiones y estado del monitor. |
| `widgets/BarTile.qml` | Botón base: icono/texto, hover, clics, rueda y tooltip. |
| `widgets/StatusTile.qml` | Variante compacta del botón base para controles de estado. |
| `modules/bar/BarPopups.qml` | Instancias de menús por pantalla, posición, exclusión y enrutamiento de atajos. |

### Secciones visibles de la barra

| Archivo | Responsabilidad |
| --- | --- |
| `modules/bar/WorkspaceGroup.qml` | Launcher y workspaces. En Skyline cada workspace es un plano (`WorkspaceMap.qml`); en los demás estilos, cada segmento es un workspace de esa pantalla: el activo lleva la píldora (clic, «Ventanas y espacios»; clic derecho, estilo del número) con el botón de su layout (`WorkspaceLayoutButton.qml`), y los demás muestran además los iconos de sus aplicaciones (`core/WorkspaceApps.js`). Al final van los especiales con ventanas (Tareas, Notas y otros), cuyo clic los abre o cierra. |
| `modules/bar/WorkspaceMap.qml` / `core/WorkspaceMap.js` | Plano de un workspace en la barra Skyline: sus ventanas en su sitio, en píxeles enteros, con la enfocada en el acento. Las que quedan tapadas asoman como tarjetas (dos como mucho). Clic en una ventana: va a ella; clic en la que ya tiene el foco o en un hueco: «Ventanas y espacios». Tras los workspaces, `WorkspaceLayoutPiece.qml` muestra el icono y el nombre del layout del actual: un clic en ella abre el menú de layouts, que incluye **Mostrar el número en la barra** (`workspaceNameShown`). El clic derecho en un workspace no abre nada. Dejar el puntero quieto solo muestra una etiqueta con el espacio, su layout y sus aplicaciones, y no vuelve a salir tras un clic hasta que el puntero se va. `services/WindowGeometry.qml` mantiene al día las posiciones: con cada evento de Hyprland y cada 3 s, porque mover o redimensionar no avisa. |
| `widgets/BarPlate.qml` / `widgets/BarCell.qml` | El cristal de los controles de la barra Skyline, de 18 px de alto, según el tema de la barra. En Clásica cada control tiene el suyo, se rellena hasta su nivel y va en el acento si está encendido (`active`); en los otros temas solo aparece bajo el puntero, y en Islas el nivel es una línea al pie. `BarTile` lo usa con `tiled` (con `bare`, solo bajo el puntero); `BarCell` es el control de estado que lo lleva en Skyline y es un `StatusTile` normal en los demás estilos. |
| `modules/bar/BarIslands.qml` / `core/BarIslands.js` | Las islas de cristal de los temas Islas y Mezcla: espacios, sistema (RAM, disco, CPU y red) y controles. Siguen el orden que tenga la barra; el sistema se junta en una sola isla salvo al editarla. El reloj, las aplicaciones y el menú van fuera. |
| `widgets/BarThemeCard.qml` | Tarjeta con vista previa de cada tema de la barra en Ajustes → Personalización → Barra superior. |
| `modules/bar/NetworkSpark.qml` | Las 12 últimas lecturas de red en la tesela: descarga hacia arriba y subida hacia abajo. Las cifras están en el tooltip. |
| `widgets/WorkspaceStar.qml` | Dibujo del símbolo del workspace activo. |
| `modules/bar/Taskbar.qml` | Aplicaciones abiertas en el workspace visible; emite las solicitudes de menú. Van sin fondo sobre la barra, con una píldora en la activa; en Skyline sin píldora y con el nombre solo en la activa. Según el espacio (`core/TaskbarFit.js`) muestra iconos con nombre, solo el nombre de la activa o solo iconos; `LeftModules.qml` le deja al menú global lo que necesita, hasta 260 px, y nada si la aplicación no tiene menú. |
| `widgets/AppIcon.qml` / `assets/AppIcons.json` | Imagen con fallback y correspondencias de iconos de aplicaciones. |
| `modules/bar/BarClock.qml` | Fecha/hora configurable, día de la semana y acceso al panel de la fecha: clic en la mitad izquierda, notificaciones; en la derecha, calendario. |
| `modules/bar/DesktopMenuModel.qml` | Menús del escritorio cuando no hay una ventana enfocada; acciones y carpetas XDG. |
| `modules/bar/StatusModules.qml` | VPN, filtro de luz azul, volumen, batería, RAM, Wi-Fi, ajustes rápidos, temas y energía. |
| `modules/bar/I3Bar.qml` | Barra inferior del estilo i3: botones de workspaces, línea de estado y bandeja; bloques e iconos se reordenan en modo edición. |
| `modules/bar/I3Block.qml` | Un bloque de la línea de estado de i3: texto, separador y acciones (clic, silencio y rueda del volumen). |
| `modules/bar/I3TrayIcon.qml` | Un icono de la bandeja de i3 y la activación de su menú. |
| `widgets/RingMetric.qml` | Indicadores de CPU/RAM/disco: nombre y porcentaje (en Skyline, icono y número con su nivel, o una columna en el tema Mezcla; naranja desde el 90 %) o anillos, con menú de presentación. |
| `widgets/BatteryGlyph.qml` | Batería horizontal sin porcentaje en la barra; carga restante, aviso crítico y rayo de carga. |
| `widgets/ControlCenterGlyph.qml` | Símbolo de dos deslizadores para abrir ajustes rápidos. |

### Estado compartido y consultas al sistema

| Archivo | Responsabilidad |
| --- | --- |
| `services/DesktopState.qml` | Audio, RAM, CPU y disco compartidos, historial de uso en memoria, reproductor MPRIS e iconos. |
| `core/Theme.qml` | Singleton de paleta y comunicación con el gestor de temas del escritorio. |
| `services/EmojiState.qml` / `services/EmojiLogic.js` | Lista de emojis (se lee al abrir el modo Emoji), recientes, tono de piel y búsqueda. |
| `services/LauncherState.qml` | Aplicaciones fijadas y estadísticas de uso del launcher. |
| `services/NetworkState.qml` | Estado resumido de la red. |
| `services/VpnState.qml` | Estado y operaciones de VPN. |
| `services/SunsetState.qml` | Estado y cola de operaciones del filtro de luz azul. |

### Menús y paneles

| Archivo | Responsabilidad |
| --- | --- |
| `panels/AppLauncher.qml` | Búsqueda, lanzamiento y fijación de aplicaciones. |
| `panels/WindowSwitcher.qml` | «Ventanas y espacios»: las ventanas abiertas y los workspaces, cada uno bajo el monitor donde está (de izquierda a derecha). Los espacios con nombre que una regla de Hyprland asigna a un monitor (Extra, Extra I y Extra II, del portátil) salen siempre, aunque estén vacíos; los números sin usar van al final, en tarjetas pequeñas, con el monitor donde se abren. Cada tarjeta es un mapa del escritorio; si alguna ventana taparía el icono de otra, se reparten en una cuadrícula, con la última usada primero, y a partir de siete un «+N» abre la lista. Las ventanas se mueven o intercambian arrastrándolas; el clic derecho (`panels/WindowTileMenu.qml`) ofrece abrirlas o cerrarlas. |
| `panels/BarControlGallery.qml` | Galería independiente para añadir controles a la barra y previsualización sin entrada durante el arrastre manual. |
| `panels/QuickSettings.qml` | Ajustes rápidos; integra `panels/WifiPane.qml` y `panels/VpnPane.qml`. |
| `panels/CalendarContent.qml` | Calendario compartido e incrustable con vistas Año/Mes/Semana/Día. |
| `panels/CalendarPopup.qml` | Envoltura opcional del calendario independiente. |
| `panels/ClockMenu.qml` | Clic derecho en la fecha: segundos, 24 horas y enlace a Ajustes → Sistema → Fecha y hora, donde está el resto (`panels/settings/DateTimePage.qml`). |
| `panels/MetricPopup.qml` | Marco común de los paneles de CPU, RAM, disco y red: cabecera, scroll y lectura periódica de `scripts/metric-details.py`. |
| `panels/CpuPopup.qml` / `panels/RamPopup.qml` / `panels/DiskPopup.qml` / `panels/NetworkPopup.qml` | Un panel por indicador, con sus propios datos. |
| `panels/AnswerSenses.qml` | Acepciones numeradas de una palabra en la tarjeta de respuesta del buscador universal. |
| `panels/DictionaryPane.qml` | Diccionario del buscador universal (modo Diccionario, `Super + D`): todas las acepciones de una palabra en español o inglés. |
| `panels/DictionarySites.qml` | Botones que abren la palabra en la RAE o en Cambridge, en la tarjeta de respuesta y en el diccionario. |
| `panels/EmojiPane.qml` | Selector de emojis del buscador universal (modo Emoji, `Super + .`): categorías, cuadrícula, vista previa y tono de piel. |
| `panels/BatteryPopup.qml` | Carga, salud y consumo de la batería, con el selector de perfil de energía. |
| `panels/SystemStatsMenu.qml` | Clic derecho en CPU/RAM/disco para elegir su presentación en la barra. |
| `panels/TaskMenu.qml` | Acciones sobre una ventana concreta. |
| `panels/ThemePopup.qml` | Colores a mano (`ThemeContent.qml`, también en Ajustes rápidos): seguir el fondo de pantalla, modo oscuro y las paletas del modo en uso como tarjetas. «Horario y más opciones…» abre Ajustes → Personalización → Colores (`panels/settings/ColorsPage.qml`), donde están el horario, la paleta de cada modo y todas las paletas. |
| `panels/WallpaperPicker.qml` / `panels/WallpaperArc.qml` | Selector de fondos de pantalla (`Super + Ctrl + P`, el control «Fondo de pantalla», el «Cambiar fondo de pantalla» del menú del escritorio o `quickshell ipc call wallpaper toggle`). Sin ventana detrás: las imágenes flotan sobre el escritorio en un arco (las oscuras a la izquierda del centro y las claras a la derecha, con una insignia de sol o luna), y debajo hay dos píldoras de cristal: una con el nombre y la posición, y otra con el buscador propio (por nombre, sin tildes ni mayúsculas, y sin distinguir entre claros y oscuros: al escribir pasa a Todos y las pestañas cuentan lo que encuentra, y al borrar vuelve a la pestaña de antes), las pestañas Todos/Claros/Oscuros y el botón Aleatorio (`Ctrl + R`, elige entre lo que se ve y lo aplica sin cerrar). Se abre en la pestaña del tema en uso (claro u oscuro) y centrado en el fondo actual. Teclas: `Tab` / `Shift + Tab` o las flechas izquierda y derecha pasan al fondo siguiente o anterior, `Re Pág` / `Av Pág` saltan cinco, `↑` / `↓` cambian de pestaña, `Enter` aplica y cierra, `Esc` cierra. También funciona la rueda. No usa el buscador universal. |
| `panels/settings/WallpaperPage.qml` | Ajustes → Personalización → Fondos de pantalla: la carpeta de la que leen el selector y `Super + Z` (selector de carpetas con `zenity`, «Restablecer» vuelve a `~/Pictures/wallpapers/Wallpapers`) y cuántas imágenes encuentra. |
| `panels/TrayMenu.qml` | Menús D-Bus de aplicaciones de la bandeja. |
| `panels/PowerMenu.qml` | Panel centrado de sesión y energía: Ctrl+Alt+Suprimir lo abre; Escape cancela; segundo clic confirma cada acción. |

### Notificaciones

| Archivo | Responsabilidad |
| --- | --- |
| `modules/notifications/NotificationHub.qml` | Servidor único de notificaciones, historial y avisos temporales. |
| `modules/notifications/NotificationToasts.qml` | Ventana de avisos temporales de cada pantalla, visible solo en la enfocada. |
| `modules/notifications/NotificationCenter.qml` | Panel de fecha: historial desplazable o calendario a toda la altura, elegidos en una barra inferior con las acciones. Mes, semana y día muestran las tareas de TickTick con fecha (`panels/CalendarAgenda.qml`, `services/TickTickAgenda.js`) y permiten completarlas y crear nuevas. El año (`panels/CalendarYear.qml`) marca cada día según las tareas completadas y pendientes; las completadas se piden con `ticktick.py completed AÑO` solo mientras se mira el calendario. Los hábitos de TickTick salen en Mes y Día (`panels/CalendarHabit.qml`) con su racha y se marcan desde ahí, hasta hoy; Semana cuenta los cumplidos de cada fecha. |
| `modules/notifications/NotificationGroup.qml` / `modules/notifications/NotificationGrouping.js` | Agrupación y expansión por aplicación/clase. |
| `modules/notifications/NotificationCard.qml` | Tarjeta compartida por el historial y los avisos. |
| `modules/notifications/NotificationSounds.qml` / `modules/notifications/NotificationSoundRules.js` | Reproducción y reglas de sonidos. |

### Servicio de notificaciones al iniciar sesión

Quickshell debe ser el único propietario de `org.freedesktop.Notifications`.
SwayNC incluye activación por D-Bus: una notificación puede iniciarlo incluso si
`systemctl --user is-enabled swaync.service` devuelve `disabled`. Si toma el nombre
antes de Quickshell, también recibe las notificaciones de `Super+Alt+C` (`notify-send`).

El instalador aplica `systemctl --user mask --now swaync.service` cuando el perfil
activo usa Quickshell. La máscara es por usuario y persiste al reiniciar; no se
eliminan SwayNC ni sus configuraciones. El script `restore_without_quickshell`
quita la máscara al activar el perfil clásico y la restablece al volver a Quickshell.
Tras corregir un conflicto en una sesión ya iniciada, reinicia Quickshell con
`~/.scripts/Hyprland/restartBar quickshell` para que registre su servidor.

### Adaptadores del sistema

Los scripts Python siguen siendo ejecutables independientes: consultan el sistema o realizan una operación concreta. QML consume sus resultados JSON. Ahora se agrupan en `scripts/`; sus argumentos siguen siendo los mismos.

| Script | Función |
| --- | --- |
| `scripts/network-status.py` | Resumen del estado de red. |
| `scripts/quick-settings-status.py` | Datos que necesita el panel de ajustes rápidos. |
| `scripts/emoji-insert.py` | Copia un emoji y, si `wtype` está instalado, lo escribe en la ventana activa. |
| `scripts/build-emoji-data.py` | Genera `assets/emoji.json` (emojis con palabras clave en español e inglés) a partir de datos de emojibase. |
| `scripts/metric-details.py` | Lecturas de solo lectura para los paneles de CPU, RAM, disco y red (`cpu`, `ram`, `disk`, `network`). |
| `scripts/system-details.py` | Información detallada de la batería. |
| `scripts/wifi-control.py` | Consultas y operaciones de Wi-Fi. |
| `scripts/vpn-control.py` | Consultas y operaciones de VPN. |
| `scripts/sunset-control.py` | Control y persistencia del filtro hyprsunset. |
| `scripts/wallpaper-picker.py` | `list` devuelve todas las imágenes de la carpeta de fondos (por defecto `~/Pictures/wallpapers/Wallpapers`, o la elegida en Ajustes) con su modo, que sale de la carpeta `light` o `dark` más cercana por encima (sin ninguna, queda sin clasificar y solo sale en Todos), y el fondo actual; `apply RUTA` lo fija igual que el buscador universal (`set_env background` y `wallpaper`); `random [--mode auto\|all\|light\|dark]` aplica uno al azar distinto del actual (es lo que hace `Super + Z`); por defecto (`auto`) elige entre los del tema en uso, leído de `~/.local/state/hypr-theme/current.json`, y entre todos si el tema no tiene ninguno de su modo. `folder`, `choose-folder`, `set-folder` y `reset-folder` leen y cambian la carpeta, guardada en `state/wallpaper-picker.json` (ignorado por Git). Ignora vídeos y comprueba que la ruta esté dentro de la carpeta. |

## Flujo de datos y acciones

Ejemplo con el volumen:

```text
PipeWire (salida predeterminada) → DesktopState.audioStatus {percentage, muted}
              ↑                                   ↓
              └── stepVolume / setVolume ← StatusModules (rueda, clic)
                  toggleMute
```

La barra habla con PipeWire a través de Quickshell, sin procesos ni consultas periódicas: el
número cambia al momento, también con las teclas. Todos los volúmenes, el de la salida y el de cada
aplicación, usan la escala de `wpctl`: 0,52 allí es 52 % aquí. Las teclas de volumen y `Super + F9` / `F10` piden el paso a la
barra (`qs ipc call volume step 1` o `-1`) y pueden pasar de 100 %; sin la barra usan `wpctl`.

Cada paso con las teclas o la rueda muestra su nivel en el borde derecho (`panels/LevelOsd.qml`, con
`services/OsdState.qml`) y suena `assets/volume-step.wav` ya al volumen nuevo; el sonido se quita en
el panel de audio. Las teclas de brillo usan `~/.scripts/utils/brightness`, que cambia el panel del
portátil mediante logind y avisa a la barra con `qs ipc call brightness level 60`; la rueda sobre el
sol cambia la luz de la pantalla de esa barra y muestra ahí su nivel. El brillo no suena.

`hypridle.conf` atenúa las pantallas por inactividad y las apaga. Como hypridle 0.1.8 puede olvidar
deshacerlo (si una aplicación retira su petición de no apagar la pantalla cuando ya está atenuada),
`services/IdleRecovery.qml` ejecuta `~/.scripts/utils/wakeScreens` cada vez que vuelves tras 30 s sin
teclado ni ratón: enciende las pantallas y restaura el brillo solo si quedó algo pendiente.

Ejemplo con el calendario:

```text
BarClock.calendarRequested(item)  (mitad derecha; la izquierda, notificationsRequested)
    → BarWindow conecta la señal
    → BarPopups.toggleDate("calendar")
    → NotificationCenter muestra CalendarContent; con "notifications", el historial
```

Los datos de larga duración se crean una sola vez en `shell.qml`. Las ventanas y menús se crean una vez por pantalla. Un componente visual no necesita conocer los identificadores privados de los menús de otro archivo.

## Dónde hacer los cambios habituales

- **Colores:** utiliza `Theme.*`. Las paletas se gestionan en la configuración de temas de Hyprland; no dupliques sus colores en cada botón.
- **Dimensiones y posición de las secciones:** `modules/bar/BarWindow.qml`.
- **Nombres de workspaces, indicador y navegación:** `modules/bar/WorkspaceGroup.qml`. El indicador activo mide 18 × 14 px, con margen dentro del grupo de 20 px.
- **Añadir un control a la derecha:** `modules/bar/StatusModules.qml`. Si abre un menú, emite una señal, conéctala en `modules/bar/BarWindow.qml` y gestiona la ventana en `modules/bar/BarPopups.qml`.
- **Cambiar qué ventanas aparecen como tareas:** el modelo de `modules/bar/Taskbar.qml`.
- **Cambiar la frecuencia de audio/RAM:** los `Timer` de `services/DesktopState.qml`.
- **Cambiar cómo se abre/cierra un panel:** las funciones de `modules/bar/BarPopups.qml`. `hidePanels()` evita repetir asignaciones sin cambiar las reglas de cada acción.

## Convenciones importantes

- Conserva `pragma ComponentBehavior: Bound` y la directiva `UseQApplication` de `shell.qml`.
- Declara las dependencias con propiedades; utiliza señales para comunicar acciones hacia el componente que coordina la interfaz.
- Usa `Theme.*`, `Google Sans Flex` y `Material Symbols Rounded` para mantener la integración visual.
- Registra cada componente nuevo en el `qmldir` de su carpeta e importa las carpetas dependientes mediante rutas relativas.
- Los overlays que se abren con atajos usan `PanelWindow` y foco exclusivo de layer-shell. No los sustituyas por popups con captura del ratón: un atajo no proporciona el serial que necesita ese tipo de captura.
- Los menús abiertos mediante un clic conservan `PopupWindow` y `grabFocus`, salvo el menú global: comparte un `HyprlandFocusGrab` con la barra para poder cambiar de categoría al pasar el cursor tras el primer clic.
- Los comandos Hyprland utilizan su API Lua mediante `hyprctl eval`. Conserva la validación de direcciones y los selectores explícitos de `TaskMenu` y `WindowSwitcher`.
- El workspace especial visible tiene prioridad sobre el workspace normal para las tareas y el nombre mostrado.
- `state/launcher-state.json` y `state/notification-history.json` son datos del usuario, no código fuente. No los sobrescribas durante una reorganización.

## Ejecutar y verificar

La configuración se recarga al guardar. No ejecutes una segunda barra completa para comprobar una instancia que ya está funcionando.

```bash
qs list
qs log --no-color -t 80
qs ipc call theme status
qs ipc call sunset status
```

Los siguientes comandos abren o cierran paneles en la pantalla enfocada:

```bash
qs ipc call launcher toggle
qs ipc call launcher windows
qs ipc call launcher launchpad
qs ipc call settings toggle
qs ipc call bluetooth status     # estado del adaptador y del audio de cada dispositivo
qs ipc call bluetooth toggle     # abre o cierra el panel de Bluetooth (monitor enfocado)
qs ipc call bluetooth repair AA:BB:CC:DD:EE:FF
qs ipc call recording status     # aplicaciones que graban audio ahora
qs ipc call recording toggle     # abre o cierra su ventana (monitor enfocado), si alguna graba
```

Para revisar sintaxis y formato, utiliza las herramientas de **Qt 6** instaladas en el sistema. En este equipo están en `/usr/lib/qt6/bin/`; los ejecutables sin esa ruta pueden pertenecer a otra versión de Qt.

```bash
/usr/lib/qt6/bin/qmlformat -n shell.qml
/usr/lib/qt6/bin/qmllint shell.qml modules/bar/BarWindow.qml
```

`qmlformat` sin `-i` solo imprime el resultado. El análisis estático de `qmllint` puede advertir sobre tipos dinámicos de Quickshell y `PanelWindow` aunque la configuración cargue correctamente; contrasta las advertencias con el registro del motor real.

Al comprobar un cambio de estructura, revisa ambas pantallas, los atajos de launcher/ventanas/ajustes, la bandeja, el calendario, el panel de colores, las notificaciones y el menú contextual de tareas. Una recarga sin errores no sustituye esa comprobación de comportamiento.


## Menú global de aplicaciones

El menú de la ventana activa aparece junto a los iconos de aplicaciones del workspace, en la pantalla enfocada. Usa la paleta del escritorio y muestra «…» cuando faltan píxeles antes del reloj. Con una ventana enfocada, solo aparece cuando la aplicación exporta un menú real compatible mediante D-Bus. Sin ninguna ventana enfocada, se muestran los menús Escritorio, Archivo, Editar, Ver, Ir, Ventana y Ayuda, con acciones nativas de Arch/Hyprland. Las operaciones que requieren selección o ventana permanecen deshabilitadas. Los iconos de cada entrada son los del tema Nirvana activo: las acciones de Dolphin (`edit-copy`, `tab-new`, `view-filter`…) son los iconos redondeados y de dos tonos de `nirvana-icons/tools/nirvana_actions.py`, claros u oscuros según el modo, no los trazos rectos de Sevi.

`services/GlobalMenuState.qml` administra un único puente `scripts/global-menu.py`; `modules/bar/GlobalMenuBar.qml` y `GlobalMenuPopup.qml` presentan sus categorías y acciones. El puente no modifica el entorno; la activación general GTK 3 usa `GTK3_MODULES` desde el fragmento de sesión y `environment.d`, conservando los portales.

Consulta [compatibilidad, arquitectura y diagnóstico](modules/bar/GLOBAL_MENU.md). Estado: `qs ipc call globalmenu status`. Pruebas: `python -m unittest discover -s tests -p 'test_global_menu.py'`.


## Fijadas del launcher y del dock

Haz clic derecho en una aplicación de la fila superior o de los resultados para abrir su menú: **Fijar/Quitar del launcher** y **Fijar/Quitar del dock** son acciones independientes. El botón de chincheta y `Ctrl+P` siguen modificando las fijadas del launcher. El menú contextual vive dentro de la superficie del launcher y conserva el foco del buscador.

El modo **Apps** sin texto muestra todas las aplicaciones, por uso o de la A a la Z según los botones **Más usadas / A–Z** (la elección se guarda en `state/launcher-state.json`). `panels/LetterTab.qml` es la pestaña del borde derecho: lleva la letra actual y baja por el borde como una barra de desplazamiento. Arrastrarla, girar la rueda encima o pulsar en otro punto del borde lleva la lista a esa letra y activa el orden A–Z; al desplazar la lista, la pestaña la sigue. Solo cuentan las letras que tienen aplicaciones. Al escribir desaparece y los resultados vuelven a ordenarse por relevancia y uso. El orden y las letras salen de `services/AppIndexLogic.js`.

El buscador aparece con un desvanecimiento de 210 ms, una escala de 97–100% y un desplazamiento vertical de 10 px; al cerrarlo invierte el efecto en 140 ms. La superficie se conserva solo hasta terminar la salida, pero el teclado y la zona de entrada se liberan inmediatamente. Las aperturas y cierres rápidos invierten la transición desde su posición actual. La búsqueda se prepara al abrir, sin borrar los resultados durante el cierre. Los accesos por barra e IPC conservan su comportamiento.

La fila superior muestra siete aplicaciones. Cuando contiene más de siete, aparece una barra horizontal que se puede arrastrar; al volver a siete o menos desaparece y la fila vuelve al principio. La selección por teclado desplaza la vista para mantener visible la aplicación elegida.

`Tab` baja a la siguiente aplicación y `Mayús+Tab` sube a la anterior, conservando el foco en la búsqueda. Las flechas mantienen su comportamiento. `Enter` abre la selección y `Escape` cierra primero el menú contextual, si está abierto.

`panels/LauncherAppMenu.qml` presenta las acciones de fijado y exclusión usando los estados compartidos de `LauncherState` y `DockState`. «Excluir de recientes» oculta la aplicación únicamente de las sugerencias del dock; «Mostrar en recientes» permite recuperarla desde el launcher. Las exclusiones se guardan junto con las preferencias del dock, sin afectar a las fijadas del launcher.

## Estilo visual

`core/Appearance.qml` concentra los materiales translúcidos, superficies sin contornos y medidas del estilo inspirado en macOS Sequoia. Sus colores derivan de `Theme`; cambiar la paleta o los temas claro/oscuro del horario sigue funcionando igual. `widgets/GlassSurface.qml` aporta la superficie y el fino reflejo superior de los paneles.

La barra mide 24 px, con controles de 20 px. Launcher, ajustes, menús, notificaciones y dock comparten superficies translúcidas; los acentos se reservan para estados y selecciones. Las notificaciones usan tarjetas sin contornos y controles tipo chip. El panel de fecha ocupa la altura disponible junto al borde derecho: las notificaciones se desplazan arriba y el calendario queda fijo abajo, con transparencia entre secciones. Un grupo contraído tiene un único resaltado: pulsar su encabezado o su cuerpo despliega la misma lista; las acciones y los botones de cierre conservan sus funciones independientes.

El blur lo realiza Hyprland, no un filtro QML sobre el contenido: `config/layer_rule.lua` del repositorio hypr aplica `blur`, `blur_popups` e `ignore_alpha = 0.2` al patrón `^quickshell(-.*)?$`. El umbral deja transparentes y sin blur las zonas vacías de las ventanas superpuestas. Debe conservarse esa regla al trasladar la configuración a otra máquina.

### Controles de escritorio y logo de Arch

Clic izquierdo en el logo: abrir el launcher. Clic derecho: elegir **Seguir los colores** (predeterminado) o **Azul original de Arch**. La preferencia se guarda en `state/appearance.json`, compartida por ambas pantallas y separada de las paletas y del horario. `core/AppearanceSettings.qml` preserva otras preferencias del archivo y solo guarda después de una lectura válida o de confirmar que no existe.

En los estilos distintos de Skyline, el nombre del workspace también tiene un menú con clic derecho (en Skyline, el color y el estilo del número están en Ajustes → Personalización → Barra superior): **Neutro (blanco/negro)** sigue `Theme.text` y **Acento del tema** sigue `Theme.accent`. La elección predeterminada es neutra; se guarda como `workspaceNameMode` en `state/appearance.json`, compartida por los monitores y conservando las demás preferencias. El mismo menú permite activar o desactivar **Negrita**, **Cursiva** y **Contorno de las letras** de forma independiente, con efecto inmediato y persistencia en `workspaceNameBold`, `workspaceNameItalic` y `workspaceNameOutline`. Por defecto la negrita está activada y la cursiva y el contorno, desactivados. Estas opciones mantienen el menú abierto para poder combinarlas.

Al activar «Editar la barra…», los módulos de ambos lados de la barra se balancean suavemente, muestran un contorno discreto y la barra resalta su línea inferior con el acento del tema. Los textos anchos tienen un movimiento más reducido para mantener su legibilidad. Al pulsar un módulo se detiene su balanceo para facilitar el arrastre; la zona de interacción y el orden guardado no dependen de la animación. Al bloquearse la barra desaparece el resaltado y se detienen las animaciones. El menú indica si la barra está en edición o bloqueada.

`widgets/ArchLogo.qml` reutiliza la geometría y el azul del SVG oficial de `assets/ArchLinux.svg`, con un relleno vectorial reactivo a `Theme.accent`. No genera imágenes al cambiar de tema. `DesktopButton.qml` y `DesktopSwitch.qml` definen los controles compactos utilizados en los paneles de red, VPN, calendario y horario.

`widgets/BarReveal.qml` anima la entrada de las ventanas que abre la barra (menús, calendario, notificaciones, Ajustes rápidos, energía…): se colocan dentro de la superficie y la deslizan desde el borde de la barra mientras aparece, hacia abajo con la barra arriba y hacia arriba con la barra abajo (`DesktopStyle.bottom`, estilos «Groundwork» y «Deepin/UOS»). La animación empieza con el primer fotograma que pinta la ventana. `widgets/ViewSlide.qml` desliza las vistas de Ajustes rápidos: desde la derecha al entrar en un detalle (Wi-Fi, VPN, mezclador…) y desde la izquierda al volver; la galería y las opciones de un control entran desde la columna. Al cerrarse (clic de nuevo en el icono, clic en el escritorio o fuera, Escape) hacen el camino inverso hacia la barra. Para poder animar el cierre, los menús de la barra usan `widgets/AnimatedPopup.qml` en lugar de `PopupWindow` con `grabFocus`: un grab de xdg_popup se destruye en el instante del clic exterior. AnimatedPopup conserva la API (`visible`, `anchor`, tamaños), mantiene la ventana unos 180 ms tras cerrarse y detecta los clics exteriores con `HyprlandFocusGrab`, que deja el teclado en el menú. Ajustes rápidos y el menú de energía usan `shown` como estado lógico: su ventana sigue visible, sin teclado ni entrada, durante la salida.

El calendario conserva Año/Mes/Semana/Día y comparte el panel de la fecha con las notificaciones. El calendario, el resumen del sistema, la batería y los ajustes rápidos comparten superficies suaves sin contornos; los menús contextuales usan listas con marca de selección. Elegir una paleta en Colores no cambia la que usan el modo claro, el oscuro y el horario, que se elige en Ajustes.

En modo **siempre visible**, el dock reserva espacio de trabajo en su borde para que las ventanas en mosaico o maximizadas no lo invadan. En fullscreen se oculta y libera esa reserva, independientemente del ocultamiento automático; al salir recupera su estado. El modo automático sigue sin reservar espacio.

La barra conserva sus 24 px: workspaces, aplicaciones y menús a la izquierda; indicadores y bandeja a la derecha, seguidos por el reloj. En Skyline la barra tiene tres temas, que se eligen en Ajustes → Personalización → Barra superior (`barTheme` en `state/appearance.json`): **Clásica** (`glass`, el predeterminado), una pieza de cristal por elemento; **Islas** (`islands`), los elementos en tres grupos con sus números y una línea de nivel; y **Mezcla** (`mix`), las mismas islas con RAM, disco y CPU como columnas, con las cifras en el tooltip. Los demás estilos conservan la píldora en el workspace y la aplicación activos. La flecha que sigue al último icono de la bandeja oculta o muestra esos iconos (no los controles); el estado se guarda en `state/appearance.json` (`trayExpanded`), vale para todas las pantallas y al editar la barra los iconos se muestran siempre. El módulo multimedia de la barra está desactivado; los controles de reproducción siguen disponibles en los ajustes rápidos.


El menú global también admite GMenu/GAction de GTK mediante `scripts/global_menu_gtk.py`. El exportador GTK 2/3 se activa por defecto con `scripts/build-gtk-appmenu.sh` y `scripts/gtk-global-menu.py enable-global`, ocultando los menús internos mientras esté disponible el registrador y conservando los GMenu nativos de Inkscape. También se detectan las instancias independientes de GIMP. La activación persiste al cambiar de tema; consulta [la guía GTK](modules/bar/GLOBAL_MENU.md#aplicaciones-gtk) para reproducirla en otra PC o deshabilitarla. GTK 4 requiere una barra GMenu exportada por la propia aplicación.

El icono de red abre directamente Wi-Fi. El símbolo del Centro de control abre la página principal de ajustes rápidos, donde siguen disponibles los controles Bluetooth. La batería muestra el porcentaje en el tooltip y en sus detalles; al 10 % o menos, sin alimentación externa, utiliza el color de alerta del tema y una exclamación. Los iconos de tema, energía y RAM usan la tinta neutra compartida de la barra.

Los ajustes rápidos siguen el estilo del buscador universal: panel sin borde,
esquinas de 20 px, tarjetas activas con selección suave e iconos sin círculos
superpuestos. El cierre, los controles multimedia y los botones de sesión usan
el mismo lenguaje visual. Se conservan las páginas con puntos y desplazamiento
horizontal, los accesos a temas/idioma/red/VPN y el mezclador por aplicación.
La altura sigue el contenido y se limita al espacio libre del monitor,
respetando la ubicación del dock. RAM, batería, tiempo activo, bloqueo y apagado
quedan fijos al pie mientras el contenido central puede desplazarse. No cambia
el control de audio ni el brillo de cada pantalla, ni añade dependencias.



### Arranque desde terminal

```bash
qs --no-duplicate --daemonize
```

`qs` y `quickshell` ejecutan el mismo programa. `--no-duplicate` evita iniciar dos copias y `--daemonize` permite cerrar la terminal sin detener la barra. Sin esas opciones, `qs` también funciona y muestra los registros en primer plano.

`services/HyprlandStartup.qml` inicializa los modelos IPC de Hyprland y espera 200 ms sin cambios en sus listas antes de crear las barras y los docks. Deben existir monitores y workspaces; una lista vacía de ventanas es válida. Esto evita el SIGSEGV observado con Quickshell 0.3.2 y Qt 6.12 durante `refreshToplevels()` / `Qt::endPropertyUpdateGroup()` al arrancar en frío. La recarga en caliente podía funcionar porque los modelos ya estaban cargados. El control solo afecta al arranque; después, las pantallas y ventanas siguen actualizándose normalmente.

El foco por pantalla se determina comparando `Hyprland.focusedMonitor.name` con el nombre de la pantalla. En Quickshell 0.3.2, `monitor.focused` puede quedarse en `false` para monitores creados por la consulta inicial antes de instanciar las vistas; esto ocultaba los menús globales y bloqueaba los atajos después de un arranque diferido. Se mantiene la espera inicial que evita el SIGSEGV.

### Atajos de Hyprland

`Ayuda → Atajos de Hyprland…` abre una guía con búsqueda y categorías; también está en el menú del logo de Arch y en `Super+F1`. Lee `hyprctl -j binds` cada vez que se abre: las descripciones y el orden proceden de `~/.config/hypr/config/keybind.lua` (`NN Categoría | Acción`), sin una lista duplicada. Los atajos sin categoría también se muestran. La guía solo consulta combinaciones, nunca ejecuta las acciones listadas.

Atajos principales: `Super+Espacio` aplicaciones, `Super+Tab` ventanas, `Super+Q` cerrar, `Super+M` minimizar al dock, `Super+F` flotante, `Super+Shift+F` pantalla completa, `Super+Ctrl+F` maximizar, `Super+Ctrl+C` centrar al 80%, `Super+1…0` espacios 1–10 y `Super+Shift+1…0` mover ventanas. `Super+N/T` abre Notas/Tareas; `Super+Alt+1…3` conserva los espacios con nombre del portátil.

### Reordenar la barra derecha

Clic derecho en una zona vacía de la barra → **Editar la barra…**. Arrastra con el botón izquierdo cualquiera de los controles de la derecha, incluido el reloj y cada icono de bandeja. En el lado izquierdo también puedes ordenar el logo de Arch, los espacios y los bloques de aplicaciones y menú global. Cada lado conserva su orden independiente. Durante la edición el arrastre sustituye al clic normal de esos controles. El mismo menú permite **Terminar de editar**; **Restablecer el orden** está en Ajustes → Personalización → Barra superior → Orden de los elementos y pide un segundo clic. Por defecto está bloqueada, y vuelve a bloquearse sola al dejar de usarla. El orden y el bloqueo se comparten entre monitores y se guardan en `state/bar-layout.json`, separado de los temas. Las posiciones de iconos de bandeja ausentes se conservan al reconectarlos.

### Reordenar la barra inferior (estilo i3)

En el estilo i3 la barra de abajo se ordena igual que la de Skyline: clic derecho en una zona vacía → **Editar la barra…** (sin galería: sus bloques no son controles), y se arrastran los bloques de la línea de estado (fecha, volumen, red, batería…) y cada icono de la bandeja, que pueden quedar mezclados. Los botones de workspaces siguen fijos a la izquierda. El menú ofrece también **Terminar de editar**; el orden se restablece en la misma página de Ajustes. El orden se guarda por monitor como `i3Order` en `state/bar-layout.json`, aparte de los de Skyline, así que cambiar de estilo no lo altera. Cada bloque se identifica por su módulo (`i3:cpu_temperature`, `i3:tztime`…; un módulo repetido lleva `#1`, `#2`) y los iconos con las mismas claves que en Skyline. Los huecos de un módulo que desaparece se conservan hasta que vuelve. Con la barra desbloqueada el arrastre sustituye al clic de cada elemento; clic derecho sobre uno abre el menú de la barra.

### Vista de ventanas y espacios

`Super+Tab` abre el selector existente con dos vistas: **Espacios** y **Lista**. La vista general coloca los iconos en las zonas que ocupan sus ventanas y agrupa los espacios bajo el monitor donde está cada uno, con los vacíos al final en tarjetas pequeñas. Con un único monitor van todos juntos. Al escribir en el buscador, los resultados aparecen automáticamente en Lista, con el título de cada ventana, su aplicación y su espacio. Filtra por aplicación, título o espacio; al borrar la búsqueda se recupera la vista elegida. En Espacios, haz clic sobre una ventana o pulsa Enter para activarla. Un clic sobre el fondo de una tarjeta de espacio (no sobre una ventana) cambia a ese espacio y cierra el selector. Arrastra una ventana a otra tarjeta para moverla; no hace falta mantenerla pulsada antes. Si la sueltas sobre otra ventana de la misma tarjeta, ambas intercambian sus posiciones en Hyprland. Con clic derecho puedes seleccionarla y usar el destino y el botón **Mover**. **Ver lista** muestra todas sus ventanas, incluidas las que no caben en la miniatura. En Lista se mantiene el clic para activar; clic derecho selecciona una ventana para moverla.

Las ventanas minimizadas en `special:quickshell-dock` quedan fuera; se restauran desde el dock. Los movimientos y los intercambios comprueban las direcciones, los procesos y el espacio de origen antes de aplicar el cambio.

### Tira de espacios

Una tira al lado de cada monitor con miniaturas de sus otros espacios. Está apagada al principio; se enciende en
Ajustes rápidos, con `Super+Ctrl+E` o en Ajustes → Ventanas → Tira de espacios, donde cada monitor elige entre **Fija**,
**Oculta hasta el borde** o **Sin tira**. Sin elegir nada es fija en los monitores de 1600 px o más y oculta en los
menores y en la pantalla de un portátil. Con el dock a la izquierda pasa al lado derecho.

- Un clic en una miniatura va a ese espacio; el botón `+` va al siguiente vacío del monitor.
- Al soltar una ventana sobre una miniatura se envía a ese espacio, en el lugar que ocupaba antes de arrastrarla.
- Fija reserva 150 px (`modules/stage/StageReservation.qml`) y `config/stage_strip.lua` ajusta las ventanas flotantes.
- Las miniaturas son capturas sueltas, que se renuevan al cambiar de ventana o de espacio, no vídeo.
- Se guarda en `state/appearance.json` (`stageEnabled`, `stageModes`). IPC: `stage toggle`, `stage mode <monitor> <fixed|auto|off>` y `stage status`.

### Distribuciones al arrastrar al borde superior

Arrastra una ventana por Hyprbar, por su barra propia o con Super y el botón izquierdo hasta los primeros 24 px del monitor. Baja al selector, elige una zona y suelta el botón: mitades, una ventana arriba y otra abajo, proporciones 1/3–2/3, tercios, cuadrantes, área completa y dos variantes para tres ventanas (una mitad completa a la izquierda o a la derecha y dos cuartos apilados al lado contrario). La vista previa respeta la barra, el dock y la barra de título; alejarse hacia abajo o soltar fuera de las zonas cancela. Cada monitor usa sus propias coordenadas, sin nombres de pantalla fijos.

En Ajustes → Ventanas → Distribución está **Snap sin márgenes**. Es una preferencia global opcional, desactivada inicialmente,
guardada en `state/appearance.json`. Solo las ventanas ajustadas mediante Snap o
Completa reciben la etiqueta de estilo: ocupan el área útil sin separaciones ni
borde del compositor. Las flotantes libres y los diálogos
mantienen su apariencia; extraer o centrar una ventana elimina su etiqueta. Las
reservas de la barra y de un dock fijo se respetan. Cambiar la opción reajusta las
celdas existentes sin cambiar el foco ni elevar las ventanas; sus zonas sobreviven
a una recarga de configuración mediante etiquetas, sin guardar datos en Git.

El selector superior de Snap deja **Completa al extremo derecho**. Filtra los otros
diseños según el área útil del monitor del arrastre (escala, rotación y reservas
incluidas): cada zona debe disponer de al menos 480 × 240 píxeles lógicos. Así,
en 1366 × 768 ofrece seis diseños y en 1920 × 1080 los nueve actuales. El panel
se estrecha cuando hay menos opciones. El ajuste
Completa al soltar arriba sigue activo.

Al soltar, `config/snap_layout.lua` coloca la ventana dentro de Hyprland en un solo paso; si queda
una única ventana y una única zona, las dos se mueven a la vez y el foco sigue en la arrastrada. El
movimiento usa el muelle `geometrySpring` de `config/animation.lua`, y el selector y la vista previa
se funden mientras las ventanas llegan.


Snap Assist completa automáticamente el último hueco de cualquier disposición
cuando queda una sola ventana candidata y una sola zona libre. No muestra una
selección redundante; si quedan varias ventanas o destinos posibles, mantiene
la elección manual, y la última ventana acompaña a la penúltima que se elige.
La colocación automática usa las mismas validaciones de identidad, monitor, workspace y geometría que la manual; un
error no provoca reintentos automáticos en bucle.

`SnapState` escucha un puente nativo que consulta los arrastres reales de Hyprland; no captura los clics ni crea atajos globales. El módulo `config/window_drag_geometry.lua` de Hyprland recupera el tamaño libre al extraer una ventana y redistribuye las restantes. El puente permite reanclar únicamente el arrastre MOVE flotante actual, con dirección/PID/identidad estable validados, tras ese cambio de tamaño; usa la API pública del controlador sin iniciar gestos. También asocia cada MOVE flotante al botón físico que lo inició: al soltar ese mismo botón, finaliza únicamente el arrastre verificado si Hyprland todavía lo mantiene activo y entrega a Snap la posición exacta de la suelta. Así no hace falta un segundo clic sobre el selector. Los clics sin superar el umbral de arrastre, las sueltas de otros botones y las identidades reutilizadas no provocan un Snap. La identidad de arrastre normaliza el ID hexadecimal de Lua y el entero del puente nativo (Hyprland 0.57); una celda sin márgenes también se reconoce tras recargar. El selector no recibe entrada ni toma el foco. El puente se compila en la caché con GCC y los headers de `pkg-config hyprland`, comprueba el ABI antes de cargar y se recompila si cambian el código o la versión instalada. `qs ipc call snap status` muestra disponibilidad y errores. Los movimientos finales validan dirección, PID, identidad estable y monitor. Ese mismo puente observa las solicitudes nativas de minimizar de Wayland y XWayland y las envía a la cola del dock; los botones propios de las aplicaciones utilizan así el aparcamiento, la animación y la restauración existentes. Véase [Minimizar y restaurar](modules/dock/README.md#minimizar-y-restaurar-en-hyprland). Las solicitudes nativas de maximizar/restaurar se entregan a Snap: usan su zona Completa flotante y recuperan el tamaño anterior al restaurar. Hyprbar utiliza la misma operación; los atajos nativos de Hyprland permanecen disponibles.

**Esquinas de las ventanas ajustadas (modo Libre).** Con **Snap sin márgenes** (Ajustes → Ventanas → Distribución → «Modo libre · pantalla completa»), las celdas de Snap
llenan su zona sin margen ni borde. Todas, ocupen la pantalla entera (maximizada o zona completa) o
solo una parte, **conservan por defecto sus esquinas redondeadas**; el interruptor **Esquinas rectas en Snap**
(`snapFullCorners: "square"` en `state/appearance.json`) las vuelve rectas. `SnapState` lo envía a
Hyprland con `config.window_geometry.set_snap_flush(enabled, corners)`: la regla `quickshell-snap-flush`
(etiqueta `geometry-snap-flush`) quita el borde y la regla `quickshell-snap-square` (etiqueta
`geometry-snap-square`) quita el redondeo; la segunda solo se pone cuando se piden
esquinas rectas. Cambiar solo las esquinas no mueve ninguna ventana. La pantalla completa real
(F11) la dibuja Hyprland sin esquinas y no depende de este ajuste.

Con esquinas redondeadas, fuera de cada esquina queda un hueco por donde se
ve el fondo de pantalla. Arriba lo cubre la franja del degradado de la barra (o la sombra del cristal)
(`modules/bar/BarFadeTail.qml`), que se funde con la barra. Abajo, `modules/bar/BarFadeCorner.qml`
pone en cada esquina el mismo degradado del revés (más oscuro en el borde de la pantalla); no
reciben entrada. `scripts/screen-corners.py` (leído por `core/ScreenCornerState.qml`, que solo lo
ejecuta mientras hace falta) avisa de qué esquinas inferiores de cada monitor tienen una ventana así: una celda que
llega hasta ella, con `geometry-snap-flush` y sin `geometry-snap-square`, visible y sin pantalla completa
real. Con «Sin efecto», con esquinas rectas o en los demás estilos no se dibuja nada.

El puente incluye una capa nativa para el modelo de ventanas de Hyprland 0.57
(backends, metadatos, presentación y eventos IPC), manteniendo la ruta de la API
anterior. La compilación incluye esa capa en la huella de caché. Las identidades
se validan tanto en formato numérico como hexadecimal de Lua, conservando las
comprobaciones de dirección y PID en Snap y en el dock. Las capturas de Hyprbar
utilizan el contexto de renderizado de la versión instalada.

Si los paquetes de Hyprland se actualizan con la sesión abierta, el SDK instalado
puede diferir del compositor en ejecución. El cargador comprueba ambos commits
antes de compilar y conserva el puente ya cargado cuando su versión coincide con
la requerida por esta configuración. La caché identifica el ABI del compositor,
sin invalidarse por cambios meramente informativos en las bibliotecas instaladas.
`qs ipc call snap status` muestra `available`, el diagnóstico `bridge` y los errores;
`qs ipc call snap retry` repite la comprobación. Una recarga de la configuración
reintenta la inicialización si Snap no estaba disponible. Los errores del compilador
incluyen ahora su diagnóstico, en lugar de limitarse al código de salida.

Tras colocar una ventana, las zonas libres del diseño elegido muestran un asistente al estilo de Windows 11. En la zona activa aparecen miniaturas reales con el título de las ventanas del mismo espacio y monitor: un clic coloca la ventana de inmediato y pasa a la siguiente zona libre. Puedes hacer clic en otra zona para elegirla primero. No hay formularios ni botón de aplicar; las ventanas ya colocadas conservan su posición. Tab o las flechas recorren las miniaturas y Enter coloca la seleccionada. Esc o un clic fuera descartan las sugerencias restantes sin deshacer las elecciones anteriores. Si hay muchas ventanas, la zona permite desplazarse; si una aplicación no permite la captura, aparece su icono.

Las ventanas minimizadas, fijadas o de otros espacios y monitores quedan fuera. Antes de cada colocación se comprueban la identidad, el espacio y el monitor, además de la posición de las ventanas ya colocadas. El asistente termina al llenar las zonas o agotar los candidatos; las ventanas adicionales no se redistribuyen automáticamente.

## Layout del workspace

En Skyline, el layout es una pieza con su icono y su nombre tras los workspaces, y su menú se abre con un
clic: se queda abierto hasta elegir o hacer clic fuera. En los demás estilos, el módulo
**Auto / Dwindle / Scroll / Master / Monocle**, junto al nombre del workspace, abre el menú al mantener el cursor encima (también con clic).
Puedes cruzar el pequeño margen hasta el menú sin que se cierre; al alejarte
se oculta. No toma el foco del teclado ni cambia de monitor. Se puede mover
con la edición de la barra, igual que el resto de módulos.

**Flotante (cascada)** coloca las ventanas nuevas de forma escalonada; las zonas de Snap se eligen manualmente.

**Flotante junto al widget** es igual, pero no tapa los widgets de TickTick del escritorio: descuenta la columna que ocupan,
a la izquierda o a la derecha según dónde estén, al abrir, centrar, maximizar y ajustar ventanas con Snap (también
en su vista previa y en Snap Assist). Al elegirlo, las ventanas ajustadas se reparten el espacio que queda y las libres
solo se mueven si tapan el widget; una que se suelte encima vuelve a su lado. Si el widget cambia de sitio, de
tamaño o de monitor, las ventanas lo siguen. Solo se ofrece en los monitores que muestran el widget (Ajustes → Escritorio → Monitores); en los demás, un workspace que lo tuviera elegido es *Flotante (cascada)*. Con el widget en el centro (o si ocuparía más del 40 % del ancho) no se
descuenta nada y el menú lo dice. La pantalla completa sí lo tapa. `core/WidgetSpace.qml` mide la columna y la envía a
`config/widget_space.lua`; `window_geometry.area` la resta solo en los workspaces con este layout.

Los otros cuatro usan los layouts nativos de Hyprland y pasan a mosaico únicamente las
ventanas principales del espacio visible en ese monitor. Las ventanas nuevas
siguen la elección; los diálogos, visores, ventanas fijadas y reglas
particulares quedan protegidos. Las elecciones se conservan al recargar la
configuración y duran hasta cerrar la sesión de Hyprland (`config/workspace_modes.lua`).
`Super+Ctrl+L` comparte este motor para alternar Scrolling/Dwindle. El adaptador
`scripts/workspace-layout.py` valida de nuevo el monitor y la identidad del
workspace antes de actuar; rechaza menús abiertos sobre un espacio que ya cambió.

Al cambiar una disposición Snap completa a **Dwindle**, se reconstruye su árbol
de divisiones desde las posiciones actuales, incluidas proporciones, orientación
y orden de las ventanas. Al volver de un layout nativo a **Flotante**, se conserva
el contorno actual de cada ventana, compensando bordes y la reaparición de Hyprbar;
no se restaura una geometría antigua ni se redistribuye en cascada. Las ventanas
liberadas dejan de pertenecer a sus antiguas celdas Snap y se pueden mover libremente.
Las ventanas protegidas siguen excluidas. Una disposición libre superpuesta,
incompleta o incompatible con las divisiones de [Dwindle](https://wiki.hypr.land/configuring/layouts/dwindle-layout/)
utiliza el mosaico nativo habitual, porque no tiene un árbol equivalente.

### Compatibilidad de repintado

En este equipo Hyprland usa `debug.damage_tracking = 1` en `~/.config/hypr/hyprland.lua`: al cambiar algo repinta el monitor completo, evitando restos rectangulares de menús y paneles. Mantiene VFR y omite las pantallas sin cambios, con mayor trabajo gráfico durante cada actualización que el modo parcial predeterminado. El menú global conserva fija su superficie nativa y mueve la cascada dentro de una máscara de entrada para evitar saltos al cambiar de categoría. Las columnas se conservan por nivel y las filas por su ID D-Bus; abrir submenús o refrescar sus datos no reconstruye los menús que ya están visibles ni reinicia su desplazamiento. Véase [diagnóstico del menú global](modules/bar/GLOBAL_MENU.md#rastros-rectangulares-al-actualizar-superficies).

### Orden predeterminado e indicadores

`core/BarDefaults.js` define el orden de la captura de referencia: logo, espacios (con los especiales y el layout), aplicaciones y menú global. A la derecha, disco y CPU siguen a RAM. «Restablecer orden» usa estos valores; los cambios manuales siguen guardándose en `state/bar-layout.json`.

`DesktopState` comparte un único `scripts/system-metrics.py` entre monitores: uso de CPU por diferencia de contadores de `/proc/stat` cada 2 segundos y espacio del sistema de archivos de la carpeta personal cada 30 segundos. El disco muestra porcentaje ocupado; su tooltip detalla espacio utilizado, total y libre. Ambos indicadores abren el resumen del sistema al hacer clic. Una lectura ausente se muestra como `—`.

La prueba del propietario del botón se ejecuta sin modificar ventanas reales:

```bash
g++ -std=c++20 tests/snap_drag_release.cpp -o /tmp/snap-drag-release-test
/tmp/snap-drag-release-test
```

## Actualizaciones de Arch Linux

El módulo de actualizaciones aparece junto a CPU y antes del botón de colores; se puede mover como los demás módulos sin restablecer el orden guardado. Muestra el total de paquetes pendientes de los repositorios y AUR. Clic abre la lista con versiones actual/nueva y fuente; clic derecho abre las opciones del contador y «Comprobar ahora» fuerza una consulta. Se traduce con el idioma de la interfaz.

`services/UpdatesState.qml` comparte una sola comprobación entre monitores. `scripts/arch-updates.py` usa `checkupdates --nocolor` (`pacman-contrib`, incluido en `installer/packages/essential.txt`) con una base independiente bajo `$XDG_CACHE_HOME/quickshell/arch-updates/`. Para AUR consulta `yay -Qua` o `paru -Qua` si existe alguno; no instala paquetes ni ejecuta una actualización del sistema. Comprueba cada 30 minutos, reutiliza la caché al recargar la barra y detecta cambios de la base local después de instalar o actualizar paquetes. La salida vacía con código 1 de `yay -Qua` indica que no quedan actualizaciones de AUR y limpia los resultados anteriores. Ante un error real conserva la última lista disponible y muestra el fallo; no presenta un fallo de red como cero actualizaciones. AUR figura como no disponible si no hay helper.

La lista se presenta en `panels/UpdatesPopup.qml`. La caché y las bases temporales quedan fuera del repositorio. Consultas IPC:

```bash
qs ipc call updates status
qs ipc call updates refresh
```

Referencia: [checkupdates de pacman-contrib](https://man.archlinux.org/man/checkupdates.8.en).

El módulo muestra por defecto un único contador con el total. Su menú de clic derecho permite elegir «Un solo contador (total)» o «Separar Arch y AUR» (`Arch N · AUR M`), y también comprobar ahora. La preferencia se guarda en el archivo privado `state/appearance.json`, se comparte entre monitores y se conserva al recargar Quickshell. En el modo separado se muestra «—» para una fuente sin una consulta válida. El desplegable muestra a la vez **Arch · pacman** a la izquierda y **AUR · yay** (o paru si ese es el helper detectado) a la derecha (`panels/UpdatesSourceCard.qml`), cada una con su contador y su estado incluso cuando no hay paquetes, en orden alfabético y con su propio scroll, así que una lista larga no tapa la otra. Cada paquete ocupa una línea; en la versión nueva se resalta solo lo que cambia (`services/UpdateVersions.js`): `4.3.2 → 4.3.3`, o `2.3.11-1 → -2` si es el mismo programa reempaquetado. Si no cabe se omite la versión anterior, y al pasar el puntero se ve completa. El panel mide lo que la lista más larga, hasta 580 px. La separación es visual; las comprobaciones siguen siendo de solo lectura y no instalan actualizaciones.

### Instalar las actualizaciones

El botón «Actualizar todo» (en el desplegable, y también en el menú de clic derecho) ejecuta `scripts/arch-upgrade.py`: primero `sudo -A pacman -Syu --noconfirm` y después `yay -Sua --noconfirm --sudoflags -A` (o paru) si hay helper. Mientras dura, el módulo de la barra cambia al icono de descarga, en color de acento y con un pulso lento, y muestra «Actualizando Arch…» o «Actualizando AUR…» (con un candado y «Esperando contraseña…» mientras espera la contraseña). Al terminar vuelve a comprobar las actualizaciones y el módulo recupera su contador.

- **Contraseña.** sudo la pide a través de `scripts/arch-upgrade-askpass.py`, que pregunta al ejecutor por un socket en un directorio privado de `$XDG_RUNTIME_DIR`; el ejecutor la pide a Quickshell, que muestra `panels/UpdatePasswordPrompt.qml` centrado en el monitor enfocado, con el fondo desenfocado. La contraseña solo viaja por la entrada estándar del ejecutor y el socket: nunca va a disco, a registros ni a argumentos. Se reutiliza en memoria para la fase AUR; si sudo vuelve a preguntar desde el mismo proceso, se descarta y el aviso indica «Contraseña incorrecta». Esc o «Cancelar» no envían nada y sudo abandona sin actualizar. Si sudo no necesita contraseña, no aparece.
- **Mensajes de paquetes.** Las líneas de los scriptlets de instalación y los avisos de pacman (`.pacnew`, etc.) se atribuyen al paquete que se estaba instalando; los avisos de los hooks, al hook, y los de yay (paquetes marcados como desactualizados…), a yay. Cada grupo se envía como una notificación cuyo nombre de app es el paquete; hay un máximo de 6 por actualización. La compilación de makepkg no genera notificaciones.
- **Resultado.** Una notificación final dice cuántos paquetes se actualizaron o qué falló: contraseña incorrecta, cancelado, sin red, conflicto, base de datos bloqueada, sin espacio, firma no válida o compilación AUR. La salida completa (sin la contraseña) queda en `$XDG_CACHE_HOME/quickshell/arch-updates/last-upgrade.log`.
- Si Quickshell se recarga durante la actualización, el ejecutor sigue hasta el final (ignora SIGTERM y pacman hereda SIGPIPE ignorado) y notifica igualmente.

Para probarlo sin tocar el sistema hay un modo de simulación con salida de ejemplo; su sudo simulado acepta la contraseña `prueba`:

```bash
qs ipc call updates simulate ok          # también: conflict, network, nopassword
qs ipc call updates upgrade              # actualización real
```

## Tareas de TickTick

TickTick vive en el calendario del panel de fecha (`panels/CalendarContent.qml`); no tiene panel ni icono propios.

**Primer uso en un equipo.** Hace falta `secret-tool` (paquete `libsecret`) y un llavero de Secret Service en marcha (`config/autostart.lua` arranca `gnome-keyring`). Sin token, el calendario muestra el botón **Conectar TickTick** y **SUPER+ALT+T** abre directamente el formulario (`panels/CalendarToken.qml`). Con la cuenta conectada, el botón de la llave de la cabecera permite cambiarlo.

**Crear.** **SUPER+ALT+T** (`config/keybind.lua`) abre la hoja de nueva tarea para hoy (`panels/CalendarTaskSheet.qml`); el botón **+** la abre para el día seleccionado. Tiene título, fecha, hora, lista, recordatorio (incluido el constante) y prioridad. La hora acepta `8:00 AM`, `8pm` o `20:00` (`modules/tasks/TaskTime.js`); sin hora, la tarea es para todo el día. Enter en título u hora crea la tarea y Escape cierra primero la hoja y después el panel.

**Teclado.** Tab recorre título → fecha → hora → Crear → lista → recordatorio → prioridad y, en Mes y Día, la lista del día: ahí ↑/↓ e Inicio/Fin se mueven, Enter edita, Espacio completa la tarea o marca el hábito (y despliega «Atrasadas»), Supr dos veces borra y Tab vuelve al título. En la fecha, ←/→ cambian de día, ↑/↓ de semana y Enter abre el mes; en la prioridad se elige con las flechas.

**Editar y borrar.** Al pulsar una fila (o con Enter) la hoja muestra los datos de la tarea más las notas (Mayús+Enter añade una línea, Enter guarda) y un botón **Borrar** que pide un segundo clic. Una tarea no se puede mover de lista desde aquí.

**Recordatorios y notificaciones.** Cada tarea usa los recordatorios guardados en TickTick: los que pongas en la app o en el calendario (chip de la campana de la hoja de tarea): «A tiempo», 5 y 30 minutos, 1 hora y 1 día antes, o uno personalizado como `10m`, `2h` o `1d`; en tareas de todo el día, el mismo día o el anterior a las 9:00. Se guardan en TickTick, así que también suenan en el móvil. Una tarea con hora sin recordatorios avisa al empezar; una de todo el día sin recordatorios no avisa. Al crear una tarea con hora se marca «A tiempo» salvo que cambies el selector. Cuando el reloj del sistema llega a un recordatorio se envía una notificación (con el sonido de TickTick del hub) con **Completar**, **Posponer 10 min** y **Ver tareas**, y aparece el chip «En 15 min · Título» a la izquierda de la bandeja durante 30 segundos (pasar el puntero lo mantiene; clic abre el calendario con las tareas de hoy y clic derecho lo descarta). **Recordatorio constante** es una preferencia local por tarea (`state/ticktick.json`, TickTick no tiene ese campo): la notificación es crítica y, gracias a la pista `x-quickshell-sticky` que respeta `NotificationHub`, no se oculta hasta que la atiendas. Después de suspender solo se avisan los recordatorios de los dos últimos minutos. Si la app de escritorio de TickTick también está abierta, recibirás su propia notificación además de esta.

`services/TickTickState.qml` es la única instancia compartida: consulta cada 5 minutos, al abrir el calendario y después de cada cambio, y serializa las ediciones. Las reglas del recordatorio están en `services/TickTickReminders.js` (`reminderSeconds`, `snoozeMinutes` y `refreshMinutes` se ajustan en el servicio). El selector es `modules/tasks/ReminderPicker.qml`. Cada barra puede mostrar el recordatorio `ReminderChip`. `scripts/ticktick.py` habla con la [Open API de TickTick](https://developer.ticktick.com/) y comparte el token con [inkwell](https://github.com/lethc/inkwell) y [obsidian-sync.nvim](https://github.com/lethc/obsidian-sync.nvim), y lo busca en el mismo orden que ellos: la variable `TICKTICK_TOKEN`, Secret Service (`secret-tool`, servicio `obsidian-nvim-sync`, cuenta `ticktick-token`) y el archivo 0600 que inkwell solo escribe si se lo pides (`$XDG_STATE_HOME/obsidian-nvim-sync/ticktick-token`). El token nunca pasa por argumentos ni por la salida. Si no hay token (primer uso) o TickTick lo rechaza, el calendario ofrece el formulario para pegarlo: `ticktick.py connect` lo recibe por stdin, lo comprueba contra la API y solo entonces lo guarda en esa entrada del llavero, así que Neovim y Obsidian usan la misma conexión. Las fechas se interpretan en la zona horaria del sistema.

```bash
qs ipc call ticktick toggle    # nueva tarea en el calendario del monitor enfocado (SUPER+ALT+T)
qs ipc call ticktick refresh
qs ipc call ticktick remind    # muestra ahora el chip y la notificación de la siguiente tarea
qs ipc call ticktick status
python -m unittest tests.test_ticktick
/usr/lib/qt6/bin/qmltestrunner -platform offscreen -input tests/qml/tst_ticktick_reminders.qml
/usr/lib/qt6/bin/qmltestrunner -platform offscreen -input tests/qml/tst_task_time.qml
```

## Modo presentación

Abre **Ajustes rápidos → Modo presentación** y elige **30, 60 o 120 min** o
**Hasta desactivar**. El icono de presentación aparece en la barra mientras
el modo está activo. Haz clic en él para cambiar la duración o terminar el
modo. La inactividad no apaga ni bloquea la pantalla durante la presentación.
Las alertas se silencian y las notificaciones que admiten historial siguen
allí. Al terminar se vuelve a respetar tu preferencia de «No molestar».

## Perfiles de escritorio

Abre **Ajustes → Sistema → Perfiles de escritorio**. También puedes llegar
desde **Pantalla** o con `qs ipc call settings open settings:system/profiles`.

1. Con las pantallas y los espacios de trabajo como los usas habitualmente,
   introduce un nombre como **Portátil** o **Portátil + HDMI** y pulsa **Guardar**.
2. Conecta las mismas pantallas activas que guardaste y pulsa **Aplicar** en el
   perfil correspondiente. Se recuperan las posiciones, resolución, frecuencia,
   escala y rotación, y se reasignan los espacios de trabajo que sigan abiertos.
3. Para quitar un perfil guardado, pulsa **Eliminar** y luego **Confirmar**.

Los perfiles se conservan entre sesiones en `state/desktop-profiles.json`. Se
aplican a la sesión bajo demanda. Si recargas la configuración de Hyprland o
cambias de pantallas, vuelve a elegir el perfil que quieras usar.

## Perfiles de energía

Haz clic en el icono de **batería** de la barra y elige **Ahorro**,
**Equilibrado** o **Rendimiento** en **Perfil de energía**. El panel resalta el
perfil activo y muestra las opciones que ofrece el equipo, también mientras
está conectado al cargador.

Quickshell consulta `power-profiles-daemon` por D-Bus. El instalador incluye el
paquete. En una instalación existente, puedes añadirlo con
`sudo pacman -S --needed power-profiles-daemon` y volver a abrir el panel.

## Dispositivos de audio y volumen por aplicación

Haz clic en el icono de volumen de la barra o abre Ajustes rápidos y pulsa el botón situado a la derecha del volumen. Elige el dispositivo en «Salida de audio» o «Entrada de audio». El selector muestra el dispositivo predeterminado efectivo. Las aplicaciones configuradas para usar un dispositivo concreto pueden conservar su propia selección. «Ajustes avanzados de audio…» abre pavucontrol.

El mezclador también muestra los controles de volumen por aplicación. La vista comienza plegada y se vuelve a plegar al cerrar el panel; Escape pliega primero el mezclador. El panel se adapta a la altura disponible y permite desplazarse cuando hay varias aplicaciones.

`panels/AudioMixer.qml` usa el módulo nativo `Quickshell.Services.Pipewire`: solo enlaza los flujos de reproducción mientras el mezclador está visible. Cada aplicación ocupa una fila, con icono, porcentaje, deslizador de 0–100% y silencio. Las conexiones de una misma aplicación se controlan juntas, incluidas las de reproducción pausada que la aplicación conserva en la sesión. Los flujos desaparecen al cerrarlos y los cambios externos de volumen se reflejan en los controles. El volumen general y los micrófonos conservan sus controles independientes.

`services/AudioMixerLogic.js` agrupa y valida los destinos. El modelo conserva cada deslizador al cambiar otras conexiones para evitar perder un arrastre. No se guardan nombres de aplicaciones ni niveles en disco. El módulo PipeWire ya forma parte de las dependencias existentes de Quickshell; no se requieren paquetes nuevos.

Los navegadores reconocidos (Zen, Firefox, Chromium/Chrome, Brave, Edge, Opera, Vivaldi y derivados) muestran una flecha en su fila. Al desplegarla aparecen los flujos de audio individuales con el título que publica el navegador, cada uno con volumen y silencio independientes; el control de la aplicación sigue actuando sobre todos sus flujos. Se conservan por identidad de PipeWire, incluso cuando cambia el título o dos pestañas tienen el mismo nombre. Cerrar el mezclador vuelve a plegar las pestañas.

PipeWire no ofrece un inventario de pestañas: solo se muestran las que mantienen un flujo de reproducción. Si un navegador mezcla varias pestañas en un solo flujo, el sistema no puede separarlas; una pestaña con varios flujos puede aparecer más de una vez. Si no publica un título, se muestra «Audio» y un número. No se instalan extensiones ni se accede al historial del navegador.

## Brillo de cada pantalla

El control «Brillo» de los ajustes rápidos y la rueda sobre el sol de la barra cambian la **luz real de la pantalla en la que están**; las teclas de brillo, siempre la del portátil. En Ajustes → Pantalla hay un control por cada pantalla.

- **Portátil:** `~/.scripts/utils/brightness` (`up`, `down`, `get`, `set N`), mediante logind y sin permisos especiales. No baja del 5 %.
- **Monitor externo:** `~/.scripts/utils/externalBrightness` (`get`, `set NOMBRE N`), por el cable de vídeo (DDC/CI). Necesita `ddcutil` y pertenecer al grupo `i2c`, y tarda algo más en responder.
- **Monitor sin DDC/CI:** el control oscurece la imagen con hyprsunset, y eso afecta a todas las pantallas.

`services/BrightnessState.qml` es la única instancia para todas las barras. Lee los niveles al empezar, al conectar una pantalla y al abrir los ajustes rápidos o la página Pantalla, sin consultas periódicas: un cambio hecho con los botones del monitor se ve al volver a abrirlos. Las escrituras van de una en una y de cada pantalla solo espera el último valor. Se consulta con `qs ipc call light status` y se cambia con `qs ipc call light change HDMI-A-1 60`.

### Oscurecer la imagen y luz nocturna

«Oscurecer la imagen», en Ajustes → Pantalla, es el gamma global de **hyprsunset**: de 10 a 100 %, en todas las pantallas a la vez y sin cambiar su luz. Sirve para bajar más de lo que permite el brillo y se suma a él. Conserva la temperatura de color y el estado del filtro de luz azul.

`services/SunsetState.qml` es también una sola instancia. Sus peticiones se serializan con los toggles y ajustes relativos; los cambios absolutos consecutivos pendientes se agrupan conservando el último valor. `scripts/sunset-control.py brightness --percent N` inicia hyprsunset si hace falta, conserva la preferencia del filtro y usa la misma exclusión mutua que las otras acciones. Las lecturas de estado no inician el daemon. Se puede consultar con `qs ipc call sunset status` y ajustar con `qs ipc call sunset brightness 80`. Referencia: [control de gamma de hyprsunset](https://wiki.hypr.land/hypr-ecosystem/user/hyprsunset/).

## Selectores de scripts con Quickshell

`scripts/menu-client.py` reemplaza los menús de listas y consultas de texto de los atajos: recibe líneas por stdin, abre un `ScriptMenu` en el monitor enfocado y devuelve la elección por stdout (código 0), o nada al cancelar (código 1). `--input` permite escribir texto libre, `-p` define el título y `--relative-to` conserva rutas absolutas con etiquetas relativas; `--images` añade miniaturas locales y `--index` devuelve el índice original de la línea. Ejemplo: `printf 'Primero\nSegundo\n' | ~/.config/quickshell/scripts/menu-client.py -p Elegir`.

`services/MenuState.qml` comparte la petición entre monitores y devuelve la respuesta sin ejecutar acciones: los scripts conservan sus comandos. Las peticiones/respuestas privadas viven temporalmente en `$XDG_RUNTIME_DIR/quickshell-menus`, fuera del repo, y se eliminan al terminar. Un nuevo menú cancela el anterior; Escape, clic fuera, cambiar de panel o perder la petición al reiniciar Quickshell también permiten terminar el cliente. El panel usa la misma animación y liberación inmediata del teclado que el buscador. No requiere paquetes nuevos ni inicia una segunda instancia de Quickshell.

### Atajos migrados desde rofi

Los selectores de `config/keybind.lua` usan `dots/.scripts/quickshell/`. La búsqueda web se concentra en un solo atajo:

| Atajo | Selector de Quickshell |
| --- | --- |
| Super + I | Sesiones de Herdr |
| Super + S | Búsqueda web unificada y selección de motor |
| Super + B | Marcadores personales |
| Super + Shift + O | Archivos de configuración |
| Super + Alt + P | Carpetas/lugares |
| Super + Ctrl + P | Fondos con miniaturas |

Los archivos originales bajo `.scripts/rofi/` redirigen a estos scripts para conservar otros enlaces existentes; ya no ejecutan rofi. El selector de marcadores devuelve el índice original para distinguir etiquetas repetidas, pasa URL/rutas como argumentos literales y respeta el comando de apertura. Las carpetas conservan su ruta absoluta y los fondos admiten espacios en los nombres. Los datos personales de marcadores y preferencias se leen de sus ubicaciones existentes, sin copiarlos al repo.

`tv-lovely`, `tv-rg`, `zen_tabs.sh` y `tabs_prompt_automation.sh` permanecen como estaban: estar bajo `~/Home/Scripts/Rofi/` no implica que usen rofi (usan Television/terminal y automatización del navegador). Smile también conserva su atajo. No se añaden dependencias: Python 3, Quickshell y las aplicaciones que ejecutaban estos atajos ya forman parte del entorno.

### Portapapeles fijado

En el buscador, **Ctrl+P** o el botón de la chincheta a la derecha de cada elemento fija o quita ese elemento del portapapeles (texto o imagen) sin cerrar la ventana; la chincheta queda rellena mientras está fijado. **Alt+P** o el botón «Solo fijados» junto a la ayuda alterna entre todo el portapapeles y solo los fijados, conservando lo escrito; **SUPER+SHIFT+V** abre el buscador directamente en Fijados (también hay un chip). Se usa el campo `pinned` del propio historial de clipse (`~/.config/clipse/clipboard_history.json`), así que clipse y clipse-gui ven los mismos fijados y clipse no los borra al recortar el historial. `universal_sources.py` vuelve a leer el archivo justo antes de escribir y lo reemplaza de forma atómica, con el mismo formato compacto; los elementos se identifican por fecha y contenido, no por su posición, para que una copia nueva no cambie cuál se fija.

### Búsqueda web unificada

**Super + S** abre el selector. Cada motor vuelve a mostrar su código (`[g] Google`, `[rd] Reddit`, `[gteng] Google Translate (en)`, etc.). Escribir un código o un nombre parecido selecciona automáticamente la mejor coincidencia; Enter la activa para escribir la consulta. Los códigos exactos tienen prioridad sobre los prefijos y nombres parciales. Si hay coincidencias de motores, no se antepone una fila de búsqueda con el predeterminado.

Un código o nombre completo seguido de espacio activa directamente ese motor: `rd ` permite escribir una consulta para Reddit; también se reconoce `rd consulta`, `reddit consulta` y texto pegado. Solo se retira el prefijo reconocido, conservando la consulta. Una vez elegido un motor, las palabras de la consulta no lo cambian. Las frases sin un prefijo reconocido ni coincidencias de motores mantienen la búsqueda con el predeterminado, confirmada por la fila «Buscar con…». La flecha junto al campo permite volver a elegir motor.

El botón **Predeterminado: …** abre la elección del motor habitual dentro de la misma interfaz. La selección se guarda en `state/appearance.json` (`webSearchEngine`), se comparte entre monitores y se conserva al reiniciar Quickshell; Google es el valor inicial. Elegir un motor solo para una consulta no cambia esa preferencia. El panel conserva la consulta al entrar y salir del ajuste. No guarda consultas ni historial. Los antiguos atajos Super + Shift + S, Super + Y, Super + U y Super + Shift + U quedan libres.

`assets/WebSearchEngines.json` es el catálogo único de nombres y URL. `panels/WebSearchContent.qml` presenta el modo web del selector; `services/WebSearchLogic.js` resuelve el motor elegido o predeterminado y valida respuestas. `scripts/web-search.py` verifica el identificador y codifica el texto antes de abrir la URL con `xdg-open`, sin interpretar comandos. Los scripts antiguos que pasan un motor explícito siguen siendo compatibles.

### Buscador universal

Super + Espacio reúne aplicaciones, archivos/contenido/etiquetas, ventanas,
acciones del menú activo, Clipse, Herdr, marcadores, configuraciones, fondos y
buscadores web, además de cálculos y respuestas rápidas. Consulta
[la guía de búsqueda universal](docs/UNIVERSAL_SEARCH.md) para modos, filtros,
preview, teclado, fuentes y límites de indexación.

### Resumen del sistema e indicadores

En **Ajustes → Personalización → Barra superior → Indicadores del sistema**,
elige **Barra compacta** para reunir CPU, RAM y disco en el icono de gráfica.
También puedes cambiar el estilo con clic derecho sobre el icono o sobre
cualquiera de los indicadores separados.

Pasa el cursor por la gráfica para ver los porcentajes. Un clic sobre un
indicador abre **su propio panel**, sin datos de los demás (el icono de gráfica
de la barra compacta abre el de CPU):

- **CPU**: uso actual, historial de dos minutos, frecuencia, temperatura, carga
  media, tiempo activo, uso por hilo y los procesos que más CPU consumen.
- **RAM**: memoria usada y disponible, historial, libre, caché, búferes,
  intercambio (swap) y los procesos que más memoria ocupan.
- **Disco**: el espacio libre en GiB del volumen que muestra la barra, y una
  tarjeta por cada volumen montado con espacio libre, usado y total.
- **Red**: descarga y subida actuales, historial, interfaz, velocidad del
  enlace y total recibido y enviado desde el arranque.

El icono ocupa la posición del primer indicador configurado en cada monitor.
Al desbloquear la barra para reordenarla, aparecen los tres módulos según sus
ajustes de visibilidad. Puedes volver a **Nombre y porcentaje** o **Anillos e
iconos** en cualquier momento. El estilo se conserva en
`state/appearance.json`. El indicador de presentación aparece al activar ese
modo. Si lo fijaste manualmente a la barra, también aparece en reposo.

**Velocidad de red** muestra la descarga (↓) y la subida (↑) junto a los
indicadores, también con Barra compacta. Pulsa el control para abrir el panel **Red**. La gráfica muestra los últimos dos minutos de
ambas direcciones. El muestreador compartido lee los contadores de la interfaz
de salida cada dos segundos. Esto mide el tráfico que circula por la interfaz,
incluido el de la red local, sin iniciar una prueba de velocidad.

Los paneles usan las superficies suaves, los controles de contorno tenue y el
espaciado del buscador universal, y toman todos sus colores de la paleta activa
(también en los estilos i3, Deepin y Kali). Los detalles se recorren con scroll.
El historial guarda hasta 60 muestras cada 2 segundos (2 minutos), solo en
memoria y usando el servicio compartido `DesktopState`; las lecturas ausentes se
dibujan como huecos. Los demás datos los lee `scripts/metric-details.py` solo
mientras el panel está abierto (cada 2 s; el disco cada 5 s) y se conservan
entre aperturas. El disco muestra **capacidad**, no actividad de lectura y
escritura. El panel de batería conserva sus datos con el mismo estilo. No
requiere paquetes adicionales.

### Calendario

El calendario comparte el estilo del buscador universal: superficie sin borde,
esquinas de 20 px, pestañas tipo chip y selección suave de fechas. Conserva las
vistas Año/Mes/Semana/Día, la navegación y el botón Hoy. La vista anual agrupa
los meses en tarjetas con scroll; los encabezados de los días siguen el idioma
de la interfaz. Sigue siendo un navegador de fechas sin calendarios conectados.

### Paneles y menús compartidos

Actualizaciones, temas, atajos, selectores y Snap Assist siguen el mismo material
del buscador. Los paneles usan esquinas de 20 px; los menús contextuales mantienen
listas compactas con esquinas de 12 px, marcas de selección y hover neutro.
Los botones reservan el contorno para el foco de teclado. Actualizaciones muestra
Arch y AUR en dos columnas con su propio scroll; energía conserva la confirmación con
un segundo clic, y el selector de layouts conserva sus acciones y cierre por hover.

### Aplicaciones y dock

El icono **Aplicaciones** del dock abre el buscador universal en modo **Apps**
en ese mismo monitor. Si ya está abierto en otra categoría, cambia a Apps;
si ya muestra Apps, vuelve a cerrarlo. `qs ipc call launcher launchpad`
conserva el mismo comportamiento en el monitor activo. La cuadrícula a pantalla
completa se ha retirado; se usa la búsqueda, navegación, animación y menú de
fijadas del buscador universal. Super+Espacio sigue abriendo el modo Todo.
Las fijadas y su orden se conservan.

El dock usa ahora el material
de los paneles, sin borde, esquinas de 24 px, ampliación suave al pasar el cursor y una pequeña marca
alargada en la aplicación activa. Las capturas minimizadas conservan sus IDs,
sus destinos de animación y sus metadatos de restauración.

Al iniciar una aplicación directamente desde el dock, su icono hace
dos saltos decrecientes (700 ms) en el monitor de origen. El dock se muestra para
que la animación sea visible; los iconos recientes se incorporan antes del salto.
La animación mueve solo el dibujo, manteniendo estables el clic, el arrastre y los
destinos de restauración. Abrir varias veces rápidamente el mismo programa no
reinicia el salto a mitad; fullscreen y arrastre lo cancelan al instante. Pasar
el cursor amplía los iconos sin dibujar una tarjeta rectangular detrás.

### Tarjetas de notificación compactas

Las tarjetas muestran el icono de la aplicación a la izquierda (40 px) y la
antigüedad a la derecha: ahora, minutos, horas o días, en español o inglés.
Se reutiliza el timestamp del historial y un reloj compartido lo actualiza cada
30 segundos. Los avisos temporales usan su llegada en memoria; no se añaden al
historial. Los iconos enviados por libnotify como `image-path` se reconocen como
iconos, conservando las imágenes adjuntas reales a la derecha.

El cuerpo se limita a dos líneas en reposo y se puede desplegar al pulsar la
tarjeta; un grupo contraído sigue teniendo un único objetivo para abrir su lista.
Las acciones, cerrar uno y borrar el grupo mantienen controles independientes.
Los grupos muestran capas inferiores y un contador; los avisos flotantes se
solapan 6 px sin cubrir sus controles. Las superficies son más transparentes.
El desenfoque nativo de Hyprland usa tamaño 4 y tres pasadas (era 7 y 4: borraba todo el detalle
del wallpaper); su intensidad es compartida por las superficies con blur. Se conservan `ignore_alpha = 0.2`, la
máscara transparente y los ajustes de repintado que evitan rastros de menús.

### Fecha, notificaciones y calendario

Clic izquierdo en la fecha abre un único panel junto al borde derecho:
notificaciones arriba y calendario fijo abajo. La campana ya no aparece en la
barra; No molestar y Borrar todo siguen en el panel, y el ajuste de notificaciones
se conserva en Quicksettings. Abrir el panel oculta los avisos temporales visibles.
`CalendarContent` comparte la navegación existente y adapta su altura a 356 px en
pantallas pequeñas o 452 px en las mayores. La lista conserva su propio scroll;
ampliar un grupo no desplaza el calendario. Escape o clic fuera cierran el panel.

Por defecto la fecha incluye el nombre abreviado del día, día/mes y hora de
12 horas con AM/PM en todos los monitores. Su clic derecho activa los segundos y
las 24 horas, y **Más opciones del reloj…** abre Ajustes → Sistema → Fecha y hora.
Allí el día de la semana, la fecha y la hora son una lista cada uno, con un ejemplo
de cada formato y «No mostrar» (`choices` en `core/ClockFormat.js`); aparte están el
año, los segundos y el orden. Siempre queda al menos un componente visible, y
«Restablecer» vuelve a los valores por defecto. Las opciones se guardan en
`state/appearance.json`, preservando las demás preferencias y el idioma. Los
segundos activan el reloj por segundo solo mientras también se muestra la hora.

Las imágenes de la vista previa del buscador (incluido el portapapeles) admiten
zoom con la rueda sobre la imagen (arriba amplía, abajo reduce, incluso con
desplazamiento natural) y los botones −/+. El porcentaje corresponde
al tamaño ajustado al panel (100%); se amplía hasta 800%. Arrastra la imagen
ampliada para recorrerla y pulsa **Ajustar** para verla entera. Cambiar de imagen,
cerrar la vista o redimensionarla restablece el ajuste. Se mantiene la resolución
original de la imagen, sujeta al límite de memoria del decodificador de Qt.


### Ventana de Ajustes

Clic derecho en un espacio libre de la barra → **Ajustes…**, o:

```bash
qs ipc -p ~/.config/quickshell call settings open desktop
```

La ventana sigue la organización de Deepin: cinco secciones en la columna
lateral, y en cada una una lista de páginas (icono, título, resumen y ›). Arriba
aparece la ruta «Sección / Página»; la flecha ‹, Escape o un clic en la sección
vuelven atrás. El buscador lateral encuentra cualquier página por su nombre o por
palabras como «desenfoque», «resolución» o «zurdo».

| Sección | Páginas |
| --- | --- |
| Sistema | Pantalla (resolución, frecuencia, escala, rotación, luz nocturna) · Idioma · Fecha y hora (formato del reloj de la barra) · Acerca de este equipo |
| Personalización | Tema del escritorio · Colores · Barra superior · Controles · Escritorio · Dock |
| Ventanas | Efectos (esquinas, bordes, huecos, opacidad, desenfoque, sombras, animaciones) · Distribución (layout, columnas, imantado, foco) |
| Dispositivos | Teclado (distribución, repetición) · Ratón y panel táctil |
| Buscador | Fuentes del buscador universal, motor web, reindexar archivos |

Cualquier página se abre por IPC con su ruta: `settings open settings:windows/effects`,
`settings open settings:system/display`, etc. Siguen funcionando `desktop`,
`desktop-bar`, `desktop-widget` y `desktop-controls`.

**Colores** está integrada en la ventana (ya no cierra Ajustes para abrir
Ajustes rápidos): cada paleta se dibuja con sus propios colores, y debajo se
configuran el cambio automático y las paletas de día y de noche.

**Ventanas, Dispositivos y Pantalla** cambian Hyprland al momento con
`hyprctl eval`. Las opciones disponibles, sus rangos y sus textos están en
`config/hypr-options.json`; añadir una opción ahí y su clave en una página de
`panels/DesktopPersonalization.qml` basta para que aparezca. Los cambios se
guardan en `state/hyprland.json` y `~/.config/hypr/config/user_settings.lua` los
vuelve a aplicar al iniciar Hyprland, después de los valores de `hyprland.lua`.
Ese archivo se lee como datos: solo se aplican opciones del esquema, con su tipo
y rango. El botón ↺ de cada fila vuelve al valor de `hyprland.lua`. Los valores
mostrados salen de `hyprctl getoption` (`scripts/hypr_settings.py`).

Un cambio de pantalla se aplica y muestra «¿Mantener esta configuración?»; si no
se confirma en 15 s, vuelve al modo anterior. Lo confirmado se guarda por
monitor en `state/hyprland.json` y `config/monitor.lua` lo usa al iniciar.

La ventana recuerda el tamaño con el que se cerró (`state/settings-window.json`)
y lo comparte entre monitores.

### Estilos globales del escritorio

La página **Barra superior** (`settings open desktop-bar`) lista los valores
por defecto de una instalación nueva: apariencia, logo de Arch, nombre del
espacio, indicadores, actualizaciones y orden. Al final enlaza con **Controles**,
**Fecha y hora** y **Dónde está cada control** (en la barra, en Ajustes rápidos, en
ambos u oculto). Cada opción distinta de la predeterminada muestra el valor actual
(«Ahora: …») y el interruptor **Solo cambios** oculta el resto. Cada fila se
edita ahí mismo (lista o interruptor) y el botón ↺ restaura el valor
predeterminado; el orden y los ajustes por monitor solo se restauran. Los
cambios pasan por los mismos setters que los menús de la barra
(`DesktopSettings.applyBarEdit`); cambiar la ubicación de un control conserva
su posición en la barra. Los datos salen
de `core/BarDefaultsReport.js`; si cambias un valor por defecto en
`AppearanceSettings.qml`, actualiza también su función `appearance()`.

La página **Personalización → Tema del escritorio** muestra las tarjetas con vista previa: **Skyline** (barra superior y dock), **Groundwork** (barra de tareas) y
**Deepin / UOS** (aplicaciones centradas y paneles propios). Seleccionar
una tarjeta aplica el estilo; también se puede elegir con Tab y Espacio. Es una base para desarrollar otra composición, no una copia terminada
de Windows. El estilo inferior incorpora las aplicaciones fijadas y las ventanas
abiertas/minimizadas a su barra de tareas y oculta el dock separado. Los tres estilos
comparten Snap, paleta clara/oscura, servicios, preferencias y edición/transferencia
de controles; al cambiar se termina el arrastre activo y se conservan ubicaciones,
formas, orden y aplicaciones fijadas. Los menús se abren desde el borde correcto.

`config/desktop-styles.json` contiene los tamaños, radios y opacidad de cada base.
`core/DesktopStyles.js` valida los valores y aporta defaults seguros; `DesktopStyle`
selecciona el perfil sin ejecutar aplicaciones externas ni cambiar el tema de color.
`Appearance` publica sus tokens. La elección personal se guarda únicamente en
`state/appearance.json`, no en el archivo versionado. El perfil inicial sigue siendo
el actual. Las reglas de las ventanas de Hyprland y sus esquinas no se modifican
al alternar estilos; los nuevos radios corresponden a las superficies de Quickshell.
Los controles no se duplican en un segundo backend. `BottomTasks.qml` es la primera
composición de tareas y puede ampliarse sin cambiar DockState ni su lógica de foco.

También se puede elegir `settings style current`, `settings style bottom` o
`settings style deepin` por IPC;
`settings close` cierra las ventanas de ajustes. Estas opciones pertenecen a
Quickshell, no al script que alterna Waybar/Rofi/SwayNC.


La ventana de Ajustes es una **FloatingWindow** normal (título estable
`Quickshell Settings`, app-id `org.quickshell`), no una capa de pantalla completa.
Se mueve arrastrando su cabecera y se redimensiona desde sus cuatro bordes u ocho
zonas contando las esquinas. Usa las operaciones nativas `startSystemMove` y
`startSystemResize`, con un mínimo de 680 × 460 y tamaño inicial de 940 × 680
(después, el último con el que se cerró).
La página adapta las tarjetas y desplaza el contenido si falta altura. Escape o
el botón de cerrar ocultan solo Ajustes; Quickshell sigue funcionando. Hyprland
la centra como utilidad flotante y la excluye del reparto automático, incluso en
workspaces con layout nativo. Hyprbar se oculta únicamente en esta ventana, que
ya tiene cabecera y cierre propios. El resto de paneles conserva su tipo original.


El tercer estilo **Deepin / UOS**, disponible en Personalización, comparte todas
las paletas claras/oscuras y los servicios existentes. Tiene una barra inferior
de 52 px, aplicaciones fijadas centradas, indicadores de ejecución, menús de
abrir/fijar/quitar/cerrar, reloj de dos líneas y bandeja contraíble (la flecha
solo pliega los iconos de la bandeja). A la izquierda quedan la búsqueda y la
vista multitarea; se conserva la composición por monitor. El botón de
aplicaciones es el primero del grupo central y usa el icono `deepin-launcher`
del tema Nirvana (o el glifo `apps` si no está instalado). Abre una lista y cuadrícula de aplicaciones frecuentes,
con búsqueda, carpetas personales, energía y acceso al buscador universal.
`qs ipc call launcher start` abre este menú en Deepin y el buscador en los otros
estilos. Los atajos y modos del buscador universal siguen disponibles.

Los paneles Deepin usan gradientes de la paleta activa, radios menores, selección
con acento sólido y controles rectangulares con sliders neutros. El calendario
abre un panel horizontal con fecha grande; su botón permite volver a la vista
completa de notificaciones/calendario. Ajustes rápidos conserva los controles y
su edición, y añade accesos a captura, grabación de pantalla, portapapeles
y monitor del sistema.
No cambia el wallpaper, los temas de aplicaciones externas, ni las preferencias
de los otros estilos. No requiere paquetes adicionales.

Los detalles de Deepin se integran en la superficie de Ajustes rápidos y conservan
su altura, con listas desplazables cuando hace falta. `settings open wifi` y
`settings open audio` permiten abrir directamente las vistas de red y mezclador.


### Kali Linux

Ajustes → Personalización incluye un cuarto escritorio, **Kali Linux**. Conserva
los servicios, controles movibles, composiciones por monitor y Snap existentes,
con una barra superior compacta de 32 px, controles rectangulares, superficies
casi opacas y esquinas de 6 px. Los menús de clic derecho, tooltips, notificaciones,
buscador universal y selectores derivados comparten sus radios discretos.
Las ventanas en mosaico conservan las esquinas cuadradas.

Al seleccionarlo se aplica `kali-dark` o `kali-light` según la apariencia vigente.
En la misma página, **Colores de Kali** permite elegir **Originales de Kali** o
**Paleta compartida**. Al volver a otro escritorio o a la paleta compartida se
restauran los colores y el horario previos. Elegir otra paleta manualmente marca
el origen como compartido; los presets Kali siguen disponibles en Colores y en
su panel rápido. Los adaptadores existentes propagan la paleta a terminales
y aplicaciones compatibles; no hay paquetes adicionales que instalar.

Las preferencias siguen en el estado privado ignorado por Git. Las paletas son
`theme/palettes/kali-{dark,light}.json`; los colores base se inspiran en
[kali-themes oficial](https://gitlab.com/kalilinux/packages/kali-themes/-/tree/kali/master/share/themes),
con azul `#2777ff` y fondo oscuro `#23252e`. Se recrea su presentación en Quickshell,
sin instalar XFCE ni sustituir aplicaciones. No se cambia el wallpaper.


Kali utiliza [Flat Remix](https://github.com/daniruiz/flat-remix), variantes
`Flat-Remix-Blue-Dark` y `Flat-Remix-Blue-Light`. `install.sh` ejecuta
`bash ~/.config/hypr/theme/install-flat-remix`; también se puede ejecutar por
separado. Solo requiere Git, coreutils y `gtk-update-icon-cache` de gtk3 y no usa
sudo. Instala los recursos en `$XDG_DATA_HOME/icons` y deja la descarga fuera del
repositorio. El gestor de temas elige la variante según el modo claro/oscuro,
publica un índice privado para Quickshell y selecciona los iconos GTK/KDE.
Al salir de Kali restaura el tema de iconos previo. Los iconos sin equivalente
conservan la imagen de la aplicación o el fallback del sistema.

Los tres botones superiores de Ajustes rápidos permiten editar/terminar edición,
añadir controles y cerrar; cada uno muestra su tooltip. Sustituyen al antiguo
botón inferior «Editar controles…».

## Selector de aplicaciones (Alt+Tab)

Mantén Alt y pulsa Tab para recorrer aplicaciones por uso reciente; Shift+Tab
retrocede. Al soltar Alt se activa su ventana visible más reciente. Las apps
con ventanas minimizadas siguen apareciendo (indicador −); si todas están
minimizadas, permanecen en el dock hasta pedir restauración.

Pulsa Super mientras mantienes abierto el selector y después suelta Alt para
restaurar una ventana minimizada de la aplicación elegida. ↑/↓ o j/k muestra
y recorre sus ventanas; al elegir una minimizada se arma su restauración. Enter confirma,
Escape cancela y un clic selecciona/restaura. Se conserva el espacio original
usando el mismo mecanismo del dock, con comprobación de dirección y PID.
Super+Tab mantiene el selector de ventanas/espacios existente.

La sesión Alt tiene un identificador: una liberación rápida recibida antes de
la apertura IPC también confirma correctamente. La lista se fija durante cada
sesión para que cambios de foco no alteren el orden bajo el cursor.

## Ventanas de la misma aplicación

Ctrl+Alt+Tab abre un selector restringido a la aplicación activa. Mantén
Ctrl+Alt y pulsa Tab para avanzar; Ctrl+Alt+Shift+Tab retrocede. Cada tarjeta representa
una ventana con su título. j/k o ↓/↑ también recorre las tarjetas. Al soltar Alt se activa la elegida. Super antes de
soltar Alt restaura una minimizada; Escape cancela. Se incluyen las ventanas
de esa aplicación en otros espacios y las guardadas en el dock.

Este modo comparte las comprobaciones y restauración del selector Alt+Tab,
que sigue recorriendo aplicaciones completas.
