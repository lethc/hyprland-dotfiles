"""Authored desktop strings. Keys and action identifiers never change with language."""
import json
import locale
import os
from pathlib import Path
from datetime import datetime

CATALOG = {
    'search': ('Buscar', 'Search'),
    'search.google': ('Buscar en Google', 'Search Google'),
    'search.bing': ('Buscar en Bing', 'Search Bing'),
    'search.brave': ('Buscar en Brave', 'Search Brave'),
    'search.yandex': ('Buscar en Yandex', 'Search Yandex'),
    'search.engine': ('Elegir buscador:', 'Choose search engine:'),
    'search.query': ('Buscar:', 'Search:'),
    'search.yandex_images': ('Imágenes de Yandex', 'Yandex images'),
    'search.reddit': ('Buscar en Reddit', 'Search Reddit'),
    'search.github': ('Buscar en GitHub', 'Search GitHub'),
    'search.deepl': ('Traductor DeepL', 'DeepL Translator'),
    'search.translate': ('Traductor de Google', 'Google Translate'),
    'session.herdr': ('Seleccionar sesión de Herdr:', 'Select a Herdr session:'),
    'session.zellij': ('Seleccionar sesión de Zellij:', 'Select a Zellij session:'),
    'session.tmux': ('Sesión de tmux', 'tmux session'),
    'file.open': ('Abrir archivo:', 'Open file:'),
    'file.folder': ('Carpeta', 'Folder'),
    'file.file': ('Archivo', 'File'),
    'file.empty': ('No hay archivos aquí', 'No files here'),
    'file.missing': ('Archivo no encontrado', 'File not found'),
    'file.path': ('Ruta:', 'Path:'),
    'bookmarks.missing': ('El archivo de marcadores no existe', 'Selected bookmarks file does not exist'),
    'bookmarks.none': ('No se seleccionó ningún marcador', 'No bookmark selected'),
    'bookmarks.unsupported': ('{0} no es un buscador compatible', '{0} is not a supported fuzzy finder'),
    'bookmarks.select': ('Seleccionar marcador', 'Select a bookmark'),
    'config.select': ('Seleccionar configuración', 'Select a configuration'),
    'clipboard.history': ('Historial del portapapeles:', 'Clipboard history:'),
    'wallpaper.select': ('Seleccionar fondo de pantalla', 'Select wallpaper'),
    'workspace.rename': ('Cambiar nombre del espacio', 'Rename workspace to'),
    'workspace.switch': ('Cambiar de espacio', 'Switch workspace'),
    'workspace.move': ('Mover ventana al espacio', 'Move window to workspace'),
    'window.switch': ('Cambiar de ventana', 'Switch to window'),
    'screenshot.title': ('Captura de pantalla', 'Screenshot'),
    'screenshot.copied': ('Imagen copiada al portapapeles', 'Image copied to clipboard'),
    'screenshot.saved': ('Captura guardada', 'Screenshot saved'),
    'screenshot.monitor_missing': ('No se pudo detectar el monitor activo', 'Could not detect the active monitor'),
    'ocr.english': ('Texto en inglés extraído', 'English text extracted'),
    'ocr.spanish': ('Texto en español extraído', 'Spanish text extracted'),
    'ocr.korean': ('Texto en coreano extraído', 'Korean text extracted'),
    'ocr.clipboard': ('Abre el portapapeles para verlo.', 'Open your clipboard to view it.'),
    'battery.full': ('Carga completa', 'Fully charged'),
    'battery.low': ('Batería baja', 'Battery low'),
    'battery.level': ('Nivel: {0}%', 'Level: {0}%'),
    'lock.password': ('Contraseña', 'Password'),
    'lock.power_confirm': ('Pulsa otra vez para apagar', 'Click again to power off'),
    'lock.denied': ('Acceso denegado', 'Access denied'),
    'lock.fingerprint_ready': ('ESCANEE LA HUELLA PARA DESBLOQUEAR', 'SCAN FINGERPRINT TO UNLOCK'),
    'lock.fingerprint_present': ('ESCANEANDO…', 'SCANNING…'),
}

ROFI_VARIABLES = {
    'HYPR_LANG_SEARCH': 'search', 'HYPR_LANG_SEARCH_GOOGLE': 'search.google',
    'HYPR_LANG_SEARCH_BING': 'search.bing', 'HYPR_LANG_SEARCH_BRAVE': 'search.brave',
    'HYPR_LANG_SEARCH_YANDEX': 'search.yandex',
}
LOCK_VARIABLES = {
    'HYPR_LANG_LOCK_PASSWORD': 'lock.password', 'HYPR_LANG_LOCK_DENIED': 'lock.denied',
    'HYPR_LANG_LOCK_FINGERPRINT_READY': 'lock.fingerprint_ready',
    'HYPR_LANG_LOCK_FINGERPRINT_PRESENT': 'lock.fingerprint_present',
}


def selected_code(home=None, config=None, state=None):
    home = Path(home or Path.home())
    config = Path(config or os.environ.get('XDG_CONFIG_HOME', home / '.config'))
    state = Path(state or Path(os.environ.get('XDG_STATE_HOME', home / '.local/state')) / 'hypr-language')
    try:
        code = json.loads((state / 'current.json').read_text()).get('code')
        if code in ('es', 'en_GB'):
            return code
    except (OSError, ValueError, AttributeError):
        pass
    for path in (config / 'locale.conf', Path('/etc/locale.conf')):
        try:
            for line in path.read_text().splitlines():
                if line.startswith('LANG='):
                    return 'en_GB' if 'en_GB' in line else 'es'
        except OSError:
            pass
    return 'es'


def text(key, code, *args):
    if key in ('lock.date', 'notify.date', 'notify.clock'):
        # Only this helper process changes locale; keyboard/region settings stay intact.
        try:
            locale.setlocale(locale.LC_TIME, 'en_GB.UTF-8' if code == 'en_GB' else 'es_ES.UTF-8')
        except locale.Error:
            pass
        now = datetime.now()
        if key == 'notify.clock':
            return ('It is ' if code == 'en_GB' else 'Son las ') + now.strftime('%I:%M %p')
        return now.strftime('🕰️ %A %d %b' if key == 'notify.date' else '%A, %d %B %Y')
    return CATALOG[key][1 if code == 'en_GB' else 0].format(*args)
