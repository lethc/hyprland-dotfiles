import importlib.util
import os
import queue
import shutil
import subprocess
import sys
import tempfile
import threading
from pathlib import Path
import unittest
from unittest.mock import patch
from urllib.error import HTTPError
from urllib.parse import parse_qs, unquote, urlsplit

ROOT=Path(__file__).resolve().parents[1]
RUNNER=Path('/usr/lib/qt6/bin/qmltestrunner')
sys.path.insert(0,str(ROOT/'scripts'))
from universal_dictionary import accented, asked_word, bases, best, choose, dictionary_intent, everything, SpanishDefinition, typed_word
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
    def test_the_dictionary_mode_needs_only_the_word(self):
        both=('es','en')
        for text,expected in [('banco',(both,'banco')),('  Efímero ',(both,'efímero')),('«ice  cream»',(both,'ice cream')),
                              ('banco significado',(('es',),'banco')),('meaning of bank',(('en',),'bank')),
                              ('a',None),('casa 2',None),('https://a.b',None),('',None)]:
            self.assertEqual(typed_word(text),expected,text)
    def test_the_dictionary_mode_lists_every_sense(self):
        a=Answers()
        fetch,_=self.pages(banco=['Uno.','Dos.','Tres.','Cuatro.','Cinco.','Dos.'],medico=['Primera persona del singular (yo) de medicar.'],corriendo=['Gerundio de correr.'],**{'médico':['Que cura.']})
        with patch.object(a,'fetch',side_effect=fetch):
            result=a.define('es','banco')
            self.assertEqual((result['state'],result['title'],result['more'],result['form']),('found','banco',0,False))
            self.assertEqual([s['text'] for s in result['senses']],['Uno.','Dos.','Tres.','Cuatro.','Cinco.'])
            self.assertEqual([s['first'] for s in result['senses']],[True]+[False]*4)
            result=a.define('es','medico')
            self.assertEqual((result['title'],result['form']),('médico',False))
            self.assertEqual([(s['part'],s['first']) for s in result['senses']],[('Sustantivo',True),('medico',True)])
            self.assertTrue(a.define('es','corriendo')['form'])
            self.assertEqual(a.define('es','xqzt'),dict(state='missing',sites=[dict(name='RAE',url='https://dle.rae.es/xqzt')]))
        with patch.object(a,'fetch',side_effect=OSError('offline')):self.assertEqual(a.define('en','bank')['state'],'error')
        many=everything('w',[(1,'noun','n%d'%i) for i in range(100)],'','')
        self.assertEqual((len(many['senses']),many['more']),(80,20))
    def test_the_word_a_form_comes_from(self):
        for text,expected in [('Gerundio de correr.',['correr']),('Gerundio de correr, con el pronombre «se» enclítico.',['correr']),
                              ('Forma del femenino plural de bueno.',['bueno']),
                              ('Tercera persona del singular (él, ella; usted, 2.ª persona) del presente de indicativo de salir.',['salir']),
                              ('Segunda persona del singular (tú) del imperativo de irse (con el pronombre «te» enclítico).',['irse']),
                              ('Variante de septiembre, noveno mes del año en el calendario. Dura treinta días.',['septiembre']),
                              ('Gerundio.',[]),('Mueble de madera.',[]),('Forma de gobierno.',[])]:
            self.assertEqual(bases([(1,'',text)]),expected,text)
        self.assertEqual(bases([(1,'','Gerundio de ir.'),(1,'','Gerundio de ser.'),(1,'','Participio de ir.')]),['ir','ser'])
    def test_a_form_brings_the_senses_of_its_word(self):
        a=Answers()
        pages={'corriendo':['Gerundio de correr.'],'correr':['Ir deprisa.','Fluir.','Soplar.','Pasar.','Gerundio de nada.'],'corrió':['Tercera persona de correr.'],
               'fue':['Tercera persona de ir.','Tercera persona de ser.'],'ir':['Moverse.'],'ser':['Existir.'],
               'arboles':['Segunda persona de arbolar.'],'árboles':['Forma del plural de árbol.'],'árbol':['Planta.'],'arbolar':['Levantar.'],
               'solo':['Forma del plural de perdido.']}
        fetch,asked=self.pages(**pages)
        texts=lambda result:[(s['part'],s['text']) for s in result['senses']]
        with patch.object(a,'fetch',side_effect=fetch):
            result=a.define('es','corriendo')
            self.assertEqual((result['title'],result['form'],result['url']),('corriendo',True,'https://es.wiktionary.org/wiki/correr'))
            self.assertEqual(texts(result),[('','Gerundio de correr.')]+[('correr · Sustantivo',t) for t in ['Ir deprisa.','Fluir.','Soplar.','Pasar.']])
            self.assertEqual([s['first'] for s in result['senses']],[True,True,False,False,False])
            self.assertEqual(a.define('es','corrio')['title'],'corrió')
            self.assertEqual(texts(a.define('es','fue')),[('','Tercera persona de ir.'),('','Tercera persona de ser.'),('ir · Sustantivo','Moverse.'),('ser · Sustantivo','Existir.')])
            self.assertEqual(texts(a.define('es','arboles')),[('','Segunda persona de arbolar.'),('árboles','Forma del plural de árbol.'),('arbolar · Sustantivo','Levantar.'),('árbol · Sustantivo','Planta.')])
            # The other word is not there: the form is still the answer.
            self.assertEqual(texts(a.define('es','solo')),[('Sustantivo','Forma del plural de perdido.')])
            result=a.answer('corriendo significado')
            self.assertEqual((result['title'],result['more']),('corriendo',1))
            self.assertEqual(result['copy'],'1. Gerundio de correr.\n2. Ir deprisa.\n3. Fluir.\n4. Soplar.')
            self.assertEqual([s['part'] for s in result['senses']],['','correr','correr','correr'])
        def failing(url,ttl=0,as_text=False):
            if url.endswith('/correr'):raise OSError('offline')
            return fetch(url,ttl,as_text)
        with patch.object(a,'fetch',side_effect=failing):self.assertEqual(texts(a.define('es','corriendo')),[('Sustantivo','Gerundio de correr.')])
    def test_a_word_with_its_own_meaning_brings_the_other_too(self):
        a=Answers();person='Tercera persona del singular (él; usted, 2.ª persona) del presente de indicativo de '
        pages={'sale':['De acuerdo.',person+'salir.',person+'salar.'],'salir':['Ir fuera.','Brotar.','Aparecer.'],'salar':['Echar sal.'],
               'casa':['Vivienda.','Familia.','Empresa.','Escaque.',person+'casar.'],'casar':['Unir.','Encajar.','Poner juntos.'],
               'cantado':['No secreto.','Participio de cantar.']}
        fetch,_=self.pages(**pages)
        with patch.object(a,'fetch',side_effect=fetch):
            result=a.answer('sale significado')
            self.assertEqual([(s['part'],s['text']) for s in result['senses']],[('Sustantivo','De acuerdo.'),('salir','Ir fuera.'),('salir','Brotar.'),('salar','Echar sal.')])
            self.assertEqual((result['title'],result['form'],result['more'],result['url']),('sale',False,0,'https://es.wiktionary.org/wiki/sale'))
            # A word with meanings of its own keeps half the card.
            result=a.answer('casa significado')
            self.assertEqual([s['text'] for s in result['senses']],['Vivienda.','Familia.','Unir.','Encajar.'])
            self.assertEqual(result['more'],2)
            listed=a.define('es','sale')['senses']
            self.assertEqual([s['part'] for s in listed if s['first']],['Sustantivo','salir · Sustantivo','salar · Sustantivo'])
            self.assertEqual(len(listed),7)
            # A verb form comes from the verb, not from a noun spelt like it.
            html=lambda url,ttl=0,as_text=False:('<h2>Español</h2><h3>Sustantivo masculino</h3><dl><dt>1</dt><dd>Terreno.</dd></dl><h3>Verbo transitivo</h3><dl><dt>1</dt><dd>Echar sal.</dd></dl>'
                if url.endswith('/salar') else fetch(url,ttl,as_text))
            with patch.object(a,'fetch',side_effect=html):
                self.assertEqual([s['text'] for s in a.define('es','sale')['senses'][-2:]],['Aparecer.','Echar sal.'])
            # The other word is not there.
            self.assertEqual([s['text'] for s in a.answer('cantado significado')['senses']],['No secreto.','Participio de cantar.'])
    def test_the_word_can_be_opened_in_other_dictionaries(self):
        a=Answers();fetch,_=self.pages(**{'efímero':['Que dura poco.']})
        rae=lambda word:dict(name='RAE',url='https://dle.rae.es/'+word)
        cambridge=lambda word:dict(name='Cambridge',url='https://dictionary.cambridge.org/search/english/direct/?q='+word)
        with patch.object(a,'fetch',side_effect=fetch):
            self.assertEqual(a.answer('efimero significado')['sites'],[rae('ef%C3%ADmero')])
            self.assertEqual(a.define('es','efimero')['sites'],[rae('ef%C3%ADmero')])
            self.assertEqual(a.answer('significado de a la vez')['sites'],[rae('a%20la%20vez')])
        with patch.object(a,'fetch',side_effect=OSError('offline')):
            self.assertEqual(a.answer('ice cream meaning')['sites'],[cambridge('ice%20cream')])
            self.assertEqual(a.answer('100 USD to EUR')['sites'],[])
            sent=[]
            for thread in a.ask(asked_word('casa?'),False,sent.append):thread.join(5)
            self.assertEqual(sent[0]['sites'],[rae('casa'),cambridge('casa')])
    def test_a_question_mark_asks_for_a_word_in_any_language(self):
        both=('es','en')
        for text,expected in [('banco?',(both,'banco')),(' ¿Banco ? ',(both,'banco')),('ice cream??',(both,'ice cream')),('meaning of bank?',(('en',),'bank')),
                              ('banco',None),('?banco',None),('?',None),('2+2?',None),('a.b?',None),('casa? barco',None)]:
            self.assertEqual(asked_word(text),expected,text)
    def test_which_language_answers(self):
        found=lambda name,form=False:dict(state='found',name=name,form=form)
        missing=dict(state='missing');error=dict(state='error')
        name=lambda r,usual='es':(r['state'],r.get('name'),(r.get('other') or {}).get('name')) if (r:=best(r,usual)) else None
        self.assertEqual(name(dict(es=found('es'))),('found','es',None))
        self.assertIsNone(name(dict(en=found('en'))))
        self.assertEqual(name(dict(en=found('en'))|dict(es=missing)),('found','en',None))
        self.assertEqual(name(dict(en=found('en'),es=found('es'))),('found','es','en'))
        self.assertEqual(name(dict(en=found('en'),es=found('es')),'en'),('found','en','es'))
        self.assertIsNone(name(dict(es=found('es',True))))
        self.assertEqual(name(dict(es=found('es',True),en=found('en'))),('found','en','es'))
        self.assertEqual(name(dict(es=found('es',True),en=missing)),('found','es',None))
        self.assertEqual(name(dict(es=missing,en=missing))[0],'missing')
        self.assertEqual(name(dict(es=missing,en=error))[0],'error')
        self.assertEqual(name(dict(es=error,en=missing))[0],'error')
    def test_asking_publishes_the_card(self):
        a=Answers();english=[dict(word='actual',meanings=[dict(partOfSpeech='adjective',definitions=[dict(definition='Real.')])])]
        spanish,_=self.pages(actual=['Presente.'])
        def fetch(url,ttl=0,as_text=False):
            if 'dictionaryapi' not in url:return spanish(url,ttl,as_text)
            if url.endswith('/actual'):return english
            raise HTTPError(url,404,'Not found',None,None)
        def ask(text,fetch=fetch):
            sent=[]
            with patch.object(a,'fetch',side_effect=fetch):
                for thread in a.ask(asked_word(text),False,sent.append):thread.join(5)
            return sent
        card=ask('actual?')[-1]
        self.assertEqual((card['language'],card['copy'],card['other']['language'],card['other']['copy']),('es','Presente.','en','Real.'))
        self.assertEqual([c['title'] for c in ask('xqzt?')],['No se encontró la palabra'])
        self.assertEqual(ask('que hora es?'),[])
        self.assertEqual([c['icon'] for c in ask('casa?',OSError('offline'))],['cloud_off'])
        self.assertEqual([c['language'] for c in ask('meaning actual?')],['en'])
    def test_the_worker_answers_in_both_languages_and_drops_old_words(self):
        spec=importlib.util.spec_from_file_location('universal_search_worker',ROOT/'scripts/universal-search.py')
        worker=importlib.util.module_from_spec(spec);spec.loader.exec_module(worker)
        backend=worker.Backend.__new__(worker.Backend);sent=queue.Queue();release=threading.Event()
        backend.emit=lambda type,**data:sent.put((data['id'],data['language'],data['result']['state']))
        def define(language,word):
            if word=='viejo':release.wait(5)
            return dict(state='found')
        backend.answers=type('A',(),dict(define=staticmethod(define)))()
        take=lambda:sorted(sent.get(timeout=5) for _ in range(2))
        backend.define_id=1;backend.define(dict(id=1,text='viejo'))
        backend.define_id=2;backend.define(dict(id=2,text='nuevo'))
        self.assertEqual(take(),[(2,'en','found'),(2,'es','found')])
        release.set()
        backend.define_id=3;backend.define(dict(id=3,text='meaning bank'))
        self.assertEqual(take(),[(3,'en','found'),(3,'es','missing')])
        backend.define_id=4;backend.define(dict(id=4,text='1234'))
        self.assertEqual(take(),[(4,'en','invalid'),(4,'es','invalid')])
        self.assertTrue(sent.empty())
    @unittest.skipUnless(RUNNER.exists(),'Qt Quick Test unavailable')
    def test_the_dictionary_pane(self):
        store=(ROOT/'services/UniversalSearchState.qml').read_text()
        defined=store[store.index('    function defined('):store.index('    function setLanguages(')]
        with tempfile.TemporaryDirectory(prefix='dictionary-pane-') as directory:
            target=Path(directory)
            for name in ('core','panels','widgets'):(target/name).mkdir()
            for name in ('AnswerSenses','DictionaryPane','DictionarySites'):shutil.copy2(ROOT/f'panels/{name}.qml',target/f'panels/{name}.qml')
            (target/'core/qmldir').write_text(''.join(f'singleton {n} 1.0 {n}.qml\n' for n in ('Appearance','Language','Theme','DesktopStyle')))
            single='pragma Singleton\nimport QtQuick\nQtObject{%s}'
            (target/'core/Appearance.qml').write_text(single%'property color uiText:"white";property color uiMuted:"gray";property color uiAccent:"green";property color selection:"#234";property color hover:"#345";property string uiFont:"Sans"')
            (target/'core/Language.qml').write_text(single%'property bool english:false;function tr(es,en){return es}function execDetached(c){}')
            (target/'core/Theme.qml').write_text(single%'property color text:"white";property color muted:"gray";property color accent:"green"')
            (target/'core/DesktopStyle.qml').write_text(single%'property bool i3:false;property bool kali:false')
            (target/'widgets/DesktopButton.qml').write_text('import QtQuick.Controls\nButton{}')
            (target/'tst_pane.qml').write_text(PANE.replace('DEFINED',defined))
            result=subprocess.run([str(RUNNER),'-input',str(target/'tst_pane.qml')],text=True,capture_output=True,timeout=30,
                                  env={**os.environ,'QT_QPA_PLATFORM':'offscreen','QT_QUICK_BACKEND':'software'})
        self.assertEqual(result.returncode,0,result.stdout+result.stderr)
        self.assertNotIn('Binding loop',result.stdout+result.stderr)

