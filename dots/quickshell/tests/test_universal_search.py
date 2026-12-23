import json
import os
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

SCRIPTS=Path(__file__).resolve().parents[1]/'scripts'
sys.path.insert(0,str(SCRIPTS))
from universal_index import FileIndex,parse_query
from universal_answers import calculate,convert,Answers,currency_intent,money
from universal_sources import Sources
from universal_preview import preview

class IndexTests(unittest.TestCase):
    def setUp(self):
        self.temp=tempfile.TemporaryDirectory();self.addCleanup(self.temp.cleanup)
        self.base=Path(self.temp.name);self.home=self.base/'home';self.home.mkdir()
        self.index=FileIndex(self.base/'cache',[self.home])
    def write(self,name,text):
        p=self.home/name;p.parent.mkdir(parents=True,exist_ok=True);p.write_text(text);return p
    def test_names_contents_tags_scope_and_extensions(self):
        p=self.write('Projects a/Informe anual.md','Contenido con unicornio azúl')
        os.setxattr(p,'user.xdg.tags','Trabajo,Informe'.encode())
        self.write('Projects ab/other.txt','unicornio')
        self.index.scan()
        self.assertEqual(self.index.search('informe')[0]['path'],str(p))
        self.assertEqual(len(self.index.search('UNICORNIO')),2)
        self.assertEqual(self.index.search('ext:md #trabajo')[0]['path'],str(p))
        self.assertEqual(self.index.search('tag:forme'),[])
        self.assertEqual(len(self.index.search('unicornio',str(p.parent))),1)
        self.assertEqual(self.index.search('type:documents ext:md')[0]['path'],str(p))
    def test_incremental_changes_deletions_and_privacy(self):
        p=self.write('one.txt','oldcontent')
        self.write('.private.txt','secret');self.write('node_modules/ignored.txt','secret')
        (self.home/'link').symlink_to(self.home,target_is_directory=True)
        self.index.scan()
        self.assertEqual(len(self.index.search('oldcontent')),1)
        self.assertEqual(self.index.search('secret'),[])
        p.write_text('newcontent');self.index.scan()
        self.assertEqual(self.index.search('oldcontent'),[])
        self.assertEqual(len(self.index.search('newcontent')),1)
        p.unlink();self.index.scan();self.assertEqual(self.index.search('newcontent'),[])
    def test_filters_folder_and_literal_operators(self):
        self.write('Folder name/a%.txt','100% a');self.write('other.txt','different')
        self.index.scan()
        self.assertEqual(self.index.search('/folder')[0]['kind'],'folders')
        self.assertEqual(self.index.search('.txt a%')[0]['title'],'a%.txt')
        for q in ['"','OR NOT NEAR(',"' OR 1=1--",'a_']:
            self.index.search(q)
        self.assertEqual(parse_query('ext:pdf tag:"en proceso" hi')['tag'],'en proceso')
    def test_explicit_exclusions_remove_cached_content(self):
        p=self.write('private/a.txt','unicornio');self.index.scan()
        self.index.exclude=[p.parent]
        self.assertEqual(self.index.search('unicornio'),[])
        self.index.scan()
        self.assertEqual(self.index.search('unicornio'),[])
    def test_text_preview_is_bounded_and_does_not_execute(self):
        p=self.write('code.py','raise SystemExit("do not execute")')
        result=preview(dict(path=str(p)),self.base/'preview')
        self.assertIn('do not execute',result['text'])

