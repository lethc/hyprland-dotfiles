"""Translation for universal search, resilient to a provider going down.

Providers are tried in order of preference. If one has not answered within a
short delay, the next one starts in parallel and the first good answer wins,
so a slow or stalled service never blocks the result. A provider that fails
is skipped for a growing cool-down (30 s up to 10 min). Results are cached.

Providers without a key: Google (two public endpoints), MyMemory, Apertium
(open source; Spanish, English, Portuguese, French, Catalan, Italian…) and
Lingva instances. Microsoft Translator (Bing) and DeepL use their official
APIs and are enabled only when a key is set in state/translator.json:
  {"microsoftKey": "...", "microsoftRegion": "westeurope", "deeplKey": "..."}
"""
from collections import OrderedDict
import concurrent.futures as futures
import json
import os
from pathlib import Path
import re
import threading
import time
from urllib.parse import quote, urlencode
from urllib.request import Request, urlopen

LANGUAGES = {
    'auto': ('Detectar idioma', 'Detect language'), 'es': ('Español', 'Spanish'), 'en': ('Inglés', 'English'),
    'pt': ('Portugués', 'Portuguese'), 'fr': ('Francés', 'French'), 'de': ('Alemán', 'German'),
    'it': ('Italiano', 'Italian'), 'ca': ('Catalán', 'Catalan'), 'nl': ('Neerlandés', 'Dutch'),
    'ru': ('Ruso', 'Russian'), 'uk': ('Ucraniano', 'Ukrainian'), 'pl': ('Polaco', 'Polish'),
    'tr': ('Turco', 'Turkish'), 'ar': ('Árabe', 'Arabic'), 'hi': ('Hindi', 'Hindi'),
    'ja': ('Japonés', 'Japanese'), 'ko': ('Coreano', 'Korean'), 'zh-CN': ('Chino (simplificado)', 'Chinese (Simplified)'),
    'qu': ('Quechua', 'Quechua'),
}
# Apertium uses ISO 639-3 codes and has no detection.
APERTIUM = {'es': 'spa', 'en': 'eng', 'pt': 'por', 'fr': 'fra', 'ca': 'cat', 'it': 'ita', 'de': 'deu', 'nl': 'nld'}
LINGVA = ('lingva.ml', 'lingva.lunar.icu', 'translate.plausibility.cloud')
USER_AGENT = 'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/130.0 Safari/537.36'
MAX_CHARS = 4500


class TranslationError(Exception):
    pass


def http(url, data=None, headers=None, timeout=4.0):
    body = json.dumps(data).encode() if isinstance(data, (dict, list)) else data
    request = Request(url, data=body, headers={'User-Agent': USER_AGENT, **(headers or {})})
    with urlopen(request, timeout=timeout) as response:
        return response.read().decode('utf-8', 'replace')


def guess_language(text):
    """A tiny Spanish/English guess, only for providers without detection."""
    lowered = text.lower()
    if re.search(r'[¿¡ñáéíóú]', lowered):
        return 'es'
    spanish = len(re.findall(r'\b(el|la|los|las|de|que|y|en|un|una|es|por|para|con|no|se|lo|como|pero)\b', lowered))
    english = len(re.findall(r'\b(the|and|of|to|is|in|it|you|that|for|on|with|are|this|be|not|have|what)\b', lowered))
    return 'es' if spanish > english else 'en'


# ------------------------------------------------------------- providers
# Each returns (translation, detected source language or '').

def google_dict(text, source, target, keys):
    query = urlencode({'client': 'dict-chrome-ex', 'sl': source, 'tl': target, 'q': text})
    data = json.loads(http('https://clients5.google.com/translate_a/t?' + query))
    first = data[0] if isinstance(data, list) and data else None
    if isinstance(first, list):
        return first[0], (first[1] if len(first) > 1 and source == 'auto' else source)
    if isinstance(first, str):
        return first, source
    raise TranslationError('unexpected reply')


def google_gtx(text, source, target, keys):
    query = urlencode({'client': 'gtx', 'sl': source, 'tl': target, 'dt': 't', 'q': text})
    data = json.loads(http('https://translate.googleapis.com/translate_a/single?' + query))
    return ''.join(part[0] for part in data[0] if part and part[0]), data[2] if source == 'auto' else source


