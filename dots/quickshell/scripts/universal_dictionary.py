"""Explicit bilingual dictionary queries; preserve accents and language boundaries."""
from html.parser import HTMLParser
import re
import unicodedata
from urllib.error import HTTPError
from urllib.parse import quote


class DefinitionNotFound(LookupError):
    pass


def dictionary_intent(query):
    match = re.fullmatch(r'\s*(meaning|significado)[ \t]+(.+?)\s*', query, re.I)
    if match:
        keyword, word = match[1], match[2]
        leading_keyword = True
    else:
        match = re.fullmatch(r'\s*(.+?)[ \t]+(meaning|significado)\s*', query, re.I)
        if not match:
            return None
        word, keyword = match[1], match[2]
        leading_keyword = False
    language = 'en' if keyword.casefold() == 'meaning' else 'es'
    word = re.sub(r'[ \t]+', ' ', unicodedata.normalize('NFC', word).casefold())
    prefix = 'of ' if language == 'en' else 'de '
    if leading_keyword and word.startswith(prefix):
        word = word[len(prefix):].strip()
    quotes = {'"': '"', "'": "'", '“': '”', '‘': '’'}
    if len(word) >= 2 and word[0] in quotes and word[-1] == quotes[word[0]]:
        word = word[1:-1].strip()
    # Headwords may contain spaces, hyphens or apostrophes, but no URL syntax,
    # numbers, newlines or arbitrary search text. Never strip accents or ñ.
    letter = r'[^\W\d_]'
    if not 2 <= len(word) <= 80 or not re.fullmatch(letter + r"+(?:[ ’'-]" + letter + r'+){0,4}', word):
        return None
    return language, word


class SpanishDefinition(HTMLParser):
    """Extract the first numbered Spanish sense from Wikcionario's HTML."""
    VOID = {'area', 'base', 'br', 'col', 'embed', 'hr', 'img', 'input', 'link', 'meta', 'param', 'source', 'track', 'wbr'}
    NOTES = {'ul', 'ol', 'dl', 'table', 'sup', 'script', 'style'}

    def __init__(self):
        super().__init__(convert_charrefs=True)
        self.stack = []
        self.heading = None
        self.heading_text = []
        self.spanish = False
        self.part = ''
        self.term = None
        self.term_text = []
        self.numbered = False
        self.sense = None
        self.sense_text = []
        self.ignored = None
        self.result = None

    def handle_starttag(self, tag, attrs):
        if tag in self.VOID:
            return
        self.stack.append(tag)
        depth = len(self.stack)
        if self.sense is not None:
            if self.ignored is None and tag in self.NOTES:
                self.ignored = depth
            return
        if tag in {'h2', 'h3', 'h4'}:
            self.heading = (tag, depth)
            self.heading_text = []
        elif self.spanish and tag == 'dt':
            self.term = depth
            self.term_text = []
        elif self.spanish and tag == 'dd' and self.numbered and not self.result:
            self.sense = depth
            self.sense_text = []
            self.numbered = False

    def handle_endtag(self, tag):
        if tag not in self.stack:
            return
        depth = len(self.stack) - self.stack[::-1].index(tag)
        if self.sense == depth and tag == 'dd':
            text = re.sub(r'\s+', ' ', ''.join(self.sense_text)).strip()
            if text:
                self.result = (self.part, text[:2000])
            self.sense = None
        if self.ignored is not None and depth <= self.ignored:
            self.ignored = None
        if self.term == depth and tag == 'dt':
            self.numbered = bool(re.match(r'^\s*\d+', ''.join(self.term_text)))
            self.term = None
        if self.heading == (tag, depth):
            title = re.sub(r'\s+', ' ', ''.join(self.heading_text)).strip()
            if tag == 'h2':
                self.spanish = title.casefold() == 'español'
                self.part = ''
                self.numbered = False
            elif self.spanish and re.search(r'sustantivo|adjetivo|verbo|adverbio|pronombre|preposición|conjunción|interjección|artículo|locución', title, re.I):
                self.part = title
            self.heading = None
        del self.stack[depth - 1:]

    def handle_data(self, text):
        if self.heading is not None:
            self.heading_text.append(text)
        if self.term is not None:
            self.term_text.append(text)
        if self.sense is not None and self.ignored is None:
            self.sense_text.append(text)


def lookup(fetch, language, word):
    try:
        if language == 'es':
            url = 'https://es.wiktionary.org/wiki/' + quote(word, safe='')
            html = fetch(url, 86400, as_text=True)
            if not isinstance(html, str):
                raise ValueError('Invalid dictionary response')
            parser = SpanishDefinition()
            parser.feed(html)
            parser.close()
            if not parser.result:
                raise DefinitionNotFound('No Spanish definition')
            part, text = parser.result
            return dict(title=word + (' · ' + part if part else ''), subtitle=text, copy=text,
                        icon='dictionary', provider='Wikcionario · Español · CC BY-SA 4.0', url=url)
        data = fetch('https://api.dictionaryapi.dev/api/v2/entries/en/' + quote(word, safe=''), 86400)
        if not isinstance(data, list) or not data or not isinstance(data[0], dict):
            raise DefinitionNotFound('No English definition')
        entry = data[0]
        for meaning in entry.get('meanings', []) or []:
            if not isinstance(meaning, dict):continue
            for definition in meaning.get('definitions', []) or []:
                if not isinstance(definition, dict):continue
                text = definition.get('definition')
                if isinstance(text, str) and text.strip():
                    return dict(title=entry.get('word', word) + ' · ' + meaning.get('partOfSpeech', ''),
                                subtitle=text, copy=text, icon='dictionary', provider='Free Dictionary API · English',
                                url=(entry.get('sourceUrls') or ['https://dictionaryapi.dev/'])[0])
        raise DefinitionNotFound('No English definition')
    except HTTPError as error:
        if error.code == 404:
            raise DefinitionNotFound('No dictionary entry') from error
        raise