class DocumentPreviewTests(unittest.TestCase):
    def test_pdf_and_office_content_and_encoded_preview_uri(self):
        import shutil,zipfile
        from universal_index import extract_text
        if not shutil.which('pdftotext') or not shutil.which('pdftoppm'):self.skipTest('poppler unavailable')
        with tempfile.TemporaryDirectory() as d:
            base=Path(d);pdf=base/'My #2 file.pdf'
            content=b'BT /F1 18 Tf 40 180 Td (Hello Universal Search) Tj ET'
            objects=[b'<< /Type /Catalog /Pages 2 0 R >>',b'<< /Type /Pages /Kids [3 0 R] /Count 1 >>',b'<< /Type /Page /Parent 2 0 R /MediaBox [0 0 300 220] /Resources << /Font << /F1 4 0 R >> >> /Contents 5 0 R >>',b'<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>',b'<< /Length '+str(len(content)).encode()+b' >>\nstream\n'+content+b'\nendstream']
            data=b'%PDF-1.4\n';offsets=[0]
            for ident,obj in enumerate(objects,1):
                offsets.append(len(data));data+=str(ident).encode()+b' 0 obj\n'+obj+b'\nendobj\n'
            xref=len(data);data+=b'xref\n0 6\n0000000000 65535 f \n'+b''.join(f'{offset:010d} 00000 n \n'.encode() for offset in offsets[1:])
            data+=b'trailer\n<< /Size 6 /Root 1 0 R >>\nstartxref\n'+str(xref).encode()+b'\n%%EOF\n';pdf.write_bytes(data)
            self.assertIn('Hello Universal Search',extract_text(pdf,pdf.stat().st_size))
            result=preview(dict(path=str(pdf)),base/'cache')
            self.assertTrue(result.get('image','').startswith('file://'))
            doc=base/'test.docx'
            with zipfile.ZipFile(doc,'w') as z:z.writestr('word/document.xml','<document><paragraph>Office searchable text</paragraph></document>')
            self.assertIn('Office searchable text',extract_text(doc,doc.stat().st_size))

class AnswerTests(unittest.TestCase):
    def test_arithmetic_is_bounded_and_never_evaluates_code(self):
        self.assertEqual(calculate('6*(7+8)'),'90')
        self.assertEqual(calculate('sqrt(81) + 2^3'),'17')
        self.assertEqual(calculate('20% of 150'),'30')
        for q in ['__import__("os").system("false")','2**100000000','1/0','(1).__class__','[x for x in []]','NaN','5']:
            self.assertIsNone(calculate(q),q)
    def test_units_temperature_speed_and_volume(self):
        self.assertEqual(convert('20c'),'68 °F')
        self.assertEqual(convert('68 f to c'),'20 °C')
        self.assertAlmostEqual(float(convert('56km').split()[0]),34.79678677)
        self.assertEqual(convert('60 mph'),'96.56064 km/h')
        self.assertEqual(convert('5 gal'),'18.92705892 L')
        self.assertIsNone(convert('5 kg to km'))
    def test_currency_accepts_compact_and_suffix_forms(self):
        self.assertEqual(currency_intent('100$'),(100.,'USD','PEN'))
        self.assertEqual(currency_intent('50€'),(50.,'EUR','PEN'))
        self.assertEqual(currency_intent('100usd'),(100.,'USD','PEN'))
        self.assertEqual(currency_intent('s/100'),(100.,'PEN','USD'))
        self.assertEqual(currency_intent('10pen to 10usd'),(10.,'PEN','USD'))
        self.assertIsNone(currency_intent('2026'))
    def test_currency_amounts_may_be_grouped_for_reading(self):
        for query in ('$100 000','$100.000','$100,000','100 000 usd'):
            self.assertEqual(currency_intent(query),(100000.,'USD','PEN'))
        self.assertEqual(currency_intent('$1.234,50'),(1234.5,'USD','PEN'))
        self.assertEqual(currency_intent('$1,500,000 a eur'),(1500000.,'USD','EUR'))
        self.assertEqual(currency_intent('$2.5'),(2.5,'USD','PEN'))
        self.assertEqual(currency_intent('$12,50'),(12.5,'USD','PEN'))
        self.assertIsNone(currency_intent('$100 00'))
        self.assertEqual(money(520245.3333,'PEN'),'S/ 520,245.33')
        self.assertEqual(money(3121.47,'PEN'),'S/ 3,121.47')
        self.assertEqual(money(900,'USD'),'US$ 900.00')
        self.assertEqual(money(1234.5,'CHF'),'1,234.50 CHF')
        self.assertEqual(money(1500.4,'JPY'),'¥ 1,500')
    def test_currency_requires_recognised_explicit_intent_and_attributes_date(self):
        self.assertEqual(currency_intent('$70'),(70.,'USD','PEN'))
        self.assertEqual(currency_intent('56 euro to pen'),(56.,'EUR','PEN'))
        a=Answers()
        with patch.object(a,'fetch',return_value={'rate':1.2,'date':'2026-10-27'}) as fetch:
            answer=a.answer('56 euro');self.assertEqual(answer['copy'],'67.20 PEN')
            self.assertIn('2026-10-27',answer['provider']);fetch.assert_called_once()
        with patch.object(a,'fetch') as fetch:
            self.assertIsNone(a.answer('my private document'))
            self.assertIsNone(a.answer('56 euro',online=False));fetch.assert_not_called()
    def test_known_timezones_are_offline(self):
        a=Answers()
        with patch.object(a,'fetch') as fetch:
            answer=a.answer('hora en Paris',online=False)
            self.assertEqual(answer['subtitle'],'Paris · Europe/Paris');fetch.assert_not_called()
    def test_network_failure_is_an_explicit_unavailable_result(self):
        a=Answers()
        with patch.object(a,'fetch',side_effect=OSError('offline')):
            self.assertIn('no disponible',a.answer('clima en Londres')['title'])