def microsoft(text, source, target, keys):
    key = keys.get('microsoftKey')
    if not key:
        raise TranslationError('no key')
    params = {'api-version': '3.0', 'to': 'zh-Hans' if target == 'zh-CN' else target}
    if source != 'auto':
        params['from'] = 'zh-Hans' if source == 'zh-CN' else source
    headers = {'Ocp-Apim-Subscription-Key': key, 'Content-Type': 'application/json'}
    if keys.get('microsoftRegion'):
        headers['Ocp-Apim-Subscription-Region'] = keys['microsoftRegion']
    data = json.loads(http('https://api.cognitive.microsofttranslator.com/translate?' + urlencode(params), [{'Text': text}], headers))
    detected = (data[0].get('detectedLanguage') or {}).get('language', source)
    return data[0]['translations'][0]['text'], detected


def deepl(text, source, target, keys):
    key = keys.get('deeplKey')
    if not key:
        raise TranslationError('no key')
    host = 'api-free.deepl.com' if key.endswith(':fx') else 'api.deepl.com'
    body = {'text': [text], 'target_lang': {'en': 'EN-US', 'pt': 'PT-BR', 'zh-CN': 'ZH'}.get(target, target.upper())}
    if source != 'auto':
        body['source_lang'] = source.split('-')[0].upper()
    data = json.loads(http(f'https://{host}/v2/translate', body, {'Authorization': 'DeepL-Auth-Key ' + key, 'Content-Type': 'application/json'}))
    first = data['translations'][0]
    return first['text'], first.get('detected_source_language', source).lower()


def mymemory(text, source, target, keys):
    origin = guess_language(text) if source == 'auto' else source
    if origin == target:
        raise TranslationError('same language')
    query = urlencode({'q': text, 'langpair': f'{origin}|{target}'})
    data = json.loads(http('https://api.mymemory.translated.net/get?' + query))
    if int(data.get('responseStatus', 0)) != 200:
        raise TranslationError(str(data.get('responseDetails', 'error'))[:80])
    result = data['responseData']['translatedText']
    if 'MYMEMORY WARNING' in result or 'QUERY LENGTH LIMIT' in result:
        raise TranslationError('quota')
    return result, origin


def apertium(text, source, target, keys):
    origin = guess_language(text) if source == 'auto' else source
    if origin not in APERTIUM or target not in APERTIUM:
        raise TranslationError('pair not available')
    query = urlencode({'langpair': f'{APERTIUM[origin]}|{APERTIUM[target]}', 'q': text, 'markUnknown': 'no'})
    data = json.loads(http('https://www.apertium.org/apy/translate?' + query))
    if data.get('responseStatus') != 200:
        raise TranslationError(str(data.get('responseDetails', 'error'))[:80])
    return data['responseData']['translatedText'], origin


def lingva(text, source, target, keys):
    error = None
    for host in LINGVA:
        try:
            data = json.loads(http(f'https://{host}/api/v1/{source}/{target}/{quote(text, safe="")}', timeout=3))
            info = data.get('info') or {}
            return data['translation'], info.get('detectedSource', source)
        except Exception as caught:  # try the next instance
            error = caught
    raise TranslationError(str(error))


PROVIDERS = (
    ('google', 'Google', google_dict),
    ('google-gtx', 'Google', google_gtx),
    ('microsoft', 'Microsoft (Bing)', microsoft),
    ('deepl', 'DeepL', deepl),
    ('mymemory', 'MyMemory', mymemory),
    ('apertium', 'Apertium', apertium),
    ('lingva', 'Lingva', lingva),
)


