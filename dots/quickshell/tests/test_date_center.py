"""Render the real combined UI under Qt, without a server or private history."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
RUNNER = Path('/usr/lib/qt6/bin/qmltestrunner')

class DateCenterTests(unittest.TestCase):
    @unittest.skipUnless(RUNNER.exists(), 'Qt Quick Test is unavailable')
    def test_notification_and_calendar_tabs_each_use_the_whole_height(self):
        with tempfile.TemporaryDirectory() as directory:
            root=Path(directory)
            for folder in ['notifications','core','panels','widgets']:
                (root/folder).mkdir()
            for name in ['NotificationCard','NotificationGroup','NotificationCenter']:
                source=(ROOT/'modules/notifications'/f'{name}.qml').read_text()
                source=source.replace('import Quickshell\n','').replace('"../../core"','"../core"').replace('"../../widgets"','"../widgets"').replace('"../../panels"','"../panels"')
                (root/'notifications'/f'{name}.qml').write_text(source)
            (root/'notifications/RelativeTime.js').write_text((ROOT/'modules/notifications/RelativeTime.js').read_text())
            (root/'notifications/NotificationIcons.js').write_text((ROOT/'modules/notifications/NotificationIcons.js').read_text())
            (root/'panels/ClockMenu.qml').write_text((ROOT/'panels/ClockMenu.qml').read_text().replace('import Quickshell\n',''))
            # Substitute only native surface/clock boundaries. Geometry, delegates,
            # scrolling, calendar selection and mouse handlers remain production QML.
            (root/'notifications/PopupWindow.qml').write_text('''import QtQuick
Item {
 width: implicitWidth; height: implicitHeight
 property color color: "transparent"
 property bool grabFocus: false
 property QtObject mask
 property Anchor anchor: Anchor {}
}''')
            (root/'notifications/Anchor.qml').write_text('import QtQuick\nQtObject { property var window; property rect rect: Qt.rect(0,0,0,0) }')
            for name in ['PopupWindow.qml','Anchor.qml']:
                shutil.copyfile(root/'notifications'/name, root/'panels'/name)
            (root/'notifications/Region.qml').write_text('''import QtQuick
QtObject { property Item item; default property list<QtObject> regions }''')
            source=(ROOT/'panels/CalendarContent.qml').read_text().replace('import Quickshell\n','')
            source=source.replace('''SystemClock {
        id: today

        precision: SystemClock.Minutes
    }''','''QtObject { id: today; readonly property date date: new Date(2026,9,28,16,0) }''')
            self.assertNotIn('SystemClock',source)
            (root/'panels/CalendarContent.qml').write_text(source)
            shutil.copyfile(ROOT/'panels/CalendarAgenda.qml', root/'panels/CalendarAgenda.qml')
            for folder in ['services','modules/tasks']:
                (root/folder).mkdir(parents=True)
            shutil.copyfile(ROOT/'services/TickTickAgenda.js', root/'services/TickTickAgenda.js')
            for name in ['TaskField.qml','TaskTime.js']:
                shutil.copyfile(ROOT/'modules/tasks'/name, root/'modules/tasks'/name)
            for widget in ['SurfaceEdge','GlassSurface','ChoiceChip','DesktopButton','MenuSurface','FooterChip','ControlToolTip']:
                (root/'widgets'/f'{widget}.qml').write_text((ROOT/'widgets'/f'{widget}.qml').read_text())
            (root/'core/qmldir').write_text('singleton Theme 1.0 Theme.qml\nsingleton Appearance 1.0 Appearance.qml\nsingleton Language 1.0 Language.qml\nsingleton AppearanceSettings 1.0 AppearanceSettings.qml\nsingleton DesktopStyle 1.0 DesktopStyle.qml\n')
            (root/'core/DesktopStyle.qml').write_text('''pragma Singleton
import QtQuick
QtObject {
 property bool deepin: false; property bool kali: false; property bool i3: false; property bool bottom: false
 property var i3Colors: ({})
 function popupY(barHeight, height, gap) { return barHeight + gap; }
}''')
            # The animated surface and its reveal are native-window behaviour.
            shutil.copyfile(root/'notifications/PopupWindow.qml', root/'widgets/AnimatedPopup.qml')
            (root/'widgets/Anchor.qml').write_text((root/'notifications/Anchor.qml').read_text())
            (root/'widgets/BarReveal.qml').write_text('import QtQuick\nItem { property bool shown; property Item target }')
            (root/'core/Theme.qml').write_text('''pragma Singleton
import QtQuick
QtObject {
 property color text: "#eeeeee"; property color muted: "#aeb5c2"
 property color accent: "#78abff"; property color surface: "#26282e"
 property color red: "#ff6478"; property color orange: "#ffb454"; property color blue: "#78abff"
 property color background: "#16171a"
 readonly property color onAccent: Qt.rgba(.07,.07,.07,1)
 property color accentHover: accent; property color pressed: "#3d4e64"
 function alpha(c,a) { return Qt.rgba(c.r,c.g,c.b,a); }
}''')
            (root/'core/Appearance.qml').write_text('''pragma Singleton
import QtQuick
QtObject {
 property int panelRadius: 20; property int controlRadius: 9
 property color panel: "#e616171a"; property color notification: "#c416171a"
 property color control: "#25282d"; property color hover: "#343840"
 property color selection: "#334868"; property color pressed: "#3b414b"
 property color divider: "#35383d"; property color hairline: "#4a4c50"
 property color sheen: "#303237"
}''')
            (root/'core/ClockFormat.js').write_text((ROOT/'core/ClockFormat.js').read_text())
            (root/'core/AppearanceSettings.qml').write_text('''pragma Singleton
import QtQuick
import "ClockFormat.js" as Clock
QtObject {
 property var snapshot: ({webSearchEngine:"y"})
 readonly property var clock: Clock.settings(snapshot)
 property bool ready: true
 property string error: ""
 function setClockOption(key,value) { const next=Clock.validChange(snapshot,key,value);if(next) snapshot=next; }
}''')
            (root/'core/Language.qml').write_text('''pragma Singleton
import QtQuick
QtObject {
 property bool english: false; property var locale: Qt.locale("es_PE")
 function t(value) { return value; }
 function tr(es,en) { return english ? en : es; }
}''')
            qml='''pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import "notifications"
import "panels"
import "core"
TestCase {
 id: tests; name: "CombinedDateCenter"; width: 500; height: 1100
 visible: true; when: windowShown
 QtObject {
  id: screenInfo; property int height: 768; property int width: 1366
 }
 QtObject {
  id: bar; property int height: 24; property int width: 1366
  property var screen: screenInfo
  property var ticktick: null
 }
 QtObject {
  id: tick
  property bool needsToken: false; property string error: ""
  property bool saving: false; property bool loading: false
  property int refreshes: 0
  property var calls: []
  property var scheduled: [
   {id:"timed",projectId:"p",projectName:"Casa",title:"Limpiar",priority:5,allDay:false,date:"2026-10-28",endDate:"2026-10-28",time:"15:00",until:"",overdue:false},
   {id:"span",projectId:"p",projectName:"Casa",title:"Viaje",priority:0,allDay:true,date:"2026-10-28",endDate:"2026-10-30",time:"",until:"",overdue:false},
   {id:"late",projectId:"p",projectName:"Casa",title:"Pagar",priority:0,allDay:true,date:"2026-10-20",endDate:"2026-10-20",time:"",until:"",overdue:true}]
  function refresh() { refreshes += 1 }
  function mutate(action,payload) { calls = calls.concat([{action:action,payload:payload}]) }
 }
 QtObject {
  id: hub
  property bool quiet: false; property var toastIds: []
  property string dateTab: "notifications"
  property real now: Date.now()
  readonly property var groups: [
   {key:"notes",name:"Notas",items:[
    {key:"a",timestamp:now-14*60000,appName:"Notas",appIcon:"",summary:"Atajo de teclado asignado",body:"El atajo ya está disponible para la aplicación.",actions:[]},
    {key:"b",timestamp:now-30*60000,appName:"Notas",appIcon:"",summary:"Documento guardado",body:"Los cambios se guardaron correctamente.",actions:[]}]},
   {key:"downloads",name:"Descargas",items:[
    {key:"c",timestamp:now-2*3600000,appName:"Descargas",appIcon:"",summary:"Descarga completada",body:"Tu archivo ya está disponible.",actions:[]}]},
   {key:"calendar",name:"Calendario",items:[
    {key:"d",timestamp:now-3*3600000,appName:"Calendario",appIcon:"",summary:"Recordatorio",body:"Revisar las tareas pendientes.",actions:[]}]}]
  readonly property var history: groups.reduce((items,g)=>items.concat(g.items),[])
  function dismissRecord(record) {}
  function dismissGroup(records) {}
  property int cleared: 0
  function clear() { cleared += 1 }
 }
 NotificationCenter { id: center; barWindow: bar; hub: hub }
 ClockMenu { id: clockMenu; barWindow: bar }
 function init() { AppearanceSettings.snapshot={webSearchEngine:"y"};hub.quiet=false;hub.dateTab="notifications";clockMenu.visible=false;bar.ticktick=null;tick.calls=[];center.visible=true;center.expandedKeys=[];waitForRendering(center); }
 function test_notifications_reach_from_the_top_to_the_bar() {
  screenInfo.height=768; waitForRendering(center);
  const calendar=findChild(center,"date-center-calendar");
  const list=findChild(center,"notification-history-list");
  const bar=findChild(center,"date-center-bar");
  verify(calendar!==null); verify(list!==null); verify(bar!==null);
  compare(center.tab,"notifications");
  verify(!calendar.visible);
  compare(bar.y+bar.height,center.height);
  compare(list.y,0);
  compare(list.height,bar.y-12);
  const badge=findChild(center,"date-center-count");
  verify(badge.visible); compare(badge.children[0].text,"4");
  center.toggleGroup("notes"); waitForRendering(center);
  compare(list.height,bar.y-12);
  grabImage(center).save("SMALL_IMAGE");
 }
 function test_calendar_tab_fills_the_panel_and_is_remembered() {
  screenInfo.height=1080; waitForRendering(center);
  const calendar=findChild(center,"date-center-calendar");
  const list=findChild(center,"notification-history-list");
  const bar=findChild(center,"date-center-bar");
  mouseClick(findChild(center,"date-center-tab-calendar"));
  compare(center.tab,"calendar");
  verify(calendar.visible); verify(!list.visible); verify(bar.visible);
  compare(calendar.y,0);
  compare(calendar.height,bar.y-12);
  verify(calendar.height>900);
  calendar.view="Week"; waitForRendering(center);
  const last=findChild(calendar,"week-row-6");
  const bottom=last.mapToItem(calendar,0,last.height).y;
  verify(bottom>calendar.height-80); verify(bottom<calendar.height);
  calendar.view="Month";
  grabImage(center).save("LARGE_IMAGE");
  mouseClick(findChild(center,"date-center-tab-notifications"));
  compare(center.tab,"notifications");
  mouseClick(findChild(center,"date-center-tab-calendar"));
  center.visible=false; center.visible=true; waitForRendering(center);
  compare(center.tab,"calendar");
  verify(calendar.visible);
 }
 function test_calendar_shows_completes_and_creates_ticktick_tasks() {
  screenInfo.height=1080; bar.ticktick=tick; waitForRendering(center);
  const before=tick.refreshes;
  mouseClick(findChild(center,"date-center-tab-calendar"));
  compare(tick.refreshes,before+1);
  const calendar=findChild(center,"date-center-calendar");
  calendar.view="Month"; calendar.selected=calendar.dateAt(2026,9,28); waitForRendering(center);
  verify(findChild(findChild(calendar,"calendar-day-2026-10-30"),"calendar-marks").visible);
  verify(!findChild(findChild(calendar,"calendar-day-2026-10-31"),"calendar-marks").visible);
  const agenda=findChild(calendar,"calendar-agenda");
  verify(agenda!==null);
  compare(agenda.tasks.map(t=>t.id).join(","),"span,timed");
  compare(agenda.overdue.map(t=>t.id).join(","),"late");
  mouseClick(findChild(findChild(agenda,"agenda-task-1"),"agenda-complete"));
  compare(tick.calls[0].action,"complete"); compare(tick.calls[0].payload.id,"timed");
  const title=findChild(agenda,"agenda-new-title"),time=findChild(agenda,"agenda-new-time");
  title.text="Nueva"; time.text="99"; agenda.add();
  compare(tick.calls.length,1); verify(time.invalid);
  time.text="3pm"; agenda.add();
  compare(tick.calls[1].action,"create");
  compare(tick.calls[1].payload.date,"2026-10-28"); compare(tick.calls[1].payload.time,"15:00");
  compare(title.text,"");
  calendar.view="Week"; waitForRendering(center);
  compare(findChild(calendar,"week-row-2").tasks.length,2);
  calendar.view="Day"; calendar.selected=calendar.dateAt(2026,9,30); waitForRendering(center);
  compare(findChild(calendar,"calendar-agenda").tasks.map(t=>t.id).join(","),"span");
  grabImage(center).save("TASKS_IMAGE");
  calendar.view="Month";
 }
 function test_bar_actions_and_escape() {
  const quiet=findChild(center,"date-center-quiet");
  mouseClick(quiet); compare(hub.quiet,true); verify(center.visible);
  mouseClick(quiet); compare(hub.quiet,false);
  mouseClick(findChild(center,"date-center-clear"));
  tryCompare(hub,"cleared",1);
  keyClick(Qt.Key_Escape);
  compare(center.visible,false);
 }
 function test_clock_menu_preserves_preferences_and_stays_open_for_combined_choices() {
  center.visible=false;clockMenu.visible=true;waitForRendering(clockMenu);
  const hours=findChild(clockMenu,"clock-option-clock24Hour");
  const weekday=findChild(clockMenu,"clock-option-clockWeekdayStyle-short");
  verify(hours!==null);verify(weekday!==null);
  mouseClick(hours,hours.width/2,hours.height/2);
  compare(AppearanceSettings.clock.clock24Hour,true);
  compare(clockMenu.visible,true);
  compare(AppearanceSettings.snapshot.webSearchEngine,"y");
  mouseClick(weekday,weekday.width/2,weekday.height/2);
  compare(AppearanceSettings.clock.clockWeekdayStyle,"short");
  compare(clockMenu.visible,true);
  grabImage(clockMenu).save("MENU_IMAGE");
  clockMenu.visible=false;
 }
 function test_calendar_navigation_survives_embedding_and_leap_years() {
  const calendar=findChild(center,"date-center-calendar");
  calendar.view="Month";calendar.selected=calendar.dateAt(2024,0,31);
  calendar.shift(1);
  compare(calendar.selected.getMonth(),1);
  compare(calendar.selected.getDate(),29);
  calendar.view="Year";calendar.shift(1);
  compare(calendar.selected.getDate(),28);
  compare(calendar.weekStart(calendar.dateAt(2026,9,28)).getDay(),1);
  calendar.selected=calendar.dateAt(2026,9,28);calendar.view="Month";
 }
}
'''
            qml=qml.replace('SMALL_IMAGE',str(root/'small.png')).replace('LARGE_IMAGE',str(root/'large.png')).replace('MENU_IMAGE',str(root/'menu.png')).replace('TASKS_IMAGE',str(root/'tasks.png'))
            (root/'tst_center.qml').write_text(qml)
            result=subprocess.run([str(RUNNER),'-input',str(root/'tst_center.qml')],capture_output=True,text=True,timeout=30,env=dict(os.environ,QT_QPA_PLATFORM='offscreen'))
            self.assertEqual(result.returncode,0,result.stdout+result.stderr)
            if output:=os.environ.get('QS_DATE_CENTER_QA_DIR'):
                Path(output).mkdir(parents=True,exist_ok=True)
                for name in ['small.png','large.png','menu.png','tasks.png']:
                    shutil.copyfile(root/name,Path(output)/name)

if __name__=='__main__':unittest.main()
