"""Builds assets/emoji.json for the emoji picker from emojibase data.

The data is not fetched: it is read from files that already exist on the host,
namely Smile's bundled emojibase list (`smile/assets/emoji_list.py`) and its
Spanish annotations (`emoji_locales/es.json`). Run it again to refresh:

    python3 scripts/build-emoji-data.py [EMOJI_LIST.py] [ES.json] [OUTPUT.json]

emojibase is MIT licensed; the keywords are Unicode CLDR annotations
(Unicode License v3).
"""
import importlib.util
import json
from pathlib import Path
import sys

SMILE = Path('/usr/share/smile')
HERE = Path(__file__).resolve().parent
GROUPS = [
    ('smileys-emotion', 'Emoticonos y personas', 'Smileys and people'),
    ('animals-nature', 'Animales y naturaleza', 'Animals and nature'),
    ('food-drink', 'Comida y bebida', 'Food and drink'),
    ('travel-places', 'Viajes y lugares', 'Travel and places'),
    ('events', 'Eventos', 'Events'),
    ('activities', 'Actividades', 'Activities'),
    ('objects', 'Objetos', 'Objects'),
    ('symbols', 'Símbolos', 'Symbols'),
    ('flags', 'Banderas', 'Flags'),
]


def words(text):
    """Keywords of one emojibase `tags` string, without repeats or the name."""
    seen, result = set(), []
    for part in text.split(','):
        word = part.strip()
        if word and word.lower() not in seen:
            seen.add(word.lower())
            result.append(word)
    return result


def build(emoji_list, spanish):
    index = {key: position for position, (key, *_rest) in enumerate(GROUPS)}
    entries = []
    for item in sorted(emoji_list.values(), key=lambda e: e['order']):
        if item['skintone'] or item['group'] not in index:
            continue
        keywords = words(item['tags'])
        # emojibase ends `tags` with the CLDR name; it is the first thing to show.
        name = keywords[-1] if keywords else ''
        entry = {'e': item['emoji'], 'n': name, 'k': [w for w in keywords if w != name],
                 'es': spanish.get(item['hexcode'], {}).get('tags', []), 'g': index[item['group']]}
        tones = {t['skintone']: t['emoji'] for t in item.get('skintones', [])
                 if t.get('skintone_combination') == 'single' and isinstance(t['skintone'], int)}
        if len(tones) == 5:
            entry['t'] = [tones[i] for i in range(1, 6)]
        entries.append(entry)
    return {'groups': [{'id': k, 'es': es, 'en': en} for k, es, en in GROUPS], 'emojis': entries}


def main(argv):
    source = Path(argv[0]) if argv else SMILE / 'smile/assets/emoji_list.py'
    locale = Path(argv[1]) if len(argv) > 1 else SMILE / 'assets/emoji_locales/es.json'
    target = Path(argv[2]) if len(argv) > 2 else HERE.parent / 'assets/emoji.json'
    spec = importlib.util.spec_from_file_location('emoji_list', source)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    data = build(module.emojis, json.loads(locale.read_text()))
    target.write_text(json.dumps(data, ensure_ascii=False, separators=(',', ':')) + '\n')
    print(f'{len(data["emojis"])} emojis -> {target}')


if __name__ == '__main__':
    main(sys.argv[1:])