class SourceTests(unittest.TestCase):
    def test_files_use_gio_mime_detection_and_reveal_keeps_dolphin(self):
        with tempfile.TemporaryDirectory() as d:
            p=Path(d)/'requirements with spaces.md';p.write_text('plain text body')
            source=Sources({});item=dict(source='file',id=str(p),path=str(p))
            with patch('universal_sources.launch') as launch:
                source.activate(item);launch.assert_called_once_with(['gio','open',str(p)])
            with patch('universal_sources.launch') as launch:
                source.activate(item,'reveal');launch.assert_called_once_with(['dolphin','--select',str(p)])
    def test_bookmark_argv_is_literal_and_unknown_source_rejected(self):
        with tempfile.TemporaryDirectory() as d:
            p=Path(d)/'bookmarks';url='https://example.invalid/?x=$(bad)&a=2'
            p.write_text('Example :: '+url+'\n')
            s=Sources(dict(bookmarkFiles=[str(p)]));items=s.bookmarks()
            with patch('universal_sources.launch') as launch:
                s.activate(items[0]);launch.assert_called_once_with(['xdg-open',url])
            with self.assertRaises(ValueError):s.activate(dict(source='arbitrary',path='/etc/passwd'))

    def test_the_colours_action_is_still_found_as_the_theme(self):
        sources=Sources({})
        for query in ('colores','tema','paleta','theme'):
            self.assertEqual([r['id'] for r in sources.get('actions',query,enabled=('actions',))],['theme'],query)
        self.assertEqual([r['id'] for r in sources.get('actions','idioma',enabled=('actions',))],['language'])

    def test_clipboard_pin_toggles_clipse_flag_and_pinned_mode(self):
        with tempfile.TemporaryDirectory() as d:
            history=Path(d)/'clipboard_history.json'
            entries=[dict(value='uno',recorded='2026-11-10 10:00:00',filePath='null',pinned=False),
                     dict(value='dos',recorded='2026-11-10 09:00:00',filePath='null',pinned=True)]
            history.write_text(json.dumps(dict(clipboardHistory=entries)))
            s=Sources({})
            with patch.object(Sources,'clipboard_history',return_value=history):
                items=s.clipboard()
                self.assertEqual([i['pinned'] for i in items],[False,True])
                self.assertEqual([i['text'] for i in s.get('pinned','',enabled=('clipboard',))],['dos'])
                first=items[0]['id']
                # A new copy shifts positions; the id still finds the entry.
                data=json.loads(history.read_text());data['clipboardHistory'].insert(0,dict(value='nuevo',recorded='2026-11-10 11:00:00',filePath='null',pinned=False))
                history.write_text(json.dumps(data))
                self.assertTrue(s.activate(dict(source='clipboard',id=first),'pin'))
                saved=json.loads(history.read_text())['clipboardHistory']
                self.assertEqual([e['pinned'] for e in saved],[False,True,True])
                self.assertFalse(s.activate(dict(source='clipboard',id=first),'pin'))
                with self.assertRaises(ValueError):s.activate(dict(source='clipboard',id='missing'),'pin')
                self.assertEqual(sorted(p.name for p in Path(d).iterdir()),['clipboard_history.json'])


