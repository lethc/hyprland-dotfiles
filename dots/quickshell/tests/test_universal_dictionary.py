import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path
import unittest
from unittest.mock import patch
from urllib.error import HTTPError
from urllib.parse import parse_qs, unquote, urlsplit

ROOT=Path(__file__).resolve().parents[1]
RUNNER=Path('/usr/lib/qt6/bin/qmltestrunner')
sys.path.insert(0,str(ROOT/'scripts'))
from universal_dictionary import accented, choose, dictionary_intent, SpanishDefinition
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
            self.assertEqual(a.answer('"niño" significado',english=True)['subtitle'],'Definición española con ñ & tildes.')
            fetch.assert_called_once_with('https://es.wiktionary.org/wiki/ni%C3%B1o',86400,as_text=True)
        with patch.object(a,'fetch',return_value=[dict(word='hello',meanings=[dict(partOfSpeech='noun',definitions=[dict(definition='English definition.')])])]) as fetch:
            self.assertEqual(a.answer('hello meaning',english=False)['copy'],'English definition.')
            fetch.assert_called_once_with('https://api.dictionaryapi.dev/api/v2/entries/en/hello',86400)
    def test_spanish_parser_selects_numbered_sense_and_removes_notes(self):
        p=SpanishDefinition();p.feed(SPANISH);p.close()
        self.assertEqual(p.senses,[(1,'Sustantivo masculino','Definición española con ñ & tildes.'),(1,'Sustantivo masculino','Second definition.')])
        p=SpanishDefinition();p.feed('<h2>Gallego</h2><dl><dt>1</dt><dd>No Spanish.</dd></dl>')
        self.assertEqual(p.senses,[])
    def test_keywords_choose_language_independently_of_interface(self):
        a=Answers()
        with patch.object(a,'fetch',return_value=SPANISH) as fetch:
            result=a.answer('significado niño',english=True)
            self.assertEqual(result['copy'],'1. Definición española con ñ & tildes.\n2. Second definition.')
            self.assertEqual((result['title'],result['more']),('niño · Sustantivo masculino',0))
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

    def test_senses_of_every_word_spelt_the_same_are_shown(self):
        noun=[((0,0),'noun','n%d'%i) for i in range(9)];verb=[((0,1),'verb','v1'),((0,1),'verb','v2')];river=[((1,0),'noun','river'),((1,0),'noun','n0')]
        shown,total=choose(noun+verb+river)
        self.assertEqual([s[2] for s in shown],['n0','n1','v1','river'])
        self.assertEqual(total,12)
        self.assertEqual([s[2] for s in choose(noun)[0]],['n0','n1','n2','n3'])
        entry=lambda word,part,*texts:dict(word=word,meanings=[dict(partOfSpeech=part,definitions=[dict(definition=t) for t in texts])])
        with patch.object(Answers,'fetch',return_value=[entry('bank','noun','Money.'),entry('bank','verb','To roll.')]):
            result=Answers().answer('bank meaning')
        self.assertEqual((result['title'],result['more']),('bank',0))
        self.assertEqual(result['senses'],[dict(part='noun',text='Money.'),dict(part='verb',text='To roll.')])
        self.assertEqual(result['copy'],'1. Money.\n2. To roll.')
    def test_spellings_of_a_word_without_accents(self):
        for typed,meant in [('efimero','efímero'),('nino','niño'),('arbol','árbol'),('pinguino','pingüino'),('éfimero','efímero'),('raton de biblioteca','ratón de biblioteca'),('compania','compañía')]:
            self.assertIn(meant,accented(typed),typed)
            self.assertNotIn(typed,accented(typed))
        self.assertLessEqual(len(accented('internacionalizacion internacional en nuevas naciones')),50)
    def pages(self,**pages):
        """A small Wikcionario, and what was asked of it."""
        asked=[]
        def fetch(url,ttl=0,as_text=False):
            parts=urlsplit(url)
            if parts.path.endswith('api.php'):
                titles=parse_qs(parts.query)['titles'][0].split('|');asked.append('titles')
                return dict(query=dict(pages=[dict(title=t) if t in pages else dict(title=t,missing=True) for t in titles]))
            word=unquote(parts.path.rsplit('/',1)[1]);asked.append(word)
            if word not in pages:raise HTTPError(url,404,'Not found',None,None)
            return '<h2>Español</h2><h3>Sustantivo</h3><dl>%s</dl>'%''.join('<dt>%d</dt><dd>%s</dd>'%(i+1,t) for i,t in enumerate(pages[word])) if pages[word] else '<h2>Latín</h2>'
        return fetch,asked
    def test_a_word_without_its_accent_is_found(self):
        a=Answers()
        fetch,asked=self.pages(**{'efímero':['Que dura poco.'],'efimero':[]})
        with patch.object(a,'fetch',side_effect=fetch):result=a.answer('efimero significado')
        self.assertEqual((result['title'],result['copy']),('efímero · Sustantivo','Que dura poco.'))
        self.assertEqual(asked,['efimero','titles','efímero'])
        # As typed it is a word: nothing else is looked up.
        fetch,asked=self.pages(papa=['Obispo de Roma.'],**{'papá':['Padre.']})
        with patch.object(a,'fetch',side_effect=fetch):self.assertEqual(a.answer('papa significado')['copy'],'Obispo de Roma.')
        self.assertEqual(asked,['papa'])
        fetch,asked=self.pages()
        with patch.object(a,'fetch',side_effect=fetch):self.assertEqual(a.answer('xqzt significado')['title'],'No se encontró la palabra')
    def test_a_mere_form_gives_way_to_the_accented_word(self):
        a=Answers()
        fetch,_=self.pages(medico=['Primera persona del singular (yo) de medicar.'],**{'médico':['Uno.','Dos.','Tres.','Cuatro.','Cinco.']})
        with patch.object(a,'fetch',side_effect=fetch):result=a.answer('medico significado')
        self.assertEqual(result['title'],'médico · Sustantivo')
        self.assertEqual([s['text'] for s in result['senses']],['Uno.','Dos.','Tres.','Primera persona del singular (yo) de medicar.'])
        self.assertEqual((result['senses'][3]['part'],result['more']),('medico',2))
        # With no other word, or no way to know, the form is the answer.
        fetch,_=self.pages(corriendo=['Gerundio de correr.'])
        with patch.object(a,'fetch',side_effect=fetch):self.assertEqual(a.answer('corriendo significado')['copy'],'Gerundio de correr.')
        def offline(url,ttl=0,as_text=False):
            if 'api.php' in url:raise OSError('offline')
            return fetch(url,ttl,as_text)
        with patch.object(a,'fetch',side_effect=offline):self.assertEqual(a.answer('corriendo significado')['copy'],'Gerundio de correr.')
    @unittest.skipUnless(RUNNER.exists(),'Qt Quick Test unavailable')
    def test_the_card_lists_and_copies_the_senses(self):
        with tempfile.TemporaryDirectory(prefix='answer-senses-') as directory:
            target=Path(directory);(target/'core').mkdir();(target/'panels').mkdir()
            shutil.copy2(ROOT/'panels/AnswerSenses.qml',target/'panels/AnswerSenses.qml')
            (target/'core/qmldir').write_text('singleton Appearance 1.0 Appearance.qml\nsingleton Language 1.0 Language.qml\n')
            (target/'core/Appearance.qml').write_text('pragma Singleton\nimport QtQuick\nQtObject{property color uiText:"white";property color uiMuted:"gray";property color uiAccent:"green";property string uiFont:"Sans"}')
            (target/'core/Language.qml').write_text('pragma Singleton\nimport QtQuick\nQtObject{function tr(es,en){return es}}')
            (target/'tst_senses.qml').write_text(CARD)
            result=subprocess.run([str(RUNNER),'-input',str(target/'tst_senses.qml')],text=True,capture_output=True,timeout=30,
                                  env={**os.environ,'QT_QPA_PLATFORM':'offscreen','QT_QUICK_BACKEND':'software'})
        self.assertEqual(result.returncode,0,result.stdout+result.stderr)

CARD='''import QtQuick
import QtTest
import "panels"
TestCase {
 name:"Senses";when:windowShown;width:400;height:400;visible:true
 AnswerSenses{id:list;width:380}
 SignalSpy{id:spy;target:list;signalName:"chosen"}
 function test_rows(){
  compare(list.implicitHeight,0);
  const long="palabra ".repeat(60);
  list.senses=[{part:"noun",text:"<b>Uno</b>"},{part:"",text:long}];list.more=3;waitForPolish(list);
  const first=findChild(list,"sense-0"),second=findChild(list,"sense-1"),more=findChild(list,"more-senses");
  compare(first.text,"noun · <b>Uno</b>");compare(first.textFormat,Text.PlainText);
  compare(second.lineCount,2);verify(second.truncated);
  verify(more.visible);compare(more.text,"y 3 más en la fuente");
  mouseClick(second);compare(spy.count,1);compare(spy.signalArguments[0][0],long);
  list.more=0;verify(!more.visible);
 }
}'''

if __name__=='__main__':unittest.main()
