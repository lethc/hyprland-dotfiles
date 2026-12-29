"""Translator fallback: hedged requests, cool-downs, cache and keys."""
import json
from pathlib import Path
import sys
import tempfile
import threading
import time
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'scripts'))
import universal_translate as tr  # noqa: E402


def fake(result=None, delay=0.0, error=None, calls=None):
    def provider(text, source, target, keys):
        if calls is not None:
            calls.append(text)
        if delay:
            time.sleep(delay)
        if error:
            raise error
        return result or f'{text}->{target}', source if source != 'auto' else 'es'
    return provider


class FallbackTests(unittest.TestCase):
    def translator(self, providers, **kwargs):
        return tr.Translator(None, providers=providers, hedge=kwargs.pop('hedge', .1), budget=kwargs.pop('budget', 2), **kwargs)

    def test_a_failing_provider_falls_through_and_cools_down(self):
        calls = []
        t = self.translator([('google', 'Google', fake(error=OSError('429'), calls=calls)),
                             ('mymemory', 'MyMemory', fake('hello'))])
        result = t.translate('hola', 'es', 'en')
        self.assertEqual((result['text'], result['provider']), ('hello', 'MyMemory'))
        self.assertIn('google', t.status())
        # While cooling down, Google is tried only after the healthy provider.
        result = t.translate('adiós', 'es', 'en')
        self.assertEqual(result['provider'], 'MyMemory')
        self.assertEqual(calls, ['hola'])

    def test_a_stalled_provider_does_not_block_the_answer(self):
        t = self.translator([('google', 'Google', fake('slow', delay=1.5)), ('apertium', 'Apertium', fake('fast'))], hedge=.15)
        started = time.monotonic()
        result = t.translate('hola', 'es', 'en')
        self.assertEqual(result['provider'], 'Apertium')
        self.assertLess(time.monotonic() - started, 1.0)

    def test_cache_and_success_resets_health(self):
        calls = []
        t = self.translator([('google', 'Google', fake(calls=calls))])
        t.mark('google', False)
        self.assertTrue(t.translate('uno', 'es', 'en'))
        self.assertEqual(t.status(), {})
        again = t.translate('uno', 'es', 'en')
        self.assertTrue(again['cached'])
        self.assertEqual(calls, ['uno'])

    def test_everything_down_reports_an_error_within_budget(self):
        t = self.translator([('google', 'Google', fake(error=OSError('down'))), ('lingva', 'Lingva', fake(delay=5))], budget=.6)
        started = time.monotonic()
        with self.assertRaises(tr.TranslationError) as caught:
            t.translate('hola', 'es', 'en')
        self.assertLess(time.monotonic() - started, 1.5)
        self.assertIn('Google', str(caught.exception))

    def test_empty_text_and_bad_languages(self):
        t = self.translator([('google', 'Google', fake())])
        self.assertIsNone(t.translate('   ', 'es', 'en'))
        with self.assertRaises(tr.TranslationError):
            t.translate('hola', 'es', 'auto')
        with self.assertRaises(tr.TranslationError):
            t.translate('hola', 'xx', 'en')

    def test_keyed_providers_need_their_key(self):
        with tempfile.TemporaryDirectory() as directory:
            keys = Path(directory) / 'translator.json'
            t = tr.Translator(keys)
            ids = [p[0] for p in t.available(t.keys())]
            self.assertNotIn('microsoft', ids)
            self.assertNotIn('deepl', ids)
            keys.write_text(json.dumps({'microsoftKey': 'k', 'deeplKey': 'k:fx'}))
            ids = [p[0] for p in t.available(t.keys())]
            self.assertIn('microsoft', ids)
            self.assertIn('deepl', ids)
            self.assertEqual(ids[0], 'google')


class SameLanguageTests(unittest.TestCase):
    def make(self, table):
        def provider(text, source, target, keys):
            detected = 'en' if source == 'auto' else source
            return table.get((text, detected, target), text), detected
        return tr.Translator(None, providers=[('google', 'Google', provider)], hedge=.1, budget=2)

    def test_misdetected_word_is_read_as_the_other_language(self):
        t = self.make({('gato', 'es', 'en'): 'cat'})
        result = t.translate('gato', 'auto', 'en')
        self.assertEqual((result['text'], result['detected'], result['switched']), ('cat', 'es', 'misdetected'))

    def test_text_already_in_the_target_goes_the_other_way(self):
        t = self.make({('hello', 'en', 'es'): 'hola'})
        result = t.translate('hello', 'auto', 'en')
        self.assertEqual((result['text'], result['target'], result['switched']), ('hola', 'es', 'reversed'))

    def test_fixed_pair_reverses_text_already_in_the_target(self):
        t = self.make({('gato', 'es', 'en'): 'cat'})
        result = t.translate('gato', 'en', 'es')
        self.assertEqual((result['text'], result['target'], result['switched']), ('cat', 'en', 'reversed'))

    def test_fixed_pair_with_a_real_translation_is_left_alone(self):
        t = self.make({('cat', 'en', 'es'): 'gato'})
        self.assertNotIn('switched', t.translate('cat', 'en', 'es'))


