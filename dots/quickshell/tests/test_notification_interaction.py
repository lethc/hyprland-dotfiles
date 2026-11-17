"""Exercise real Qt mouse routing, without a server or the user's history."""
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
RUNNER = Path('/usr/lib/qt6/bin/qmltestrunner')

class NotificationInteractionTests(unittest.TestCase):
    @unittest.skipUnless(RUNNER.exists(), 'Qt Quick Test is unavailable')
    def test_group_header_body_actions_and_dismiss_buttons(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            (root/'panels').mkdir(); (root/'core').mkdir(); (root/'widgets').mkdir()
            (root/'widgets/SurfaceEdge.qml').write_text((ROOT/'widgets/SurfaceEdge.qml').read_text())
            # Quickshell embeds its QML module in qs. These tests use only its
            # palette/language boundary; the notification components themselves
            # are copied directly, including all mouse handlers and stacking.
            for name in ['NotificationCard', 'NotificationGroup']:
                source = (ROOT/'modules/notifications'/f'{name}.qml').read_text()
                source = source.replace('import Quickshell\n','').replace('"../../core"','"../core"').replace('"../../widgets"','"../widgets"')
                (root/'panels'/f'{name}.qml').write_text(source)
            (root/'panels/RelativeTime.js').write_text((ROOT/'modules/notifications/RelativeTime.js').read_text())
            (root/'panels/NotificationIcons.js').write_text((ROOT/'modules/notifications/NotificationIcons.js').read_text())
            (root/'core/qmldir').write_text('singleton Theme 1.0 Theme.qml\nsingleton Appearance 1.0 Appearance.qml\nsingleton Language 1.0 Language.qml\nsingleton DesktopStyle 1.0 DesktopStyle.qml\n')
            (root/'core/DesktopStyle.qml').write_text('pragma Singleton\nimport QtQuick\nQtObject {property bool kali:false;property bool deepin:false}')
            colors = dict(border='#43495a',text='#eeeeee', muted='#aaaaaa', accent='#80b0ff', surface='#242424')
            (root/'core/Theme.qml').write_text('pragma Singleton\nimport QtQuick\nQtObject {\n'+''.join(f'property color {key}: "{value}"\n' for key,value in colors.items())+'function themedIcon(name) { return name; } function alpha(color,opacity) { return Qt.rgba(color.r,color.g,color.b,opacity); }\n}')
            (root/'core/Appearance.qml').write_text('pragma Singleton\nimport QtQuick\nQtObject {'+''.join(f'property color {name}: "#303030";\n' for name in ['panel','notification','control','hover','pressed','selection'])+'property color menuAccentInk: "white";}')
            (root/'core/Language.qml').write_text('pragma Singleton\nimport QtQuick\nQtObject { property bool english: false; function t(value) { return value; } }')
            (root/'tst_notifications.qml').write_text('''
pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import "panels"
import "core"
TestCase {
    id: tests
    name: "NotificationInteraction"
    width: 500; height: 900; visible: true
    when: windowShown
    property var card
    property int toggles: 0
    property int actions: 0
    property int recordDismisses: 0
    property int groupDismisses: 0
    QtObject {
        id: hub
        function dismissRecord(record) { tests.recordDismisses++; }
        function dismissGroup(records) { tests.groupDismisses++; }
    }
    Component {
        id: fixture
        NotificationGroup {
            width: 420
            hub: hub
            group: ({key:"test",name:"Test app",items:[
                {key:"one",appName:"Test app",summary:"First",body:"Body",appIcon:"",image:"",actions:[{text:"Action",invoke:()=>tests.actions++}]},
                {key:"two",appName:"Test app",summary:"Second",body:"Body",appIcon:"",image:"",actions:[]}
            ]})
            onToggleRequested: { tests.toggles++; expanded=!expanded; }
        }
    }
    function init() {
        DesktopStyle.kali=false;
        toggles=0;actions=0;recordDismisses=0;groupDismisses=0;
        card=createTemporaryObject(fixture,tests);
        verify(card!==null);wait(30);
    }
    function test_body_expands_same_group_and_header_collapses() {
        mouseClick(card,40,80);
        compare(toggles,1);compare(card.expanded,true);
        waitForRendering(card);
        mouseClick(card,40,18);
        compare(toggles,2);compare(card.expanded,false);
    }
    function test_collapsed_header_expands_same_group() {
        mouseClick(card,40,18);
        compare(toggles,1);compare(card.expanded,true);
    }
    function test_action_does_not_toggle_or_dismiss() {
        const target=findChild(card,"notification-action");verify(target!==null);
        mouseClick(target,target.width/2,target.height/2);
        compare(actions,1);compare(toggles,0);compare(recordDismisses,0);compare(groupDismisses,0);
    }
    function test_kali_action_is_flat_and_preserves_invocation() {
        DesktopStyle.kali=true;
        const target=findChild(card,"notification-action"),button=target.parent;
        compare(button.radius,4);compare(button.border.width,1);
        verify(!button.children.find(child=>child.strength!==undefined).visible);
        mouseMove(target,target.width/2,target.height/2);tryCompare(target,"containsMouse",true);
        compare(button.color,Theme.accent);
        compare(button.children.find(child=>child.text==="Action").color,Appearance.menuAccentInk);
        mouseClick(target,target.width/2,target.height/2);
        compare(actions,1);compare(toggles,0);compare(recordDismisses,0);
    }
    function test_single_close_does_not_toggle_or_clear_group() {
        const target=findChild(card,"notification-dismiss");verify(target!==null);
        mouseClick(target,target.width/2,target.height/2);
        // The card slides away and closes its gap before the record goes.
        compare(recordDismisses,0);
        tryCompare(tests,"recordDismisses",1,1000);compare(groupDismisses,0);compare(toggles,0);
    }
    function test_group_close_does_not_toggle_or_dismiss_one() {
        const target=findChild(card,"notification-group-dismiss");verify(target!==null);
        mouseClick(target,target.width/2,target.height/2);
        compare(groupDismisses,0);verify(card.leaving);
        tryCompare(tests,"groupDismisses",1,1000);compare(recordDismisses,0);compare(toggles,0);
        compare(card.shownHeight,0);
    }
    function test_expanding_animates_height_and_staggers_cards() {
        wait(50);
        const collapsed=card.height;
        mouseClick(card,40,18);compare(card.expanded,true);
        const content=findChild(card,"notification-group-header").parent;
        wait(40);
        verify(card.height>collapsed && card.height<content.implicitHeight-1,"the group grows instead of jumping");
        tryVerify(()=>Math.abs(card.height-content.implicitHeight)<1,1000);
        const cards=[];for(const child of content.children) if(child.notification!==undefined) cards.push(child);
        compare(cards.length,2);tryCompare(cards[1],"opacity",1,1000);
    }
}
''')
            result=subprocess.run([str(RUNNER),'-input',str(root/'tst_notifications.qml')],
                capture_output=True,text=True,timeout=20,
                env=dict(os.environ,QT_QPA_PLATFORM='offscreen'))
            self.assertEqual(result.returncode,0,result.stdout+result.stderr)

if __name__=='__main__':unittest.main()
