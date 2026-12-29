"""Explicit bilingual dictionary queries; preserve accents and language boundaries."""
from concurrent.futures import ThreadPoolExecutor
from html.parser import HTMLParser
import re
import unicodedata
from urllib.error import HTTPError
from urllib.parse import quote, urlencode


# How many senses an answer shows.
SHOWN = 4
# And how many the dictionary mode does, which lists them all.
EVERY = 80


class DefinitionNotFound(LookupError):
    pass


def headword(word):
    """What a dictionary may have an entry for, tidied, or None."""
    word = re.sub(r'[ \t]+', ' ', unicodedata.normalize('NFC', word).casefold()).strip()
    quotes = {'"': '"', "'": "'", '“': '”', '‘': '’', '«': '»'}
    if len(word) >= 2 and word[0] in quotes and word[-1] == quotes[word[0]]:
        word = word[1:-1].strip()
    # Headwords may contain spaces, hyphens or apostrophes, but no URL syntax,
    # numbers, newlines or arbitrary search text. Never strip accents or ñ.
    letter = r'[^\W\d_]'
    if not 2 <= len(word) <= 80 or not re.fullmatch(letter + r"+(?:[ ’'-]" + letter + r'+){0,4}', word):
        return None
    return word


def typed_word(text):
    """The languages and the word of what is typed in the dictionary mode, where the word is enough."""
    intent = dictionary_intent(text)
    if intent:
        return (intent[0],), intent[1]
    word = headword(text)
    return (('es', 'en'), word) if word else None


def asked_word(query):
    """«banco?» in the general search: the languages and the word, or None."""
    text = query.strip()
    return typed_word(text.strip('¿? \t')) if text.endswith('?') else None


def best(results, usual):
    """The answer to show of {language: result}, or None while the one missing may change it.
    The usual language goes first, unless the word is a mere form there and more in the other."""
    first, second = results.get(usual), results.get('en' if usual == 'es' else 'es')
    if not first or (first['state'] != 'found' or first['form']) and not second:
        return None
    if first['state'] != 'found':
        if second['state'] == 'found':
            return second
        return second if second['state'] == 'error' else first
    found = second and second['state'] == 'found'
    if found and first['form'] and not second['form']:
        first, second = second, first
    return {**first, 'other': second} if found else first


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
    word = headword(word)
    return (language, word) if word else None


class SpanishDefinition(HTMLParser):
    """Extract the numbered Spanish senses from Wikcionario's HTML."""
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
        self.group = 0
        # (group, part of speech, text): a group is one heading, so one word of those spelt alike.
        self.senses = []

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
        elif self.spanish and tag == 'dd' and self.numbered:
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
                self.senses.append((self.group, self.part, text[:2000]))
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
                self.group += 1
            self.heading = None
        del self.stack[depth - 1:]

    def handle_data(self, text):
        if self.heading is not None:
            self.heading_text.append(text)
        if self.term is not None:
            self.term_text.append(text)
        if self.sense is not None and self.ignored is None:
            self.sense_text.append(text)


def choose(senses, limit=SHOWN):
    """The first sense of each group, then the second... in the order of the dictionary: a word with
    nine meanings must not hide the others that are spelt the same."""
    unique, seen = [], set()
    for sense in senses:
        if sense[2] not in seen:
            seen.add(sense[2])
            unique.append(sense)
    position, ranked = {}, []
    for index, (group, _, _) in enumerate(unique):
        position[group] = position.get(group, 0) + 1
        ranked.append((position[group], index))
    chosen = sorted(index for _, index in sorted(ranked)[:limit])
    return [unique[index] for index in chosen], len(unique)


# Dictionaries that do not let their text be shown elsewhere: the word is opened there.
SITES = {'es': ('RAE', 'https://dle.rae.es/'),
         'en': ('Cambridge', 'https://dictionary.cambridge.org/search/english/direct/?q=')}


def sites(languages, word):
    return [dict(name=SITES[code][0], url=SITES[code][1] + quote(word, safe='')) for code in languages]


