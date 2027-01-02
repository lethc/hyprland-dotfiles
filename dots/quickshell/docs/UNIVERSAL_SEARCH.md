# Búsqueda universal

**Super + Espacio** abre el buscador en el monitor activo. Conserva el tema,
el idioma y la animación del launcher, además de sus aplicaciones fijadas y uso.
El menú de una aplicación (clic derecho) sigue permitiendo fijarla en el launcher
o en el dock.

El panel se centra en el espacio libre entre la barra superior y el dock,
incluso cuando este se oculta automáticamente. Su altura se adapta a cada
monitor: en pantallas pequeñas muestra menos resultados simultáneos y permite
recorrer el resto con scroll o las flechas. La vista previa y las opciones
respetan el mismo límite, sin reducir el tamaño del texto.

## Modos y teclado

| Acción | Teclas |
| --- | --- |
| Todo / Apps / Archivos / Acciones / Portapapeles | Ctrl + 0 / 1 / 2 / 3 / 4 |
| Recorrer resultados | ↑ / ↓, Tab / Shift+Tab |
| Abrir resultado | Enter; doble clic para archivos |
| Vista previa | ↓ para seleccionar, luego Espacio; o Ctrl+Espacio directamente |
| Mostrar en Dolphin | Ctrl+R |
| Mostrar ruta completa | Mantener Ctrl |
| Limitar búsqueda a una carpeta seleccionada | Tab |
| Quitar carpeta o buscador seleccionado | Retroceso con la consulta vacía |
| Copiar resultado de cálculo/conversión | Enter o Ctrl+C sin texto seleccionado |
| Fijar o desfijar una app | Ctrl+P o clic derecho |
| Volver / cerrar | Esc |

Los botones superiores cambian de modo. La flecha y la rueda permiten llegar a
los modos de la derecha. También se puede escribir `@files `, `@apps `, `@web `,
`@herdr `, `@bookmarks `, `@wallpaper `, `@config `, `@places `,
`@emoji `, `@dic `, `@actions ` o `@clipboard ` antes de una consulta.

Los atajos existentes conservan sus teclas y ahora abren estos modos:

| Atajo | Modo |
| --- | --- |
| Super+S | Web |
| Super+I | Herdr |
| Super+B | Marcadores |
| Super+V | Portapapeles |
| Super+Alt+P | Carpetas |
| Super+Shift+O | Configuraciones |
| Super+Ctrl+P | Fondos de pantalla |
| Super+. | Emoji |
| Super+D | Diccionario |

Los scripts de `dots/.scripts/quickshell/` siguen disponibles para llamadas que
necesitan una selección por stdin/stdout; no se rompe ese protocolo.

## Archivos

Busca por nombre, ruta, contenido, extensión o etiquetas de Dolphin
(`user.xdg.tags`). Se pueden combinar filtros:

- `ext:pdf informe`, `.png playa`, `type:images`, `kind:pdf`.
- `#trabajo`, `tag:"en proceso" ext:md`.
- `/Documents` busca carpetas; Enter selecciona una como ámbito de búsqueda.
- Los filtros visuales permiten elegir PDF, documentos, imágenes, vídeo, audio
  y carpetas. Sin consulta, Archivos y Fondos muestran una cuadrícula reciente.
- Cada archivo muestra su contenido cuando es posible: la primera página de un
  PDF, un fotograma de un vídeo, la portada incrustada de una canción y las
  primeras líneas de un Markdown o texto. Se reutilizan las miniaturas de
  `~/.cache/thumbnails` que crean los gestores de archivos (también para
  Office); las demás se generan en segundo plano (`pdftoppm`, `ffmpeg`) y se
  guardan en `~/.cache/quickshell/search/search-thumbs`, recordando también
  los archivos sin vista previa. Sin vista previa, archivos y carpetas usan el
  icono de su tipo del tema **Nirvana** (`scripts/universal_thumbs.py`), sea
  cual sea el tema activo; si Nirvana no lo tiene, queda el glifo de siempre.

