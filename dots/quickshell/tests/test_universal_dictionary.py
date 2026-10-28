import sys
from pathlib import Path
import unittest
from unittest.mock import patch
from urllib.error import HTTPError

sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'scripts'))
from universal_dictionary import dictionary_intent, SpanishDefinition
from universal_answers import Answers

# Synthetic fixture: a multilingual page with links, usage notes and repeated
# sense numbering. Definitions must stay inside the Spanish language section.
SPANISH='''<h2 id="Gallego">Gallego</h2><dl><dt>1</dt><dd>Wrong language.</dd></dl>
<h2 id="Español">Español</h2><h3>Sustantivo masculino</h3>
<dl><dt>1</dt><dd>Definición <a href="./prueba">española</a> con ñ &amp; tildes.
<ul><li>Sinónimos: note to exclude</li></ul><sup>reference</sup></dd></dl>
<dl><dt>2</dt><dd>Second definition.</dd></dl>
<h2>Inglés</h2><dl><dt>1</dt><dd>Not Spanish.</dd></dl>'''

class DictionaryTests(unittest.TestCase):
    def test_only_new_explicit_keywords_activate_dictionary(self):
        for query in ['define word','definition word','definir palabra','definición de casa','meaning','significado','a meaning word','meaning https://example.org','meaning foo\nbar']:
            self.assertIsNone(dictionary_intent(query),query)
        self.assertEqual(dictionary_intent(' MEANING Superfluous '),('en','superfluous'))
        self.assertEqual(dictionary_intent('meaning of ice cream'),('en','ice cream'))
        self.assertEqual(dictionary_intent('significado de niño'),('es','niño'))
        self.assertEqual(dictionary_intent('significado papá'),('es','papá'))
        self.assertEqual(dictionary_intent('significado papa\u0301'),('es','papá'))
        self.assertNotEqual(dictionary_intent('significado papa'),dictionary_intent('significado papá'))
    def test_trailing_keywords_match_leading_keywords(self):
        for before, after in [('meaning hello', 'hello meaning'),
                              ('significado papá', 'papá significado'),
                              ('meaning ice cream', 'ice cream MEANING'),
                              ('significado niño', '  niño  significado  ')]:
            with self.subTest(query=after):
                self.assertEqual(dictionary_intent(before),dictionary_intent(after))
        self.assertEqual(dictionary_intent('de nada significado'),('es','de nada'))
        for query in ['hello meaningful','palabra significados','word meaning more','meaning foo\nbar','foo\nbar meaning']:
            self.assertIsNone(dictionary_intent(query),query)
    def test_quoted_headwords_preserve_accents_and_apostrophes(self):
        for query in ['"niño" significado', "'niño' significado", '“niño” significado', 'significado "niño"']:
            self.assertEqual(dictionary_intent(query),('es','niño'))
        self.assertEqual(dictionary_intent('"ice cream" meaning'),('en','ice cream'))
        self.assertEqual(dictionary_intent("l'amour significado"),('es',"l'amour"))
    def test_trailing_keyword_reaches_correct_dictionary(self):
        a=Answers()
        with patch.object(a,'fetch',return_value=SPANISH) as fetch:
            self.assertEqual(a.answer('"niño" significado',english=True)['copy'],'Definición española con ñ & tildes.')
            fetch.assert_called_once_with('https://es.wiktionary.org/wiki/ni%C3%B1o',86400,as_text=True)
        with patch.object(a,'fetch',return_value=[dict(word='hello',meanings=[dict(partOfSpeech='noun',definitions=[dict(definition='English definition.')])])]) as fetch:
            self.assertEqual(a.answer('hello meaning',english=False)['copy'],'English definition.')
            fetch.assert_called_once_with('https://api.dictionaryapi.dev/api/v2/entries/en/hello',86400)
    def test_spanish_parser_selects_numbered_sense_and_removes_notes(self):
        p=SpanishDefinition();p.feed(SPANISH);p.close()
        self.assertEqual(p.result,('Sustantivo masculino','Definición española con ñ & tildes.'))
        p=SpanishDefinition();p.feed('<h2>Gallego</h2><dl><dt>1</dt><dd>No Spanish.</dd></dl>')
        self.assertIsNone(p.result)
    def test_keywords_choose_language_independently_of_interface(self):
        a=Answers()
        with patch.object(a,'fetch',return_value=SPANISH) as fetch:
            result=a.answer('significado niño',english=True)
            self.assertEqual(result['copy'],'Definición española con ñ & tildes.')
            self.assertIn('Español',result['provider'])
            self.assertEqual(result['url'],'https://es.wiktionary.org/wiki/ni%C3%B1o')
            fetch.assert_called_once_with('https://es.wiktionary.org/wiki/ni%C3%B1o',86400,as_text=True)
        with patch.object(a,'fetch',return_value=[dict(word='hello',meanings=[dict(partOfSpeech='noun',definitions=[dict(definition='An English test definition.')])])]) as fetch:
            result=a.answer('meaning hello',english=False)
            self.assertEqual(result['copy'],'An English test definition.')
            self.assertIn('English',result['provider'])
            fetch.assert_called_once_with('https://api.dictionaryapi.dev/api/v2/entries/en/hello',86400)
    def test_no_lookup_for_ordinary_queries_or_disabled_online_source(self):
        a=Answers()
        with patch.object(a,'fetch') as fetch:
            for query in ['significado niño','meaning hello','definir niño','normal file query']:
                self.assertIsNone(a.answer(query,online=False))
            self.assertIsNone(a.answer('definir niño'))
            self.assertIsNone(a.answer('meaning'))
            fetch.assert_not_called()
    def test_missing_entries_and_network_errors_are_distinct(self):
        a=Answers()
        missing=HTTPError('https://example.invalid',404,'Not found',None,None)
        self.addCleanup(missing.close)
        with patch.object(a,'fetch',side_effect=missing):
            result=a.answer('significado noexiste')
            self.assertEqual(result['title'],'No se encontró la palabra')
            self.assertFalse(result['copy'])
        with patch.object(a,'fetch',return_value='<h2>Otro idioma</h2><dl><dt>1</dt><dd>Not Spanish.</dd></dl>'):
            self.assertEqual(a.answer('significado prueba',english=True)['title'],'No dictionary entry found')
        with patch.object(a,'fetch',side_effect=OSError('offline')):
            self.assertEqual(a.answer('meaning hello',english=True)['title'],'Online result unavailable')

if __name__=='__main__':unittest.main()