def everything(word, senses, provider, url, last=(), origin=()):
    """Every sense in the order of the dictionary; `first` opens a heading."""
    listed, seen, group = [], set(), None
    # The senses of the word a form comes from say which word it is: «correr · Verbo».
    origin = [((base, group), ' · '.join(filter(None, (base, part))), text) for base, group, part, text in origin]
    for sense in [*senses, *origin, *last]:
        if sense[2] in seen:
            continue
        seen.add(sense[2])
        listed.append(dict(part=sense[1], text=sense[2], first=sense[0] != group))
        group = sense[0]
    return dict(title=word, word=word, senses=listed[:EVERY], more=max(0, len(listed) - EVERY), provider=provider, url=url,
                # Just «Gerundio de correr»: the other language may say more.
                form=is_form(senses))


def answer(word, senses, provider, url, last=(), origin=()):
    """The few senses of a card.
    `last`: a sense of another spelling, which goes after the ones of this word.
    `origin`: the senses of the words this one is a form of, with the name of each."""
    room, form = SHOWN - len(last), is_form(senses)
    if origin:
        # The own meanings leave room for the other word, which says more than what form it is.
        own = senses[:1] if form else [sense for sense in senses if not FORM.match(sense[2])]
        shown, total = choose(own, max(2, room - len(origin)))
        others, others_total = choose([((base, group), base, text) for base, group, _, text in origin], room - len(shown))
        # The source is one page: the one of the other word only when this one is a mere form.
        total += others_total if form else len(others)
        shown += others
    else:
        shown, total = choose(senses, room)
    parts = {part for _, part, _ in shown}
    title = word + (' · ' + shown[0][1] if len(parts) == 1 and shown[0][1] else '')
    more = total - len(shown)
    result = dict(title=title, word=word, subtitle=shown[0][2], copy=shown[0][2], form=form, icon='dictionary', provider=provider, url=url)
    shown = shown + list(last)
    if len(shown) > 1:
        # The part of speech goes with each sense only when they differ.
        result['senses'] = [dict(part=part if len(parts) > 1 or group == 'typed' else '', text=text) for group, part, text in shown]
        result['more'] = more
        result['copy'] = '\n'.join(f'{number}. {text}' for number, (_, _, text) in enumerate(shown, 1))
    return result


def accented(word):
    """The spellings a word typed without accents, ñ or ü may stand for. A Spanish word has one accent
    at most, so there are few; at most 50 titles go in one request."""
    marks = {'\u0301', '\u0308', '\u0300'}
    decomposed = unicodedata.normalize('NFD', word)
    base = unicodedata.normalize('NFC', ''.join(c for c in decomposed if c not in marks))
    letters = [base]
    for index, letter in enumerate(base):
        if letter == 'n':
            letters.append(base[:index] + 'ñ' + base[index + 1:])
        elif letter == 'u' and index and base[index - 1] == 'g' and base[index + 1:index + 2] in {'e', 'i'}:
            letters.append(base[:index] + 'ü' + base[index + 1:])
    found = list(letters)
    for spelling in letters:
        for index, letter in enumerate(spelling):
            if letter in 'aeiou':
                found.append(spelling[:index] + 'áéíóú'['aeiou'.index(letter)] + spelling[index + 1:])
    return [spelling for spelling in dict.fromkeys(found) if spelling != word][:50]


# What a page says when the word is only a spelling or a form of another one: «Forma del
# plural de casa», but not «Forma de gobierno».
FORM = re.compile(r'(?:grafía|forma(?! de\b)|variante|gerundio|participio|(?:primera|segunda|tercera) persona)\b', re.I)


def is_form(senses):
    return all(FORM.match(text) for _, _, text in senses)


def bases(senses):
    """The words these forms come from: «correr» for «Gerundio de correr, con el pronombre…»."""
    found = []
    for _, _, text in senses:
        # The base is the word before the first pause; what is in brackets is about the person.
        match = re.search(r"\bde ([^\W\d_]+)\s*(?:[.,;:]|$)", re.sub(r'\([^)]*\)', '', text))
        if FORM.match(text) and match and match[1] not in found:
            found.append(match[1])
    return found


def follow(fetch, word, senses, others=()):
    """The forms to show and the senses of the words they come from, at most three.
    `others`: pages of the same letters with accents, «árboles» for «arboles»."""
    lead, names = [('form', '', text) for _, _, text in senses], bases(senses)
    for spelling, forms in others:
        new = [name for name in bases(forms) if name not in names]
        if new:
            names += new
            lead += [('form ' + spelling, spelling, text) for _, _, text in forms]
    names = [name for name in names if name != word][:3]
    verbs = bases([sense for sense in [*senses, *(form for _, forms in others for form in forms)] if VERBAL.match(sense[2])])

    def look(name):
        try:
            page = spanish(fetch, name)
        except (OSError, ValueError):
            return []
        found = [(name, group, part, text) for group, part, text in page[0] if not FORM.match(text)] if page else []
        # «sale» comes from the verb «salar», not from the noun for a salt flat.
        return name in verbs and [sense for sense in found if sense[2].startswith('Verbo')] or found

    if not names:
        return lead, []
    with ThreadPoolExecutor(len(names)) as pool:
        return lead, [sense for found in pool.map(look, names) for sense in found]


