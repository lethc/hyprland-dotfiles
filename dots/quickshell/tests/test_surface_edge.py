"""Render real edge/material components against matching light/dark backdrops."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ROOT=Path(__file__).resolve().parents[1]
RUNNER=Path('/usr/lib/qt6/bin/qmltestrunner')

class SurfaceEdgeTests(unittest.TestCase):
    @unittest.skipUnless(RUNNER.exists(),'Qt Quick Test unavailable')
    def test_neutral_rim_fades_inward_without_covering_content_or_input(self):
        from PIL import Image
        with tempfile.TemporaryDirectory() as directory:
            root=Path(directory)
            (root/'widgets').mkdir();(root/'core').mkdir()
            for name in ['SurfaceEdge','GlassSurface']:
                shutil.copyfile(ROOT/'widgets'/f'{name}.qml',root/'widgets'/f'{name}.qml')
            (root/'core/qmldir').write_text('singleton Theme 1.0 Theme.qml\nsingleton Appearance 1.0 Appearance.qml\nsingleton DesktopStyle 1.0 DesktopStyle.qml\n')
            (root/'core/DesktopStyle.qml').write_text('pragma Singleton\nimport QtQuick\nQtObject{property bool kali:false;property bool deepin:false}')
            (root/'core/Theme.qml').write_text('''pragma Singleton
import QtQuick
QtObject {
 property string mode:"dark"
 readonly property color background:mode==="light"?"#f5f5f7":"#16171a"
 readonly property color text:mode==="light"?"#202124":"#f2f3f5"
}''')
            (root/'core/Appearance.qml').write_text('''pragma Singleton
import QtQuick
QtObject {
 property int panelRadius:20
 readonly property color panel:Qt.rgba(Theme.background.r,Theme.background.g,Theme.background.b,.78)
 property color hairline:"transparent"
}''')
            (root/'tst_edge.qml').write_text('''pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import "core"
import "widgets"
TestCase {
 id:test;name:"SurfaceEdgeContrast";when:windowShown;visible:true
 width:720;height:320
 property int clicks:0
 Rectangle{anchors.fill:parent;color:Theme.background;z:-1}
 Text{x:20;y:12;text:Theme.mode==="light"?"Light: matching backdrop":"Dark: matching backdrop";color:Theme.text;font.pixelSize:14}
 GlassSurface {
  id:panel;x:20;y:44;width:240;height:136
  MouseArea{anchors.fill:parent;onClicked:test.clicks++}
  Text{x:24;y:20;text:"Panel";color:Theme.text;font.pixelSize:16}
  Rectangle{x:100;y:55;width:28;height:28;color:"#26ba71"}
 }
 Rectangle {
  x:300;y:44;width:380;height:80;radius:18;color:Appearance.panel
  SurfaceEdge{id:notificationEdge;anchors.fill:parent;radius:parent.radius}
  Text{x:24;y:20;text:"Notification / Notificación";color:Theme.text;font.pixelSize:16}
 }
 Rectangle {
  x:300;y:160;width:240;height:72;radius:36;color:Appearance.panel
  SurfaceEdge{anchors.fill:parent;radius:parent.radius}
  Text{x:24;y:24;text:"Control";color:Theme.text;font.pixelSize:16}
 }
 Rectangle {
  x:580;y:160;width:72;height:72;radius:36;color:Appearance.panel
  SurfaceEdge{anchors.fill:parent;radius:parent.radius}
 }
 function test_paint_and_input(){
  Theme.mode="dark";wait(200);grabImage(test).save("dark.png");
  mouseClick(panel,120,60);compare(clicks,1);compare(notificationEdge.enabled,false);
  Theme.mode="light";wait(200);grabImage(test).save("light.png");
  mouseClick(panel,120,60);compare(clicks,2);
 }
}''')
            result=subprocess.run([str(RUNNER),'-input',str(root/'tst_edge.qml')],cwd=root,env={**os.environ,'QT_QPA_PLATFORM':'offscreen'},capture_output=True,text=True,timeout=20)
            self.assertEqual(result.returncode,0,result.stdout+result.stderr)
            for mode in ['dark','light']:
                with self.subTest(mode=mode):
                    im=Image.open(root/f'{mode}.png').convert('RGB')
                    background=im.getpixel((10,110))
                    border=im.getpixel((20,112))
                    inner=im.getpixel((24,112))
                    centre=im.getpixel((80,130))
                    delta=lambda color:sum(abs(color[i]-background[i]) for i in range(3))
                    self.assertGreater(delta(border),35)
                    self.assertLess(delta(inner),delta(border)/3)
                    self.assertLess(delta(centre),5)
                    self.assertEqual(im.getpixel((135,110)),(38,186,113))
                    self.assertLess(delta(im.getpixel((20,44))),5)
                    self.assertEqual(border[0]>background[0],mode=='dark')
                    if os.environ.get('QS_EDGE_QA_DIR'):
                        target=Path(os.environ['QS_EDGE_QA_DIR']);target.mkdir(parents=True,exist_ok=True)
                        shutil.copyfile(root/f'{mode}.png',target/f'{mode}.png')

if __name__=='__main__':unittest.main()
