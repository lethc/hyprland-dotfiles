# Menú global de aplicaciones

El menú se muestra a la derecha de los iconos de aplicaciones del workspace, en la pantalla enfocada. Sigue a la ventana activa, usa la paleta global y desaparece cuando la aplicación no exporta un menú compatible. «…» permite acceder a todas las categorías cuando no caben antes de los indicadores y el reloj. Un primer clic en una categoría o en «…» inicia la interacción; mientras el desplegable siga abierto, pasar el cursor por otra categoría habilitada cambia directamente a ese menú, incluido el desbordamiento. Un clic fuera, Escape, elegir una acción, pulsar de nuevo la categoría abierta o cambiar de aplicación termina la interacción: después vuelve a ser necesario un clic. Pasar por una categoría deshabilitada o una acción directa no la ejecuta. Dentro del menú, las opciones con submenús se abren al mantener el cursor encima durante 180 ms. Cada nivel aparece en una columna lateral y conserva visibles sus antecesores; las acciones finales requieren un clic. Los submenús conservan casillas, estados deshabilitados, separadores y atajos anunciados por la aplicación. Cerca del borde derecho la cascada crece hacia la izquierda; si una cadena muy profunda supera el ancho de pantalla, permite desplazamiento horizontal.

Cuando no hay ninguna ventana enfocada, `DesktopMenuModel.qml` proporciona un menú local: **Escritorio, Archivo, Editar, Ver, Ir, Ventana y Ayuda**. Abre Dolphin en las carpetas XDG (incluida `trash:/`), el launcher, el portapapeles, los ajustes, el selector de ventanas y las ayudas oficiales. «Acerca de este equipo» abre el resumen del sistema. Las acciones que necesitan una selección o ventana están deshabilitadas. Este menú no aparece sobre una aplicación que carezca de exportador; se cierra al cambiar el foco o el workspace. No añade otro registrador D-Bus.

## Componentes

- `services/GlobalMenuState.qml`: una instancia para todo el escritorio. Sigue el foco de Hyprland y mantiene el proceso puente mediante JSON por stdin/stdout.
- `scripts/global-menu.py`: registrador `com.canonical.AppMenu.Registrar`, descubrimiento por PID y cliente de `com.canonical.dbusmenu`, con adaptador para `org.gtk.Menus`/`org.gtk.Actions`. Se ejecuta y se detiene con Quickshell; no requiere otro servicio de inicio.
- `modules/bar/GlobalMenuBar.qml`: categorías y desbordamiento junto a Taskbar.
- `modules/bar/GlobalMenuPopup.qml`: controla la cadena de submenús y sus eventos de apertura/cierre en una única ventana emergente. Usa `grabFocus: false` y un `HyprlandFocusGrab` compartido con la barra; así ambas superficies reciben el ratón. La captura se activa con `Qt.callLater`, una vez creada la superficie del popup. El observador pasivo de la barra cierra el menú al pulsar otro módulo sin consumir su clic.
- `modules/bar/GlobalMenuColumn.qml`: representa cada nivel, su desplazamiento vertical y la selección mediante hover. La ventana única permite abrir niveles sin pedir un nuevo grab de Wayland al pasar el cursor.

El puente usa Python y `python-gobject`/Gio, ya disponibles en este sistema. La integración Qt/KDE instalada exporta QMenuBar cuando detecta el registrador. El puente no cambia `GTK_MODULES`, `QT_QPA_PLATFORMTHEME`, el backend Wayland ni las preferencias de los navegadores. Si otra sesión ya posee el registrador, el puente no la sustituye y puede consumir sus registros.

La superficie nativa conserva el ancho de la barra y una altura fija durante toda la interacción. Solo se desplaza la cascada QML dentro de ella; `mask: Region { item: cascade }` limita el área que recibe clics. No vincules de nuevo el tamaño o el ancla de la ventana nativa al contenido: el reposicionamiento asíncrono de Wayland puede mostrar parte del buffer anterior al cambiar de categoría. La zona transparente no debe interceptar clics ni difuminarse.

El cierre no desvanece la captura del popup: `config/animation.lua` de Hyprland desactiva únicamente `fadePopupsOut`. En Hyprland 0.56.2, `no_anim` de las capas no se aplica a esa rama; la captura de cierre vuelve a aplicar blur y puede mostrar un rectángulo del wallpaper sobre la aplicación. Este ajuste hace inmediato el cierre de todos los popups nativos, conservando sus animaciones de entrada y las de ventanas y workspaces.

## Material de la cascada

Las columnas de la cascada usan `Appearance.cascadePanel`: en Skyline son más transparentes que un panel (0,56 de opacidad en oscuro y 0,64 en claro, frente a 0,78 y 0,82) y dejan ver el fondo desenfocado; los demás estilos conservan el material de su panel. No bajes de 0,5: la regla de capa de la barra en `config/layer_rule.lua` (`ignore_alpha = 0.5`) deja de aplicar blur a sus popups por debajo de ese valor y el texto perdería contraste.

## Compatibilidad y límites