La vista previa admite imágenes, texto, primera página de PDF, carpetas,
reproducción de audio y vídeo. Los archivos se abren mediante GIO en su aplicación predeterminada, respetando
la asociación de Markdown con ZenNotes incluso si el contenido es texto plano.
Las configuraciones conservan Kitty + Neovim. Los marcadores
conservan Zen y las sesiones conservan el comando `herdr session attach`.
El portapapeles reutiliza el historial de Clipse: Enter copia el elemento;
la acción «Portapapeles completo» abre Clipse si se necesita su interfaz.

## Emoji

`Super + .` (también la pestaña **Emoji**, el prefijo `@emoji ` o escribir
«emoji » en Todo) abre un selector de emojis con categorías, una cuadrícula y,
debajo, el emoji seleccionado con su nombre, sus palabras clave y el tono de piel.
Sustituye a Smile.

- Escribe para buscar en español o en inglés, sin importar mayúsculas ni tildes
  («corazon», «gato», «risa», «heart»). Varias palabras deben coincidir todas.
- Sin búsqueda se ven las categorías (la pestaña con el reloj son los
  **recientes**, que se guardan en `state/emoji.json`). `Tab` y `Shift+Tab`
  cambian de categoría; con una búsqueda recorren los resultados.
- Flechas, `Re Pág` y `Av Pág` mueven la selección; pasar el ratón también.
- `Enter` o un clic escribe el emoji en la ventana que tenía el foco y lo copia.
  Escribir requiere `wtype`; sin él solo se copia, y se pega con Ctrl+V.
  `Ctrl+Enter` o `Ctrl`+clic lo copia y deja abierto el selector para elegir más.
- `Alt+1`…`Alt+5` eligen un tono de piel, de claro a oscuro, y `Alt+0` vuelve
  al predeterminado. También se puede pulsar la mano de la esquina. Solo cambia
  los emojis que tienen tonos y la elección se conserva.

La lista está incluida en `assets/emoji.json` (1874 emojis con palabras clave en
español e inglés), así que no depende de ningún paquete. Se regenera con
`scripts/build-emoji-data.py`, que lee los datos de emojibase que ya trae Smile
(MIT; las palabras clave son anotaciones CLDR de Unicode). `scripts/emoji-insert.py`
copia y escribe el emoji.

## Diccionario

`Super + D` (también la pestaña **Diccionario** o el prefijo `@dic `) abre un
modo en el que basta escribir la palabra, sin `significado` ni `meaning`. La busca
a la vez en español y en inglés y muestra todas sus acepciones por categoría.

- Se ve primero el español (o el inglés con la interfaz en inglés) si la palabra
  está en los dos, salvo que ahí solo sea una forma de otra y en el otro idioma
  tenga significado propio. `Ctrl + S` o los botones **Español** e **Inglés** cambian.
- `↑` y `↓` eligen una acepción; `Enter` la copia y cierra. Un clic o `Ctrl + C`
  la copian sin cerrar.
- `significado casa` o `house meaning` también valen aquí y fijan el idioma.
- Necesita **Respuestas en línea** (Ajustes → Buscador); si está desactivada, el
  panel no consulta nada y ofrece activarla.

## Layout del workspace

La pestaña **Layout** (o `@layout`) lista los mismos layouts que el menú de la
barra (Flotante, Dwindle, Scrolling, Master, Monocle), marca el actual y aplica
el elegido al workspace de ese monitor con Enter o un clic. En **Todo** basta
escribir el nombre del layout («dwindle», «master»…) o «layout» para verlos.

## Traductor

`Super + Shift + Enter` abre el buscador en modo **Traducir** (también la
pestaña «Traducir» o el prefijo `@tr texto`). Se traduce al dejar de escribir.

- Los selectores eligen el idioma de origen (o «Detectar idioma») y el de
  destino; el par se guarda en `state/search.json`.
- `Ctrl + S` o el botón ⇄ intercambia los idiomas (español→inglés pasa a
  inglés→español) y lleva la traducción al campo de texto para traducirla de
  vuelta. Con «Detectar idioma», el idioma detectado pasa a ser el destino.
- Si el texto ya está en el idioma de destino, se traduce en sentido
  contrario: «gato» con el par inglés→español da «cat». Con «Detectar idioma»,
  una palabra mal detectada se prueba primero como español (o inglés si el
  destino es español): «gato» detectado como inglés da «cat». El panel lo
  indica («el texto ya estaba en español», «leído como español»).
