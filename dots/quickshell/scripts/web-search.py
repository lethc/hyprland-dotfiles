#!/usr/bin/env python3
"""One web-search prompt; Quickshell returns the chosen engine and literal query."""
import json
import os
from pathlib import Path
import subprocess
import sys
from urllib.parse import quote

ROOT = Path(__file__).resolve().parents[1]
ALIASES = {'google': 'g', 'bing': 'b', 'brave': 'br', 'yandex': 'y'}


def search_url(engines, engine, query):
    if not isinstance(query, str) or not query.strip():
        raise ValueError('Empty search query')
    selected = next((item for item in engines if item['id'] == engine), None)
    if not selected:
        raise ValueError('Unknown search engine')
    return selected['url'] + quote(query.strip(), safe='')


def engine_icon(item, key='icon'):
    """The engine's bundled logo, or '' to keep the generic glyph."""
    name = item.get(key, '')
    path = ROOT/'assets/engine-icons'/name
    return str(path) if name and '/' not in name and path.is_file() else ''


def main():
    engines = json.loads((ROOT/'assets/WebSearchEngines.json').read_text())
    initial = ALIASES.get(sys.argv[1], sys.argv[1]) if len(sys.argv)>1 else ''
    if initial and not any(item['id']==initial for item in engines):
        raise ValueError('Unknown search engine')
    english = (os.environ.get('LANGUAGE') or os.environ.get('LC_ALL') or os.environ.get('LC_MESSAGES') or os.environ.get('LANG') or '').startswith('en')
    items = [dict(label=item['label'] if english else item.get('label_es',item['label']),
                  value=item['id'],icon='',iconFile=engine_icon(item),iconFileOnDark=engine_icon(item,'iconOnDark'),aliases=list(dict.fromkeys([item['label'],item.get('label_es',item['label']),*item.get('aliases',[])])))
             for item in engines]
    result = subprocess.run([str(ROOT/'scripts/menu-client.py'),'--web','--engine',initial],
                            input=json.dumps(items),capture_output=True,text=True)
    if result.returncode:
        if result.stderr: print(result.stderr, file=sys.stderr, end='')
        return result.returncode
    data = json.loads(result.stdout)
    return subprocess.run(['xdg-open',search_url(engines,data.get('engine'),data.get('query'))],check=False).returncode


if __name__=='__main__':
    try: sys.exit(main())
    except (OSError,ValueError,TypeError,subprocess.SubprocessError) as error:
        print(f'web-search: {error}',file=sys.stderr);sys.exit(2)