class Translator:
    """Thread-safe; `translate()` blocks for at most about `budget` seconds."""

    def __init__(self, keys_path=None, providers=PROVIDERS, hedge=1.2, budget=8.0):
        self.keys_path = Path(keys_path) if keys_path else None
        self.providers = providers
        self.hedge = hedge
        self.budget = budget
        self.cache = OrderedDict()
        self.health = {}  # id -> (failures, retry_at)
        self.lock = threading.Lock()
        self.pool = futures.ThreadPoolExecutor(max_workers=4, thread_name_prefix='translate')

    def keys(self):
        try:
            data = json.loads(self.keys_path.read_text()) if self.keys_path else {}
            return {k: v for k, v in data.items() if isinstance(v, str)}
        except (OSError, ValueError):
            return {}

    def available(self, keys):
        now = time.monotonic()
        ready, cooling = [], []
        for provider in self.providers:
            ident = provider[0]
            if ident == 'microsoft' and not keys.get('microsoftKey'):
                continue
            if ident == 'deepl' and not keys.get('deeplKey'):
                continue
            failures, retry_at = self.health.get(ident, (0, 0))
            (cooling if retry_at > now else ready).append(provider)
        # Providers that are cooling down remain a last resort.
        return ready + cooling

    def mark(self, ident, ok):
        with self.lock:
            if ok:
                self.health.pop(ident, None)
            else:
                failures = self.health.get(ident, (0, 0))[0] + 1
                self.health[ident] = (failures, time.monotonic() + min(600, 30 * 2 ** (failures - 1)))

    def status(self):
        now = time.monotonic()
        return {ident: max(0, round(retry - now)) for ident, (_, retry) in self.health.items()}

    def translate(self, text, source='auto', target='en', alternate=None):
        """Translate; a text already in `target` goes the other way.

        With a fixed pair, a translation identical to the text is retried in
        the opposite direction (Spanish typed into English→Spanish).

        When the detected language equals the target, the text is first tried
        as `alternate` (Spanish, or English when the target is Spanish): short
        words are often misdetected ("gato" as English). If that changes the
        text, it was a misdetection; otherwise the text really is in the
        target language and is translated into `alternate` instead.
        """
        result = self.translate_once(text, source, target)
        if not result:
            return result
        def same(a, b):
            return re.sub(r'[\W_]+', ' ', a).strip().casefold() == re.sub(r'[\W_]+', ' ', b).strip().casefold()
        if source != 'auto':
            # A fixed pair that leaves the text unchanged: it was probably
            # written in the target language, so try the pair the other way.
            if not same(result['text'], text) or source == target:
                return result
            try:
                reverse = self.translate_once(text, target, source)
            except TranslationError:
                return result
            if reverse and not same(reverse['text'], text):
                return dict(reverse, switched='reversed', detected=target)
            return result
        if result['detected'] != target:
            return result
        alternate = alternate or ('es' if target != 'es' else 'en')
        if alternate == target or alternate not in LANGUAGES:
            return result
        try:
            retry = self.translate_once(text, alternate, target)
            if retry and not same(retry['text'], text):
                return dict(retry, source='auto', detected=alternate, switched='misdetected')
            reverse = self.translate_once(text, target, alternate)
            if reverse and not same(reverse['text'], text):
                return dict(reverse, source='auto', detected=target, switched='reversed')
        except TranslationError:
            pass
        return result

    def translate_once(self, text, source='auto', target='en'):
        text = text.strip()[:MAX_CHARS]
        if not text:
            return None
        if source not in LANGUAGES or target not in LANGUAGES or target == 'auto':
            raise TranslationError('unsupported language')
        key = (text, source, target)
        with self.lock:
            if key in self.cache:
                self.cache.move_to_end(key)
                return dict(self.cache[key], cached=True)
        keys = self.keys()
        candidates = self.available(keys)
        pending = {}
        errors = []
        started = time.monotonic()
        queue = list(candidates)

        def launch():
            ident, label, function = queue.pop(0)
            pending[self.pool.submit(function, text, source, target, keys)] = (ident, label)

        launch()
        while pending:
            remaining = self.budget - (time.monotonic() - started)
            if remaining <= 0:
                break
            done, _ = futures.wait(pending, timeout=min(self.hedge, remaining) if queue else remaining,
                                   return_when=futures.FIRST_COMPLETED)
            if not done:
                # The current provider is slow: start the next one alongside it.
                if queue:
                    launch()
                continue
            for future in done:
                ident, label = pending.pop(future)
                try:
                    translated, detected = future.result()
                    if not isinstance(translated, str) or not translated.strip():
                        raise TranslationError('empty reply')
                except Exception as error:
                    self.mark(ident, False)
                    errors.append(f'{label}: {type(error).__name__}')
                    if queue:
                        launch()
                    continue
                self.mark(ident, True)
                result = dict(text=translated.strip(), source=source, detected=detected or source, target=target,
                              provider=label, providerId=ident)
                with self.lock:
                    self.cache[key] = result
                    while len(self.cache) > 300:
                        self.cache.popitem(last=False)
                return dict(result, cached=False)
        raise TranslationError('; '.join(errors) or 'no provider answered in time')


def languages(english=False):
    return [dict(value=code, label=names[1 if english else 0]) for code, names in LANGUAGES.items()]


if __name__ == '__main__':
    import sys
    t = Translator(os.environ.get('TRANSLATOR_KEYS'))
    print(json.dumps(t.translate(' '.join(sys.argv[3:]), sys.argv[1], sys.argv[2]), ensure_ascii=False))