- `Enter` copia la traducción automáticamente y cierra; `Ctrl + C` la copia
  sin cerrar (si hay texto seleccionado en el campo de búsqueda, copia ese
  texto, como siempre). El panel confirma «Traducción copiada».
- Seleccionar una parte de la traducción con el ratón (arrastrando o con
  doble clic) la copia al soltar el botón; `Ctrl + C` y el botón también
  copian solo esa parte.

Fuentes, en orden (`scripts/universal_translate.py`): Google (dos puntos de
acceso públicos), Microsoft Translator (Bing) y DeepL si hay clave, MyMemory,
Apertium (código abierto; español, inglés, portugués, francés, catalán,
italiano…) y Lingva. Si una fuente tarda más de 1,2 s, la siguiente empieza en
paralelo y gana la primera respuesta; una fuente que falla se salta durante
30 s, y el tiempo crece hasta 10 min si sigue fallando. Ninguna traducción
espera más de 8 s, y las recientes se guardan en caché. El panel indica qué
fuente respondió.

Microsoft y DeepL usan sus API oficiales, ambas con plan gratuito. Para
activarlas, crea `state/translator.json` (no se versiona):

```json
{"microsoftKey": "…", "microsoftRegion": "westeurope", "deeplKey": "…:fx"}
```

## Respuestas rápidas

- Cálculos: `6*(7+8)`, `sqrt(81)`, `2^8`, `20% of 150`.
- Unidades: `56km`, `56 km to mi`, `20c`, `5 gal`, `60 mph`, `5 kg to lb`.
  `gal` significa galón estadounidense; `uk gal` permite especificar imperial.
- Divisas: `56 euro`, `$70`, `100 USD to EUR`, con fecha y fuente del cambio. Sin destino se convierte a soles (PEN); los soles, a dólares.
- Hora: `time in Paris`, `hora en Londres` o una zona IANA como `hora en Asia/Tokyo`.
- Clima: `weather in London`, `clima en Lima`.
- Diccionario inglés: `meaning superfluous`, `meaning of hello` o `hello meaning`.
- Diccionario en cualquiera de los dos idiomas: `banco?`, `house?`.
- Diccionario español: `significado niño`, `significado de papá` o `"niño" significado`.

El keyword elige el idioma del diccionario independientemente del idioma de la
interfaz. Puede ir antes o después de la palabra o expresión; las comillas son
opcionales. Se conservan tildes y ñ; `papa` y `papá` son consultas diferentes.
En **Todo** basta terminar la palabra con `?`: se busca a la vez en español y en
inglés y sale el que la tenga. Si está en los dos, primero el español (o el de la
interfaz), salvo que ahí solo sea una forma de otra (`time`, de «timar»); el botón
del otro idioma o `Ctrl + S` cambian la tarjeta. Una pregunta de varias palabras
que no esté en el diccionario no muestra nada.

Los botones **RAE** y **Cambridge** (o `Ctrl + O`) abren la palabra en esos
diccionarios, en el navegador: sus condiciones no permiten mostrar aquí el texto.
Sale el del idioma de la tarjeta, o los dos si no se encontró la palabra. También
están en el modo Diccionario.

La tarjeta muestra hasta cuatro acepciones, repartidas entre las palabras que se
escriben igual, e indica cuántas más hay en la fuente. Un clic en una acepción
la copia; Enter o ⧉ copian todas. En español no hace falta poner las tildes, la
ñ ni la diéresis: `efimero significado` encuentra «efímero». Si la palabra existe
tal como se escribió (`papa`), se muestra esa; si solo es una forma de otra
(`medico`, de «medicar»), aparece primero la acentuada. Una forma verbal o un
plural (`corriendo`, `perros`) trae después las acepciones de su palabra de origen,
aunque también tenga significado propio (`sale`: la interjección y «salir»).

Solo `meaning`, `significado` y el `?` final activan definiciones; una palabra sola o los
keywords anteriores (`define`, `definir`, etc.) siguen la búsqueda normal.