Funciona con menús reales exportados mediante DBusMenu, incluida la integración Qt/KDE comprobada en esta sesión Wayland. Algunas aplicaciones necesitan abrirse de nuevo para anunciar su menú cuando aparece el registrador. La compatibilidad de GTK, navegadores y Electron depende de que su compilación exporte una barra de menús; sus menús de hamburguesa no se convierten automáticamente en menús globales. Los menús de bandeja no se usan como sustitutos.

Hyprland no proporciona aquí la asociación de superficie con menú de KWin. El puente identifica las conexiones del proceso enfocado y busca sus menús registrados o las rutas de menubar de Qt. Si ese proceso ofrece varios menús de ventana distintos, se oculta y devuelve un diagnóstico: no se elige arbitrariamente el menú de otra ventana. Este límite afecta especialmente a aplicaciones con múltiples ventanas en un único proceso.

Los cambios de foco descartan la selección y los menús antiguos. Antes de ejecutar una acción se comprueban de nuevo la dirección y el PID de la ventana activa en Hyprland. Las actualizaciones de contenido se reciben por señales D-Bus; cuando todavía no hay exportador se repite su búsqueda cada tres segundos. No hay búsqueda global de objetos de otras aplicaciones.

## Diagnóstico

```bash
qs ipc call globalmenu status
python -m unittest discover -s tests -p 'test_global_menu.py'
```

`available: false` con `error` vacío significa que la aplicación enfocada aún no exporta un menú compatible. `registrar: false` indica que otro componente posee el nombre o que el registro todavía está iniciándose.

