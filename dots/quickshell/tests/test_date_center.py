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
            for name in ['CalendarAgenda.qml','CalendarHabit.qml','CalendarTaskSheet.qml','CalendarToken.qml','CalendarYear.qml']:
                shutil.copyfile(ROOT/'panels'/name, root/'panels'/name)
            for folder in ['services','modules/tasks']:
                (root/folder).mkdir(parents=True)
            shutil.copyfile(ROOT/'services/TickTickAgenda.js', root/'services/TickTickAgenda.js')
            shutil.copyfile(ROOT/'services/TickTickReminders.js', root/'services/TickTickReminders.js')
            for name in ['TaskField.qml','TaskTime.js','ReminderPicker.qml']:
                shutil.copyfile(ROOT/'modules/tasks'/name, root/'modules/tasks'/name)
            for widget in ['SurfaceEdge','GlassSurface','ChoiceChip','DesktopButton','MenuSurface','FooterChip','ControlToolTip','DesktopSwitch']:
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
  property var projects: [{id:"p",name:"Casa"}]
  property bool connecting: false; property string connectError: ""
  property var tokens: []
  signal reconnected
  function connect(token) { tokens = tokens.concat([token]); connecting = true }
  function isSticky(id) { return false }
  function setSticky(id,value) {}
  property var scheduled: [
   {id:"timed",projectId:"p",projectName:"Casa",title:"Limpiar",priority:5,allDay:false,date:"2026-10-28",endDate:"2026-10-28",time:"15:00",until:"",overdue:false},
   {id:"span",projectId:"p",projectName:"Casa",title:"Viaje",priority:0,allDay:true,date:"2026-10-28",endDate:"2026-10-30",time:"",until:"",overdue:false},
   {id:"late",projectId:"p",projectName:"Casa",title:"Pagar",priority:0,allDay:true,date:"2026-10-20",endDate:"2026-10-20",time:"",until:"",overdue:true}]
  property var completed: [
   {id:"d1",projectName:"Casa",title:"Barrer",priority:0,allDay:false,date:"2026-03-10",time:"09:00"},
   {id:"d2",projectName:"Casa",title:"Leer",priority:0,allDay:false,date:"2026-03-10",time:"18:30"}]
  property var history: ({"2026":{}})
  property var habitData: ({"2026":{items:[{id:"h",name:"Leer",numeric:false,goal:1,step:1,unit:"Count",total:1,
   start:"2026-01-01",skip:[],weekdays:[],interval:1,timesPerWeek:0,checkins:{"2026-10-27":{value:1,done:true}}}]}})
  property string habitError: ""
  property bool loadingHistory: false; property string historyError: ""
  property var years: []
  function loadYear(year) { years = years.concat([year]) }
  function refresh() { refreshes += 1 }
  function mutate(action,payload,meta) { calls = calls.concat([{action:action,payload:payload,meta:meta}]) }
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
 function init() { AppearanceSettings.snapshot={webSearchEngine:"y"};hub.quiet=false;hub.dateTab="notifications";clockMenu.visible=false;bar.ticktick=null;tick.calls=[];tick.years=[];center.visible=true;center.expandedKeys=[];waitForRendering(center); }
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
  verify(findChild(agenda,"agenda-overdue-0")===null);
  mouseClick(findChild(agenda,"agenda-overdue-toggle"));
  verify(findChild(agenda,"agenda-overdue-0")!==null);
  mouseClick(findChild(agenda,"agenda-overdue-toggle"));
  compare(agenda.habits.length,1); compare(agenda.habits[0].streak,1); verify(!agenda.habits[0].done);
  mouseClick(findChild(findChild(agenda,"agenda-habit-0"),"agenda-checkin"));
  compare(tick.calls[1].action,"checkin");
  compare(tick.calls[1].payload.habitId,"h"); compare(tick.calls[1].payload.date,"2026-10-28");
  compare(tick.calls[1].payload.value,1);
  calendar.selected=calendar.dateAt(2026,9,29); waitForRendering(center);
  verify(agenda.future);
  mouseClick(findChild(findChild(agenda,"agenda-habit-0"),"agenda-checkin"));
  compare(tick.calls.length,2);
  calendar.selected=calendar.dateAt(2026,9,28);
  calendar.view="Week"; waitForRendering(center);
  compare(findChild(calendar,"week-row-2").tasks.length,2);
  compare(findChild(calendar,"week-row-1").reached,1);
  compare(findChild(calendar,"week-row-3").habits.length,0);
  calendar.view="Day"; calendar.selected=calendar.dateAt(2026,9,30); waitForRendering(center);
  compare(findChild(calendar,"calendar-agenda").tasks.map(t=>t.id).join(","),"span");
  grabImage(center).save("TASKS_IMAGE");
  calendar.view="Month";
 }
 function test_year_shows_how_busy_each_day_was_and_opens_it() {
  screenInfo.height=1080; bar.ticktick=tick; waitForRendering(center);
  compare(tick.years.length,0);
  mouseClick(findChild(center,"date-center-tab-calendar"));
  verify(tick.years.indexOf(new Date().getFullYear())>=0);
  const calendar=findChild(center,"date-center-calendar");
  calendar.selected=calendar.dateAt(2026,9,28); calendar.view="Year"; waitForRendering(center);
  const year=findChild(calendar,"calendar-year");
  const day=findChild(year,"year-day-2026-03-10");
  compare(day.total,2); compare(day.finished,2); verify(!day.late);
  verify(findChild(year,"year-day-2026-10-20").late);
  compare(findChild(year,"year-day-2026-10-29").total,1);
  const last=findChild(year,"year-day-2026-12-31");
  verify(last.mapToItem(year,0,last.height).y<year.height);
  mouseMove(day,day.width/2,day.height/2);
  const tip=findChild(year,"year-tip");
  tryCompare(tip,"visible",true); verify(tip.text.indexOf("2 completadas")>=0);
  grabImage(center).save("YEAR_IMAGE");
  mouseClick(day);
  compare(calendar.view,"Month"); compare(calendar.selected.getMonth(),2);
  const agenda=findChild(calendar,"calendar-agenda");
  compare(agenda.done.length,2);
  mouseClick(findChild(findChild(agenda,"agenda-done-0"),"agenda-complete"));
  compare(tick.calls.length,0);
  calendar.view="Year"; calendar.shift(-1);
  compare(tick.years[tick.years.length-1],2025);
  calendar.shift(1); calendar.view="Month";
 }
 function test_new_task_sheet_by_keyboard() {
  screenInfo.height=1080; bar.ticktick=tick; waitForRendering(center);
  center.compose();
  compare(hub.dateTab,"calendar"); verify(center.composing);
  const calendar=findChild(center,"date-center-calendar");
  const sheet=findChild(calendar,"calendar-task-sheet");
  const title=findChild(sheet,"new-task-title"),time=findChild(sheet,"new-task-time");
  tryCompare(title.input,"activeFocus",true);
  // Compose opens for the real today; the test pins its own date.
  sheet.day=calendar.dateAt(2026,9,28);
  keyClick(Qt.Key_N); keyClick(Qt.Key_Tab);
  const date=findChild(sheet,"new-task-date"); verify(date.activeFocus);
  keyClick(Qt.Key_Right); compare(sheet.day.getDate(),29);
  keyClick(Qt.Key_Down); compare(sheet.day.getDate(),5);
  keyClick(Qt.Key_Up); keyClick(Qt.Key_Left); compare(sheet.day.getDate(),28);
  keyClick(Qt.Key_Space); verify(sheet.dateOpen); waitForRendering(center);
  mouseClick(findChild(sheet,"new-task-day-2026-10-30")); compare(sheet.day.getDate(),30);
  verify(!sheet.dateOpen);
  date.forceActiveFocus(); keyClick(Qt.Key_Tab); verify(time.input.activeFocus);
  keyClick(Qt.Key_8); keyClick(Qt.Key_P); keyClick(Qt.Key_M);
  keyClick(Qt.Key_Tab); verify(findChild(sheet,"new-task-create").activeFocus);
  keyClick(Qt.Key_Tab); verify(findChild(sheet,"new-task-list").activeFocus);
  keyClick(Qt.Key_Down); compare(sheet.projectId,"p");
  keyClick(Qt.Key_Tab); verify(findChild(sheet,"new-task-reminder").activeFocus);
  verify(sheet.remindersOpen);
  keyClick(Qt.Key_Down); keyClick(Qt.Key_Space);
  compare(sheet.reminders.join(","),"0,-5");
  keyClick(Qt.Key_Tab); verify(findChild(sheet,"new-task-priority").activeFocus);
  keyClick(Qt.Key_Right); keyClick(Qt.Key_Right); compare(sheet.priority,3);
  keyClick(Qt.Key_Return);
  compare(tick.calls.length,1);
  const sent=tick.calls[0].payload;
  compare(sent.title,"n"); compare(sent.date,"2026-10-30"); compare(sent.time,"20:00");
  compare(sent.priority,3); compare(sent.projectId,"p"); compare(sent.reminders.join(","),"0,-5");
  compare(title.text,""); compare(sheet.priority,0); verify(sheet.opened);
  compare(calendar.selected.getDate(),30);
  // Past the form, Tab walks the day's rows; past the rows, back to the title.
  calendar.selected=calendar.dateAt(2026,9,28); waitForRendering(center);
  findChild(sheet,"new-task-priority").forceActiveFocus(); keyClick(Qt.Key_Tab);
  const agenda=findChild(calendar,"calendar-agenda");
  verify(!sheet.opened); verify(agenda.listFocused);
  keyClick(Qt.Key_Space);
  compare(tick.calls[1].action,"complete"); compare(tick.calls[1].payload.id,"span");
  keyClick(Qt.Key_Down); keyClick(Qt.Key_Down); keyClick(Qt.Key_Space);
  compare(tick.calls[2].action,"checkin");
  keyClick(Qt.Key_Down); keyClick(Qt.Key_Space); verify(agenda.overdueOpen);
  keyClick(Qt.Key_Down); keyClick(Qt.Key_Space); compare(tick.calls[3].payload.id,"late");
  keyClick(Qt.Key_Tab); verify(sheet.opened); tryCompare(title.input,"activeFocus",true);
  grabImage(center).save("SHEET_IMAGE");
  keyClick(Qt.Key_Escape); verify(!sheet.opened); verify(center.visible);
  keyClick(Qt.Key_Escape); verify(!center.visible);
  agenda.overdueOpen=false;
 }
 function test_edit_and_delete_from_the_day_list() {
  screenInfo.height=1080; bar.ticktick=tick; waitForRendering(center);
  center.compose();
  const calendar=findChild(center,"date-center-calendar");
  const sheet=findChild(calendar,"calendar-task-sheet");
  const title=findChild(sheet,"new-task-title"),notes=findChild(sheet,"task-notes");
  calendar.selected=calendar.dateAt(2026,9,28); waitForRendering(center);
  tryCompare(title.input,"activeFocus",true);
  // A draft in progress survives editing another task.
  keyClick(Qt.Key_X); keyClick(Qt.Key_Down);
  const agenda=findChild(calendar,"calendar-agenda"); verify(agenda.listFocused);
  keyClick(Qt.Key_Down); keyClick(Qt.Key_Return);
  verify(sheet.editing); verify(sheet.opened); compare(sheet.task.id,"timed");
  compare(title.text,"Limpiar"); compare(sheet.priority,5);
  tryCompare(title.input,"activeFocus",true);
  // Saving without changes sends nothing.
  keyClick(Qt.Key_Return);
  verify(!sheet.opened); verify(!sheet.editing); compare(tick.calls.length,0);
  verify(agenda.listFocused); compare(agenda.cursor,1);
  keyClick(Qt.Key_Return);
  keyClick(Qt.Key_Tab); verify(notes.activeFocus);
  keyClick(Qt.Key_A); keyClick(Qt.Key_Return,Qt.ShiftModifier); keyClick(Qt.Key_B);
  title.text="Limpiar todo";
  keyClick(Qt.Key_Return);
  compare(tick.calls[0].action,"update");
  const sent=tick.calls[0].payload;
  compare(Object.keys(sent).sort().join(","),"content,id,projectId,title");
  compare(sent.content,"a\nb"); compare(sent.title,"Limpiar todo");
  // Delete takes two presses, and moving away disarms it.
  keyClick(Qt.Key_Delete); keyClick(Qt.Key_Up); keyClick(Qt.Key_Down); keyClick(Qt.Key_Delete);
  compare(tick.calls.length,1);
  keyClick(Qt.Key_Delete);
  compare(tick.calls[1].action,"delete"); compare(tick.calls[1].payload.id,"timed");
  // By mouse: a click on the row edits it, the button deletes on the second click.
  mouseClick(findChild(agenda,"agenda-task-0"));
  verify(sheet.editing); compare(sheet.task.id,"span"); waitForRendering(center);
  grabImage(center).save("EDIT_IMAGE");
  const remove=findChild(sheet,"task-delete");
  mouseClick(remove); compare(tick.calls.length,2); verify(sheet.armedDelete);
  mouseClick(remove); compare(tick.calls[2].action,"delete"); compare(tick.calls[2].payload.id,"span");
  verify(!sheet.opened);
  mouseClick(findChild(calendar,"calendar-new-task"));
  verify(!sheet.editing); compare(title.text,"x"); compare(sheet.priority,0);
  title.text="";
  center.visible=false;
 }
 function test_first_run_connects_from_the_calendar() {
  screenInfo.height=1080; bar.ticktick=tick; tick.needsToken=true; waitForRendering(center);
  center.compose();
  const calendar=findChild(center,"date-center-calendar");
  const form=findChild(calendar,"calendar-token-form");
  const field=findChild(form,"token-field");
  // The keybind lands on the token form; there is no task to create yet.
  verify(form.opened); verify(center.composing); tryCompare(field.input,"activeFocus",true);
  verify(!findChild(calendar,"calendar-new-task").visible);
  verify(!findChild(calendar,"calendar-token").visible);
  keyClick(Qt.Key_Escape); verify(!form.opened); verify(center.visible);
  const connect=findChild(calendar,"calendar-connect");
  verify(connect.visible); waitForRendering(center);
  mouseClick(connect); verify(form.opened); waitForRendering(center);
  grabImage(center).save("TOKEN_IMAGE");
  keyClick(Qt.Key_Return); compare(tick.tokens.length,0); verify(field.invalid);
  field.text="fake-token"; keyClick(Qt.Key_Return);
  compare(tick.tokens.join(","),"fake-token"); compare(field.text,"");
  // A rejected token leaves the form open with the reason.
  tick.connecting=false; verify(form.opened); tick.connectError="rechazado"; verify(form.opened);
  tick.connectError=""; field.text="fake-token"; form.submit();
  tick.needsToken=false; tick.connecting=false; tick.reconnected(); verify(!form.opened);
  verify(!connect.visible); verify(findChild(calendar,"calendar-new-task").visible);
  // Once connected the key button changes it.
  const key=findChild(calendar,"calendar-token");
  waitForRendering(center); mouseClick(key); verify(form.opened);
  mouseClick(findChild(form,"token-cancel")); verify(!form.opened);
  center.visible=false;
 }
 function test_reminders_open_todays_list() {
  screenInfo.height=1080; bar.ticktick=tick; waitForRendering(center);
  const calendar=findChild(center,"date-center-calendar");
  center.visible=false; calendar.view="Year"; calendar.selected=new Date(2026,0,1);
  center.showTasks();
  verify(center.visible); verify(center.planning); compare(calendar.view,"Day");
  compare(calendar.selected.toDateString(),new Date().toDateString());
  calendar.view="Month"; center.showTasks(); compare(calendar.view,"Month");
  center.visible=false;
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
 SignalSpy { id: clockSettings; target: clockMenu; signalName: "settingsRequested" }
 function test_clock_menu_has_the_everyday_options_and_leads_to_the_rest() {
  center.visible=false;clockMenu.visible=true;waitForRendering(clockMenu);
  const hours=findChild(clockMenu,"clock-option-clock24Hour"),seconds=findChild(clockMenu,"clock-option-clockShowSeconds"),more=findChild(clockMenu,"clock-more");
  verify(hours!==null);verify(seconds!==null);verify(more!==null);
  mouseClick(hours,hours.width/2,hours.height/2);
  compare(AppearanceSettings.clock.clock24Hour,true);
  compare(clockMenu.visible,true);
  compare(AppearanceSettings.snapshot.webSearchEngine,"y");
  mouseClick(seconds,seconds.width/2,seconds.height/2);
  compare(AppearanceSettings.clock.clockShowSeconds,true);
  compare(clockMenu.visible,true);
  grabImage(clockMenu).save("MENU_IMAGE");
  mouseClick(more,more.width/2,more.height/2);compare(clockSettings.count,1);compare(clockMenu.visible,false);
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
            qml=qml.replace('SMALL_IMAGE',str(root/'small.png')).replace('LARGE_IMAGE',str(root/'large.png')).replace('MENU_IMAGE',str(root/'menu.png')).replace('TASKS_IMAGE',str(root/'tasks.png')).replace('YEAR_IMAGE',str(root/'year.png')).replace('SHEET_IMAGE',str(root/'sheet.png')).replace('EDIT_IMAGE',str(root/'edit.png')).replace('TOKEN_IMAGE',str(root/'token.png'))
            (root/'tst_center.qml').write_text(qml)
            result=subprocess.run([str(RUNNER),'-input',str(root/'tst_center.qml')],capture_output=True,text=True,timeout=30,env=dict(os.environ,QT_QPA_PLATFORM='offscreen'))
            self.assertEqual(result.returncode,0,result.stdout+result.stderr)
            if output:=os.environ.get('QS_DATE_CENTER_QA_DIR'):
                Path(output).mkdir(parents=True,exist_ok=True)
                for name in ['small.png','large.png','menu.png','tasks.png','year.png','sheet.png','edit.png','token.png']:
                    shutil.copyfile(root/name,Path(output)/name)

if __name__=='__main__':unittest.main()