Cálculos, unidades y zonas horarias conocidas funcionan sin conexión. Las
consultas explícitas de clima usan [Open-Meteo](https://open-meteo.com/en/docs)
y las divisas, [Frankfurter](https://frankfurter.dev/). Las definiciones usan
[Free Dictionary API](https://dictionaryapi.dev/) (inglés) o
[Wikcionario](https://es.wiktionary.org/) (español). La atribución de una
definición se puede pulsar para abrir su fuente.
No se envían búsquedas de archivos o su contenido a estos servicios.
Clima y geocodificación tienen caché en memoria; divisas y diccionario también.
No se sustituye un fallo de red por datos inventados: se muestra que el
resultado no está disponible y se conserva la opción de buscar en la web.

## Buscadores y acciones

Se comparte `WebSearchEngines.json` y `WebSearchLogic.js` con el selector web
anterior. `rd ` selecciona Reddit, `im ` Yandex Images, etc.; se mantienen los
códigos visibles, los nombres y sus coincidencias parciales. Si no se elige un
motor se usa la preferencia existente. En Web, «Cambiar» permite elegir el
predeterminado sin perder la consulta.

Acciones reúne ajustes, tema, idioma, bloqueo, ventanas, audio y red, junto a
los elementos habilitados del menú exportado por la aplicación activa. También
se pueden buscar las ventanas abiertas por su título en Todo. No se ejecuta
texto de la consulta como código o comando de shell.

## Configuración y almacenamiento

`config/universal-search.json` define raíces, exclusiones, carpetas de fondos,
archivos de marcadores y los comandos de apertura (como listas de argumentos).
Por defecto se busca en Home sin directorios ocultos ni árboles generados como
`node_modules`, `vendor`, `build` o `target`. El SDK de Android se excluye para
reducir ruido. Se puede editar esta configuración y recargar Quickshell.

El botón de opciones del buscador permite activar o desactivar fuentes y
solicitar una actualización del índice. Las preferencias viven en el archivo
ignorado `state/search.json` y no alteran el resto de ajustes de apariencia.

El índice SQLite/FTS5 y las miniaturas viven en
`${XDG_CACHE_HOME:-~/.cache}/quickshell/search`, con permisos privados. No se
almacenan consultas, acciones realizadas ni copias del historial de Clipse.
El índice sí contiene el texto local extraído para permitir buscar contenido.
La primera construcción sucede en segundo plano; los nombres están disponibles
antes de terminar la extracción. inotify mantiene los cambios en tiempo real,
con revisión completa al abrir si la última revisión tiene más de un minuto.

Se indexa contenido de texto UTF-8 de hasta 2 MB (primeros 256 KiB), PDF de
hasta 15 MB (primeras 12 páginas) y DOCX/ODT/PPTX/XLSX/ODS/ODP de hasta 15 MB.
Los archivos restantes siguen disponibles por nombre y metadatos. No hay OCR
ni conectores de correo, contactos, calendarios privados o seguimiento de vuelos.

## Implementación y comprobaciones

`UniversalSearchState.qml` posee un único worker compartido por todos los
monitores. El protocolo JSON lleva identificadores para descartar resultados
antiguos; consultas, vistas previas y respuestas en línea usan colas independientes.
`universal_index.py`, `universal_watch.py`, `universal_sources.py`,
`universal_answers.py` y `universal_preview.py` separan las responsabilidades.
El panel conserva la superficie nativa de pantalla completa y anima solo su
contenido, sin recrear popups al cambiar de modo o previsualizar.

Dependencias adicionales declaradas en `installer/packages/essential.txt`: `poppler` y
`qt6-multimedia`; FFmpeg y wl-clipboard ya estaban declarados. SQLite/FTS5,
ZIP/XML, unidades y zonas horarias usan la biblioteca estándar de Python.

```sh
PYTHONDONTWRITEBYTECODE=1 python3 -m unittest discover -s dots/quickshell/tests -p test_universal_search.py
QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input dots/quickshell/tests/qml/tst_universal_search.qml
```

IPC: `qs ipc call search open all` (o un modo de la tabla),
`qs ipc call search status` (estado del worker e índice, sin consultas ni resultados).
