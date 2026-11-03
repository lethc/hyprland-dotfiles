# Nirvana sources

`nirvana-sources-1.0.0.tar.xz` contiene los originales necesarios para generar
el tema Nirvana sin descargar otro repositorio. El SHA-256 se verifica antes
de instalar. Incluye sus avisos de licencia y el constructor Python/Pillow.

Procedencia: colección `lethc/nirvana-icons`, commit de assets `af5c9bc8`,
extraída del ISO Deepin 25.2.0. El bundle conserva los WebP originales,
los SVG originales Bloom y las capas normales DCI necesarias. No contiene
ni modifica las recreaciones vectoriales del directorio `svg/`.

Instalación: `python3 theme/install-nirvana` desde este repositorio. Necesita
`python-pillow`; el instalador principal lo instala. Produce temas XDG con
PNG y SVG en el directorio de iconos del usuario y actualiza sus cachés.

`theme/nirvana_apps.py` añade las equivalencias de nombres de aplicaciones
después de componer ambas variantes. Incluye TickTick (`ticktick` y `TickTick`
→ `uos-com.tick-tick`), Brave Origin, Steam, Inkscape, FontForge, Evince,
dconf, DBeaver, Kdenlive y los nombres actuales de WPS. Utiliza únicamente
artwork original disponible y conserva los iconos de las demás aplicaciones.
Se aplica también al instalar archivos binarios construidos anteriormente.

Las extracciones completas, el constructor y el empaquetado están en el
repositorio de assets. Las licencias de cada colección están dentro del tar;
el conjunto no se presenta como una obra original bajo una única licencia.