Referencias: [infraestructura KDE](https://blog.broulik.de/2016/10/global-menus-returning/), [protocolo KDE AppMenu](https://wayland.app/protocols/kde-appmenu), [especificación DBusMenu](https://github.com/AyatanaIndicators/libdbusmenu/blob/master/libdbusmenu-glib/dbus-menu.xml).


## Preparar otra PC con Arch Linux

Copia el repositorio completo a `~/.config/quickshell`. El script de la raíz `setup-global-menu-arch.sh` contiene las dependencias oficiales verificadas en el equipo original, sus versiones de referencia y las instrucciones de sesión. El menú global no requiere paquetes AUR.

```bash
cd ~/.config/quickshell
./setup-global-menu-arch.sh --check
./setup-global-menu-arch.sh --install --configure --with-dolphin --dry-run
./setup-global-menu-arch.sh --install --configure --with-dolphin
```

La instalación usa `sudo pacman -Syu --needed`, con las confirmaciones habituales de pacman. `--configure` genera únicamente `config/global-menu-session.lua`; el script indica cómo cargarlo antes del autostart para aplicar `QT_QPA_PLATFORMTHEME=kde`. No edita automáticamente la configuración de Hyprland ni instala todo el escritorio. El fragmento carga también `config/gtk-global-menu-session.lua` cuando existe. Puede añadirse al repositorio de la otra PC; si ya existe con contenido diferente, se conserva. Tras incorporarlo, vuelve a iniciar sesión y reinicia las aplicaciones que deban exportar menús.


## Aplicaciones GTK

`global_menu_gtk.py` lee GMenu y GAction mediante Gio, incluyendo secciones, submenús dinámicos, acciones con parámetros, casillas/radios y cambios de disponibilidad. Solo consulta conexiones del PID enfocado. Descarta exportaciones vacías de ventanas auxiliares, como las de SWT/DBeaver, mediante una conexión D-Bus privada que no interfiere con el menú activo; conserva el rechazo de varios menús reales o grupos de ventana/documento ambiguos. Conserva la validación de dirección, PID y token antes de ejecutar acciones.

La activación general cubre **GtkMenuBar de GTK 2 y GTK 3**, incluyendo GIMP 3.2.6. Inkscape 1.4.4 conserva su GMenu nativo: el exportador local no lo reemplaza ni duplica las categorías. También se descubren aplicaciones GtkApplication sin nombre D-Bus público, como las instancias independientes de GIMP. Las consultas siguen limitadas a las conexiones del PID enfocado.

```bash
# Otra PC Arch, después de copiar esta configuración:
./setup-global-menu-arch.sh --install --configure --with-gtk
# Con las dependencias de compilación ya instaladas:
./scripts/build-gtk-appmenu.sh
python3 ./scripts/gtk-global-menu.py enable-global
python3 ./scripts/gtk-global-menu.py status
```

El constructor descarga una revisión fija de [appmenu-gtk-module upstream](https://github.com/rilian-la-te/vala-panel-appmenu), aplica `scripts/gtk-appmenu/local-runtime.patch` y compila los módulos GTK 2/3 en `${XDG_DATA_HOME:-~/.local/share}/quickshell/gtk-appmenu-global/`. El manifiesto guarda la revisión y el SHA-256 del parche. El módulo encuentra sus parsers mediante RPATH relativo y carga su propio esquema explícitamente. No modifica `/usr`, `LD_LIBRARY_PATH`, `GSETTINGS_SCHEMA_DIR`, el backend Wayland ni las variables de temas de la sesión.

`enable-global` genera `config/gtk-global-menu-session.lua` y `~/.config/environment.d/80-quickshell-gtk-menu.conf` para activar **GTK3_MODULES**. Esta variable carga solo GTK 3, también cuando se usa `GTK_USE_PORTAL=1`, que anula el ajuste INI en Wayland. El fragmento debe cargarse desde Hyprland antes del autostart; el fragmento principal que genera `setup-global-menu-arch.sh --configure` ya lo incluye. En esta PC lo carga `~/.config/hypr/config/env.lua`.

Además, añade el módulo correspondiente a `~/.config/gtk-3.0/settings.ini` y `~/.gtkrc-2.0`, conservando los otros módulos. Si existe la plantilla `~/.config/hypr/theme/templates/gtk3-settings.ini`, también la actualiza para que los cambios de tema conserven la integración. Se guardan los originales en `state/gtk-global-menu/global.json` y se registran los archivos de sesión generados en `global-environment.json`; se rechaza sobrescribirlos si se modificaron manualmente. Tras configurar otra PC, vuelve a iniciar sesión para que terminales, D-Bus y procesos nuevos hereden `GTK3_MODULES`. En esta PC ya está aplicado al entorno de Hyprland, Quickshell y activación D-Bus/systemd. Es necesario **cerrar y volver a abrir las aplicaciones** para cargar el módulo; las terminales abiertas antes conservan su entorno anterior. Los programas nuevos compatibles lo cargarán automáticamente, sin crear entradas `.desktop` por aplicación.

Se configura `org.appmenu.gtk-module always-show-inner-menu=false`: GTK oculta la barra interna cuando existe el registrador del menú global y la recupera cuando este desaparece. Así se evita mostrar las mismas categorías en Quickshell y dentro de la aplicación. No se ocultan barras de herramientas ni se usa CSS para esconder menús. El puente rechaza menús o grupos de acciones ambiguos para no ejecutar una acción sobre otra ventana. Para retirar la activación general y conservar los demás ajustes (después vuelve a iniciar sesión):

```bash
python3 ./scripts/gtk-global-menu.py disable-global
```

El helper mantiene `launch -- comando`, `enable identificador.desktop` y `disable identificador.desktop` para usos individuales. Estas opciones ya no son necesarias tras `enable-global`. Al actualizar el constructor, un runtime de la misma revisión se sustituye conservando su directorio e inodos anteriores en `gtk-appmenu-global.previous-*`; las aplicaciones abiertas siguen utilizando sus bibliotecas cargadas. Vuelve a abrir las aplicaciones para cargar la corrección. Una revisión upstream diferente se conserva sin sustituir.

Compatibilidad con nwg-look 1.2.1: sus botones de sección usan
`button-release-event` en lugar de `activate`. El exportador reconoce los
elementos directos de una menubar que solo tienen ese manejador y entrega
la señal de soltar el botón. Los submenús, GtkAction y manejadores normales
de activación conservan su comportamiento, sin enviar dos acciones.
`scripts/gtk-appmenu/quickshell-menu-activation.h` forma parte del constructor
y su SHA-256 se registra en el manifiesto del runtime.

Prueba nativa de la compatibilidad y la activación normal en GTK 2/3:

```bash
QUICKSHELL_TEST_GTK_RUNTIME=1 python3 -m unittest discover -s tests -p 'test_gtk_appmenu_activation.py'
```

Esto no convierte cualquier menú de hamburguesa en un menú global. **GTK 4 no carga módulos GTK 2/3**: solo puede aprovecharse una barra GMenu que la propia aplicación exporte. Los Flatpak necesitan el exportador dentro de su runtime y permisos D-Bus específicos; no se alteran sus permisos globalmente. Una aplicación sin barra compatible puede seguir sin menú global.

Validado con GIMP 3.2.6 (categorías y acción real «About»), Inkscape 1.4.4 (menús nativos sin duplicación), nwg-look 1.2.1 (sus siete secciones mediante el puente con comprobación de foco), y menús clásicos GTK 2/3. Las pruebas del puente cubren acciones con parámetros, estado de casillas y aislamiento del proceso enfocado.

Fuentes: [exportador GTK upstream](https://github.com/rilian-la-te/vala-panel-appmenu/tree/master/subprojects/appmenu-gtk-module), [GDBusMenuModel](https://docs.gtk.org/gio/class.DBusMenuModel.html), [GDBusActionGroup](https://docs.gtk.org/gio/class.DBusActionGroup.html).

## Rastros rectangulares al actualizar superficies

En este equipo, el seguimiento parcial de regiones de Hyprland deja fragmentos de menús y wallpaper, también con blur desactivado. La prueba en la sesión confirmó que `debug.damage_tracking = 1`, en `hyprland.lua`, elimina esos restos. Este modo repinta completo el monitor que tiene cambios y sigue omitiendo los monitores sin cambios; conserva `debug.vfr`. Tiene más coste de dibujo durante las actualizaciones que el modo parcial predeterminado (`2`). No usar `0`, que fuerza repintado continuo. La compatibilidad se aplica al menú global, bandeja y paneles de Snap; no cambia la paleta, el blur ni las reglas de ventanas.