class LiveIndexTests(unittest.TestCase):
    def test_live_create_edit_tags_and_delete(self):
        import threading,time
        from universal_watch import FileWatcher
        with tempfile.TemporaryDirectory() as d:
            root=Path(d)/'files';root.mkdir();index=FileIndex(Path(d)/'cache',[root])
            stop=threading.Event();changed=threading.Event();watcher=FileWatcher(index,changed.set,stop)
            self.assertGreaterEqual(watcher.fd,0)
            index.watch_directory=watcher.add;index.scan()
            thread=threading.Thread(target=watcher.run);thread.start()
            try:
                p=root/'new.md';p.write_text('newcontent')
                self.assertTrue(changed.wait(5));changed.clear()
                self.assertEqual(len(index.search('newcontent')),1)
                p.write_text('changedbody');os.setxattr(p,'user.xdg.tags',b'Test')
                self.assertTrue(changed.wait(5));changed.clear()
                self.assertEqual(len(index.search('changedbody #test')),1)
                p.unlink();self.assertTrue(changed.wait(5))
                self.assertEqual(index.search('changedbody'),[])
            finally:stop.set();thread.join(3)


class WorkerTests(unittest.TestCase):
    def test_json_protocol_previews_latest_results_and_private_files(self):
        import subprocess,threading,queue
        with tempfile.TemporaryDirectory() as d:
            base=Path(d);root=base/'files';root.mkdir();path=root/'a file.md';path.write_text('Protocol preview')
            config=base/'config.json';config.write_text(json.dumps({'roots':[str(root)],'exclude':[]}))
            process=subprocess.Popen([sys.executable,'-u',str(SCRIPTS/'universal-search.py'),'--config',str(config),'--cache',str(base/'cache')],stdin=subprocess.PIPE,stdout=subprocess.PIPE,stderr=subprocess.PIPE,text=True,env=dict(os.environ,HOME=str(base),XDG_CONFIG_HOME=str(base/'config')))
            events=queue.Queue()
            def read():
                for line in process.stdout:events.put(json.loads(line))
            thread=threading.Thread(target=read,daemon=True);thread.start()
            def wait(predicate):
                import time
                deadline=time.monotonic()+8
                while time.monotonic()<deadline:
                    try:event=events.get(timeout=.5)
                    except queue.Empty:continue
                    if predicate(event):return event
                self.fail('Worker response timed out')
            def send(value):process.stdin.write(json.dumps(value)+'\n');process.stdin.flush()
            try:
                wait(lambda e:e['type']=='ready')
                wait(lambda e:e['type']=='index' and e.get('count',0)>=1 and not e.get('indexing'))
                send(dict(action='search',id=1,mode='files',query='ext:md',enabled=['files']))
                result=wait(lambda e:e['type']=='results' and e['id']==1)
                self.assertEqual(result['items'][0]['path'],str(path))
                send(dict(action='preview',id=2,item=result['items'][0]))
                result=wait(lambda e:e['type']=='preview' and e['id']==2)
                self.assertIn('Protocol preview',result['preview']['text'])
                for ident in range(3,13):send(dict(action='search',id=ident,mode='files',query='absent' if ident<12 else 'file',enabled=['files']))
                result=wait(lambda e:e['type']=='results' and e['id']==12)
                self.assertEqual(result['items'][0]['path'],str(path))
                self.assertEqual((base/'cache').stat().st_mode & 0o777,0o700)
                self.assertEqual((base/'cache/files.sqlite3').stat().st_mode & 0o777,0o600)
            finally:
                process.stdin.close();process.wait(timeout=5);thread.join(2)
                process.stdout.close();process.stderr.close()

if __name__=='__main__':unittest.main()
