"""Exercise real image loading, wheel zoom, buttons and bounded panning."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
RUNNER = Path('/usr/lib/qt6/bin/qmltestrunner')

class ImagePreviewTests(unittest.TestCase):
    @unittest.skipUnless(RUNNER.exists(), 'Qt Quick Test unavailable')
    def test_zoom_pan_and_reset(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            (root/'widgets').mkdir(); (root/'core').mkdir(); (root/'panels').mkdir(); (root/'services').mkdir()
            shutil.copyfile(ROOT/'panels/SearchPreview.qml',root/'panels/SearchPreview.qml')
            shutil.copyfile(ROOT/'services/UniversalSearchLogic.js',root/'services/UniversalSearchLogic.js')
            shutil.copyfile(ROOT/'widgets/ImagePreview.qml', root/'widgets/ImagePreview.qml')
            (root/'widgets/DesktopButton.qml').write_text('import QtQuick.Controls\nButton {}\n')
            (root/'core/Appearance.qml').write_text('pragma Singleton\nimport QtQuick\nQtObject {property color card:"black"}\n')
            (root/'core/qmldir').write_text('singleton Appearance 1.0 Appearance.qml\nsingleton Theme 1.0 Theme.qml\nsingleton Language 1.0 Language.qml\n')
            (root/'core/Theme.qml').write_text('pragma Singleton\nimport QtQuick\nQtObject {property color muted:"gray";property color text:"white"}\n')
            (root/'core/Language.qml').write_text('pragma Singleton\nimport QtQuick\nQtObject {function tr(es,en){return en}}\n')
            (root/'picture.svg').write_text('<svg xmlns="http://www.w3.org/2000/svg" width="640" height="320"><rect width="640" height="320" fill="blue"/></svg>')
            (root/'portrait.svg').write_text('<svg xmlns="http://www.w3.org/2000/svg" width="120" height="720"><rect width="120" height="720" fill="red"/></svg>')
            (root/'tst_preview.qml').write_text('''pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import "widgets"
import "panels"
TestCase {
 id:test;name:"ImagePreviewZoom";when:windowShown;visible:true;width:500;height:420
 MouseArea {anchors.fill:parent;onClicked:{} }
 SearchPreview {
  id:pane;width:500;height:420;visible:false
  previewData:({image:Qt.resolvedUrl("picture.svg").toString(),title:"Screenshot"})
 }
 ImagePreview {id:viewer;width:400;height:350;source:Qt.resolvedUrl("picture.svg")}
 function init(){pane.visible=false;viewer.visible=true;viewer.source=Qt.resolvedUrl("picture.svg");tryCompare(viewer,"ready",true);viewer.reset();waitForPolish(viewer);}
 function test_wheel_inside_complete_preview_with_background_mouse_area(){
  viewer.visible=false;pane.visible=true;
  const picture=findChild(pane,"image-preview-picture");
  const zoomViewer=picture.parent.parent.parent;
  tryCompare(zoomViewer,"ready",true);waitForPolish(pane);
  const viewport=findChild(pane,"image-preview-viewport");
  mouseWheel(viewport,viewport.width/2,viewport.height/2,0,120);
  tryCompare(zoomViewer,"zoom",1.2);
  mouseWheel(viewport,viewport.width/2,viewport.height/2,0,-120);
  tryCompare(zoomViewer,"zoom",1);
 }
 function test_buttons_and_fit(){
  const plus=findChild(viewer,"image-zoom-in");const minus=findChild(viewer,"image-zoom-out");
  verify(!minus.enabled);mouseClick(plus);compare(viewer.zoom,1.25);verify(minus.enabled);
  mouseClick(minus);compare(viewer.zoom,1);mouseClick(plus);
  mouseClick(findChild(viewer,"image-zoom-fit"));compare(viewer.zoom,1);
 }
 function test_wheel_zoom_and_pointer_anchor(){
  const view=findChild(viewer,"image-preview-viewport");
  mouseWheel(view,100,view.height/2,0,120);tryVerify(()=>viewer.zoom>1);
  const before=(view.contentX+100-Math.max(0,(view.width-viewer.imageWidth)/2))/viewer.imageWidth;
  mouseWheel(view,100,view.height/2,0,120);wait(20);
  const after=(view.contentX+100-Math.max(0,(view.width-viewer.imageWidth)/2))/viewer.imageWidth;
  verify(Math.abs(before-after)<0.001,JSON.stringify({before:before,after:after,x:view.contentX,w:viewer.imageWidth,zoom:viewer.zoom}));
 }
 function test_wheel_up_increases_down_decreases(){
  const view=findChild(viewer,"image-preview-viewport");
  mouseWheel(view,200,150,0,120);tryCompare(viewer,"zoom",1.2);
  mouseWheel(view,200,150,0,-120);tryCompare(viewer,"zoom",1);
  // Natural scrolling reverses the delivered delta; undo it for zoom direction.
  viewer.wheelZoom(-120,true,200,150);compare(viewer.zoom,1.2);
  viewer.wheelZoom(120,true,200,150);compare(viewer.zoom,1);
 }
 function test_pan_clamps_and_zoom_limits(){
  const view=findChild(viewer,"image-preview-viewport");
  viewer.setZoom(100);compare(viewer.zoom,8);verify(view.contentX>=0);verify(view.contentY>=0);
  const initialX=view.contentX;const initialY=view.contentY;
  mousePress(view,300,220);mouseMove(view,260,180,40);mouseMove(view,160,100,80);mouseRelease(view,160,100);
  verify(view.contentX>initialX);verify(view.contentY>initialY);
  viewer.setZoom(0);compare(viewer.zoom,1);compare(view.contentX,0);compare(view.contentY,0);
  verify(!view.interactive);
 }
 function test_source_hide_and_resize_reset(){
  viewer.setZoom(3);viewer.source=Qt.resolvedUrl("portrait.svg");tryCompare(viewer,"ready",true);compare(viewer.zoom,1);
  viewer.setZoom(3);viewer.visible=false;compare(viewer.zoom,1);viewer.visible=true;
  viewer.setZoom(3);viewer.width=350;compare(viewer.zoom,1);viewer.width=400;
 }
}
''')
            result = subprocess.run([str(RUNNER), '-input', str(root/'tst_preview.qml')],
                env={**os.environ,'QT_QPA_PLATFORM':'offscreen'},capture_output=True,text=True,timeout=30)
            self.assertEqual(result.returncode,0,result.stdout+result.stderr)

if __name__ == '__main__':
    unittest.main()