class HelperTests(unittest.TestCase):
    def test_guess_language(self):
        self.assertEqual(tr.guess_language('¿Dónde está la estación?'), 'es')
        self.assertEqual(tr.guess_language('the house is on the hill'), 'en')
        self.assertEqual(tr.guess_language('la casa de mi madre'), 'es')

    def test_apertium_refuses_unsupported_pairs(self):
        with self.assertRaises(tr.TranslationError):
            tr.apertium('hola', 'es', 'ja', {})

    def test_launcher_leaves_the_translation_reachable(self):
        source = (ROOT / 'panels/AppLauncher.qml').read_text()
        # The empty results list sat above the translation and took the mouse.
        results = source[source.index('id:results'):source.index('model:launcher.matches', source.index('id:results'))]
        self.assertIn('!launcher.translating', results)
        # Index refreshes must not re-translate (it reset the selection).
        self.assertIn('onTriggered:if (!launcher.translating && !launcher.dictionaryMode) launcher.refresh()', source)
        pane = (ROOT / 'panels/TranslatePane.qml').read_text()
        self.assertIn('interactive: false', pane)

    def test_qml_language_list_matches_python(self):
        import re
        source = (ROOT / 'services/UniversalSearchState.qml').read_text()
        names = json.loads(re.search(r'property var languageNames: \((\{.*?\})\)', source).group(1))
        self.assertEqual(names, {k: list(v) for k, v in tr.LANGUAGES.items()})

    def test_every_language_has_two_names(self):
        for code, names in tr.LANGUAGES.items():
            self.assertEqual(len(names), 2, code)
        self.assertEqual(tr.languages(True)[1], {'value': 'es', 'label': 'Spanish'})


RUNNER = Path('/usr/lib/qt6/bin/qmltestrunner')


@unittest.skipUnless(RUNNER.exists(), 'Qt Quick Test unavailable')
class PaneTests(unittest.TestCase):
    def test_pane_states(self):
        import os
        import shutil
        import subprocess
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            for folder in ('core', 'panels', 'widgets'):
                (root / folder).mkdir()
            shutil.copyfile(ROOT / 'panels/TranslatePane.qml', root / 'panels/TranslatePane.qml')
            shutil.copyfile(ROOT / 'widgets/DesktopButton.qml', root / 'widgets/DesktopButton.qml')
            (root / 'widgets/SurfaceEdge.qml').write_text('import QtQuick\nItem{property real radius;property real strength}')
            stubs = {
                'Theme': 'property color accent:"#36f";property color text:"#eee";property color muted:"#999";property color red:"red";property color border:"#444";readonly property color onAccent:Qt.rgba(1,1,1,1);property color pressed:"#25d";property color accentHover:"#47f"',
                'Appearance': 'property color selection:"#223";property color hover:"#333";property color pressed:"#444";property color control:"#222";property color hairline:"#555";property color menuAccentInk:"white";property int controlRadius:6',
                'DesktopStyle': 'property bool kali:false;property bool deepin:false',
                'Language': 'property bool english:false;function tr(a,b){return english?b:a}',
            }
            for name, body in stubs.items():
                (root / 'core' / f'{name}.qml').write_text('pragma Singleton\nimport QtQuick\nQtObject{' + body + '}')
            (root / 'core/qmldir').write_text(''.join(f'singleton {n} 1.0 {n}.qml\n' for n in stubs))
            (root / 'tst_pane.qml').write_text('''import QtQuick
import QtTest
import "panels"
TestCase {
 id:t;name:"TranslatePane";when:windowShown;visible:true;width:700;height:300
 QtObject{id:store;property var translation:null;property bool translating:false;property string translationError:"";property string translateTo:"en";property var languageNames:({es:["Español","Spanish"],en:["Inglés","English"]})}
 TranslatePane{id:pane;anchors.fill:parent;universal:store}
 SignalSpy{id:copied;target:pane;signalName:"copyRequested"}
 function test_states(){
  pane.source="";verify(!findChild(pane,"translate-result").visible);
  pane.source="hola";store.translating=true;compare(findChild(pane,"translate-status").text,"Traduciendo…");
  store.translating=false;store.translation={text:"hello",source:"auto",detected:"es",target:"en",provider:"Google",cached:true};
  compare(findChild(pane,"translate-result").text,"hello");
  verify(findChild(pane,"translate-status").text.indexOf("Google · en caché")>0);
  mouseClick(findChild(pane,"translate-copy"));compare(copied.count,1);compare(copied.signalArguments[0][0],"hello");
  pane.showCopied();compare(findChild(pane,"translate-status").text,"✓ Traducción copiada");compare(findChild(pane,"translate-copy").text,"check");
  tryCompare(pane,"copied",false,3000);
  // Part of the translation can be selected with the mouse.
  store.translation={text:"hello wonderful world",source:"es",detected:"es",target:"en",provider:"Google",cached:false};
  const result=findChild(pane,"translate-result");wait(50);
  const auto=[];pane.selectionCopyRequested.connect(t=>auto.push(t));
  mouseDrag(result,2,result.height/2,60,0);
  // Releasing the mouse copies the selection without any key or button.
  tryVerify(()=>auto.length===1,1000);compare(auto[0],result.selectedText);
  verify(result.selectedText.length>0,"selection");verify(result.selectedText.length<21);
  compare(pane.copyText,result.selectedText);verify(Qt.colorEqual(result.selectionColor,"#36f"));
  pane.showCopied();compare(findChild(pane,"translate-status").text,"✓ Selección copiada");
  result.deselect();compare(pane.copyText,"hello wonderful world");
  const typed=[];pane.typed.connect(t=>typed.push(t));result.forceActiveFocus();keyClick(Qt.Key_A);compare(typed,["a"]);
  store.translation=null;store.translationError="Google: HTTPError";verify(findChild(pane,"translate-status").text.startsWith("No se pudo traducir"));
 }
}
''')
            result = subprocess.run([str(RUNNER), '-input', str(root / 'tst_pane.qml')], capture_output=True, text=True,
                                    env={**os.environ, 'QT_QPA_PLATFORM': 'offscreen'}, timeout=60)
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)


if __name__ == '__main__':
    unittest.main()