PANE='''import QtQuick
import QtTest
import "panels"
TestCase {
 id:test;name:"Dictionary";when:windowShown;width:600;height:300;visible:true
 QtObject{
  id:store
  property var enabledSources:["online"]
  property var definitions:({})
  property bool defining:false
  property int defineSerial:0
  property int definitionsSerial:0
  function toggleSource(s){enabledSources=enabledSources.concat([s])}
DEFINED
 }
 DictionaryPane{id:pane;anchors.fill:parent;universal:store}
 SignalSpy{id:copies;target:pane;signalName:"copyRequested"}
 SignalSpy{id:ends;target:pane;signalName:"finished"}
 function word(title,count,form){return {state:"found",title:title,senses:Array.from({length:count},(_,i)=>({part:"noun",text:title+i,first:i===0})),more:0,form:!!form,provider:"P",url:"u"}}
 function look(text,es,en){
  pane.reset();pane.source=text;store.defineSerial++;store.defining=true;
  if(es)store.defined(store.defineSerial,"es",es);
  if(en)store.defined(store.defineSerial,"en",en);
 }
 function press(key,mods){return pane.handleKey({key:key,modifiers:mods||Qt.NoModifier})}
 readonly property var missing:({state:"missing"})
 function message(){return findChild(pane,"dictionary-message").text}
 function init(){store.enabledSources=["online"];copies.clear();ends.clear()}
 function test_language(){
  look("actual",word("a",2),word("b",2));compare(pane.language,"es");
  verify(press(Qt.Key_S,Qt.ControlModifier));compare(pane.language,"en");
  press(Qt.Key_S,Qt.ControlModifier);compare(pane.language,"es");
  look("house",missing,word("house",1));compare(pane.language,"en");
  pane.show("es");compare(pane.language,"en");
  look("come",word("come",1,true),word("come",1));compare(pane.language,"en");
  pane.show("es");compare(pane.language,"es");
  look("corriendo",word("corriendo",1,true),missing);compare(pane.language,"es");
 }
 function test_waits_for_the_first_answer(){
  look("uno",word("uno",1),missing);verify(!store.defining);
  look("dos",null,missing);verify(store.defining);verify(!pane.found);compare(message(),"Buscando…");
  store.defined(store.defineSerial-1,"es",word("uno",1));verify(!pane.found);
  store.defined(store.defineSerial,"es",word("dos",1));verify(pane.found);verify(!store.defining);
 }
 function test_keys(){
  look("banco",word("banco",30),missing);waitForRendering(pane);
  compare(findChild(pane,"heading-0").visible,true);compare(findChild(pane,"heading-1").visible,false);
  const scroller=findChild(pane,"dictionary-scroller");
  press(Qt.Key_Up);compare(pane.current,0);
  for(let i=0;i<40;i++)press(Qt.Key_Down);
  compare(pane.current,29);verify(scroller.contentY>0);verify(scroller.contentY<=scroller.contentHeight-scroller.height+1);
  for(let i=0;i<8;i++)press(Qt.Key_PageUp);
  compare(pane.current,0);compare(scroller.contentY,0);
  press(Qt.Key_Down);press(Qt.Key_C,Qt.ControlModifier);compare(copies.signalArguments[0][0],"banco1");compare(ends.count,0);
  compare(findChild(pane,"dictionary-status").text,"✓ Acepción copiada");
  mouseClick(findChild(pane,"sense-3"));compare(copies.signalArguments[1][0],"banco3");compare(pane.current,3);
  store.defining=true;press(Qt.Key_Return);compare(ends.count,0);store.defining=false;
  press(Qt.Key_Return);compare(copies.signalArguments[2][0],"banco3");compare(ends.count,1);
  verify(!press(Qt.Key_Escape));verify(!press(Qt.Key_A));
 }
 SignalSpy{id:sites;target:pane;signalName:"siteRequested"}
 function test_other_dictionaries(){
  const rae={name:"RAE",url:"r"},cambridge={name:"Cambridge",url:"c"},at=(entry,site)=>Object.assign({},entry,{sites:[site]});
  look("actual",at(word("a",1),rae),at(word("b",1),cambridge));
  compare(pane.sites,[rae]);press(Qt.Key_O,Qt.ControlModifier);compare(sites.signalArguments[0][0],"r");
  pane.show("en");compare(pane.sites,[cambridge]);press(Qt.Key_O,Qt.ControlModifier);compare(sites.signalArguments[1][0],"c");
  look("xqzt",at(missing,rae),at(missing,cambridge));compare(pane.sites,[rae,cambridge]);
  const row=findChild(pane,"dictionary-elsewhere");verify(row.visible);
  findChild(row,"site-1").clicked();compare(sites.signalArguments[2][0],"c");
  look("",null,null);compare(pane.sites,[]);verify(!row.visible);verify(!press(Qt.Key_O,Qt.ControlModifier));
 }
 function test_messages(){
  look("",null,null);store.defining=false;verify(message().startsWith("Escribe una palabra, en"));
  look("xqzt",missing,missing);compare(message(),"No se encontró «xqzt»");
  look("x1",{state:"invalid"},{state:"invalid"});verify(message().includes("sin números"));
  look("casa",{state:"error"},missing);verify(message().includes("conexión"));
  press(Qt.Key_Return);compare(copies.count,0);
  look("banco",word("banco",1),missing);store.enabledSources=[];verify(!pane.found);
  const on=findChild(pane,"dictionary-enable");verify(on.visible);on.clicked();verify(pane.online);
 }
}'''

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