VERBAL = re.compile(r'(?:gerundio|participio|(?:primera|segunda|tercera) persona)\b', re.I)


def spanish_page(word):
    return 'https://es.wiktionary.org/wiki/' + quote(word, safe='')


def spanish(fetch, word):
    """The senses of a page and its address, or None."""
    url = spanish_page(word)
    try:
        html = fetch(url, 86400, as_text=True)
    except HTTPError as error:
        if error.code == 404:
            return None
        raise
    if not isinstance(html, str):
        raise ValueError('Invalid dictionary response')
    parser = SpanishDefinition()
    parser.feed(html)
    parser.close()
    return (parser.senses, url) if parser.senses else None


def existing(fetch, spellings):
    """Which of these pages there are, in the same order."""
    if not spellings:
        return []
    try:
        data = fetch('https://es.wiktionary.org/w/api.php?' + urlencode({
            'action': 'query', 'format': 'json', 'formatversion': 2, 'titles': '|'.join(spellings)}), 86400)
    except HTTPError as error:
        if error.code == 404:
            return []
        raise
    pages = (data.get('query') or {}).get('pages') if isinstance(data, dict) else None
    titles = {page.get('title') for page in pages or [] if isinstance(page, dict) and not page.get('missing') and not page.get('invalid')}
    return [spelling for spelling in spellings if spelling in titles]


def lookup(fetch, language, word, build=answer):
    if language == 'es':
        provider = 'Wikcionario · Español · CC BY-SA 4.0'

        def whole(name, senses, url, last=()):
            # «sale» is an interjection, but also a form of «salir».
            origin = follow(fetch, name, senses)[1] if bases(senses) else []
            return build(name, senses, provider, url, last, origin)

        typed = spanish(fetch, word)
        # «papa» and «papá» are two words: what was typed comes first when it means something by itself.
        # «medico» is only a form of «medicar», and more likely to be «médico».
        if typed and not is_form(typed[0]):
            return whole(word, *typed)
        others = []
        try:
            for spelling in existing(fetch, accented(word))[:3]:
                other = spanish(fetch, spelling)
                if other and not is_form(other[0]):
                    form = [('typed', word, text) for _, _, text in typed[0][:1]] if typed else []
                    return whole(spelling, *other, form)
                if other:
                    others.append((spelling, *other))
        except (OSError, ValueError):
            if not typed:
                raise
        if not typed and others:
            word, *typed = others.pop(0)
        if typed:
            # A form alone says little: the senses of the word it comes from go after it.
            forms, origin = follow(fetch, word, typed[0], [other[:2] for other in others])
            if origin:
                # The source is the page with those senses, not the one of the form.
                return build(word, forms, provider, spanish_page(origin[0][0]), origin=origin)
            return build(word, typed[0], provider, typed[1])
        raise DefinitionNotFound('No Spanish definition')
    try:
        data = fetch('https://api.dictionaryapi.dev/api/v2/entries/en/' + quote(word, safe=''), 86400)
    except HTTPError as error:
        if error.code == 404:
            raise DefinitionNotFound('No dictionary entry') from error
        raise
    if not isinstance(data, list) or not data or not isinstance(data[0], dict):
        raise DefinitionNotFound('No English definition')
    senses = []
    for number, entry in enumerate(data):
        if not isinstance(entry, dict): continue
        for index, meaning in enumerate(entry.get('meanings', []) or []):
            if not isinstance(meaning, dict): continue
            for definition in meaning.get('definitions', []) or []:
                text = definition.get('definition') if isinstance(definition, dict) else None
                if isinstance(text, str) and text.strip():
                    senses.append(((number, index), meaning.get('partOfSpeech') or '', text.strip()))
    if not senses:
        raise DefinitionNotFound('No English definition')
    return build(data[0].get('word', word), senses, 'Free Dictionary API · English',
                  (data[0].get('sourceUrls') or ['https://dictionaryapi.dev/'])[0])
