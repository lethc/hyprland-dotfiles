import importlib.util
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]


def load(name):
    spec = importlib.util.spec_from_file_location(name.replace('-', '_'), ROOT / 'scripts' / (name + '.py'))
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


builder = load('build-emoji-data')
insert = load('emoji-insert')


class EmojiDataTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.data = json.loads((ROOT / 'assets/emoji.json').read_text())

    def test_every_group_is_named_in_both_languages_and_used(self):
        used = {e['g'] for e in self.data['emojis']}
        self.assertEqual(used, set(range(len(self.data['groups']))))
        for group in self.data['groups']:
            self.assertTrue(group['es'] and group['en'] and group['id'])

    def test_entries_are_complete_unique_and_searchable_in_spanish(self):
        emojis = self.data['emojis']
        self.assertGreater(len(emojis), 1500)
        self.assertEqual(len({e['e'] for e in emojis}), len(emojis))
        for entry in emojis:
            self.assertTrue(entry['e'] and entry['n'], entry)
            self.assertIsInstance(entry['es'], list)
        self.assertTrue(all(e['es'] for e in emojis), 'every emoji has Spanish keywords')
        words = {w.lower() for e in emojis for w in e['es']}
        self.assertTrue({'corazón', 'gato', 'risa', 'bandera', 'pulgar'} <= words)

    def test_skin_tones_are_the_five_single_variants_only(self):
        toned = [e for e in self.data['emojis'] if 't' in e]
        self.assertGreater(len(toned), 100)
        for entry in toned:
            self.assertEqual(len(entry['t']), 5)
            self.assertEqual(len(set(entry['t'])), 5)

    def test_builder_skips_skin_variants_and_unknown_groups_and_orders_by_emojibase(self):
        source = {
            'B': dict(emoji='b', hexcode='B', group='animals-nature', tags='x, y,beta', skintone='', order=2),
            'A': dict(emoji='a', hexcode='A', group='smileys-emotion', tags='kw,alpha', skintone='', order=1,
                      skintones=[dict(emoji='a1', skintone=1, skintone_combination='single')]),
            'C': dict(emoji='c', hexcode='C', group='component', tags='skin', skintone='', order=3),
            'D': dict(emoji='d', hexcode='D', group='symbols', tags='tone', skintone=2, order=4)}
        built = builder.build(source, {'A': {'tags': ['ese']}})
        self.assertEqual([e['e'] for e in built['emojis']], ['a', 'b'])
        first = built['emojis'][0]
        self.assertEqual((first['n'], first['k'], first['es'], first['g']), ('alpha', ['kw'], ['ese'], 0))
        self.assertNotIn('t', first)
        self.assertEqual(built['emojis'][1]['es'], [])

    def test_builder_command_writes_the_requested_file(self):
        with tempfile.TemporaryDirectory() as folder:
            listing = Path(folder) / 'list.py'
            listing.write_text("emojis = {'A': dict(emoji='a', hexcode='A', group='flags', tags='f,flag', skintone='', order=1)}\n")
            locale = Path(folder) / 'es.json'
            locale.write_text('{"A": {"tags": ["bandera"]}}')
            target = Path(folder) / 'out.json'
            subprocess.run([sys.executable, '-I', str(ROOT / 'scripts/build-emoji-data.py'), str(listing), str(locale), str(target)],
                           check=True, capture_output=True)
            self.assertEqual(json.loads(target.read_text())['emojis'][0]['es'], ['bandera'])


class EmojiInsertTests(unittest.TestCase):
    def run_insert(self, typer):
        calls = []

        class Done:
            returncode = 0

        def run(command, check=False):
            calls.append(command)
            return Done()
        slept = []
        typed = insert.insert('😀', which=lambda name: typer, run=run, sleep=slept.append)
        return typed, calls, slept

    def test_copies_then_types_after_focus_returns_when_wtype_exists(self):
        typed, calls, slept = self.run_insert('/usr/bin/wtype')
        self.assertTrue(typed)
        self.assertEqual(calls, [['wl-copy', '--', '😀'], ['/usr/bin/wtype', '--', '😀']])
        self.assertEqual(slept, [insert.FOCUS_DELAY])

    def test_only_copies_without_wtype(self):
        typed, calls, slept = self.run_insert(None)
        self.assertFalse(typed)
        self.assertEqual(calls, [['wl-copy', '--', '😀']])
        self.assertEqual(slept, [])

    def test_emoji_is_a_literal_argument_never_an_option(self):
        _, calls, _ = self.run_insert('/usr/bin/wtype')
        self.assertTrue(all(command[-2] == '--' for command in calls))


if __name__ == '__main__':
    unittest.main()
