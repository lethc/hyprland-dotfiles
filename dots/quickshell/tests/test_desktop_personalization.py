"""Render and drive the real Settings window content with stub singletons."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
RUNNER = Path('/usr/lib/qt6/bin/qmltestrunner')

STUBS = {
    'Theme': '''property string mode:"dark"
 readonly property color background:mode==="light"?"#f5f5f7":"#16171a"
 readonly property color text:mode==="light"?"#202124":"#f2f3f5"
 readonly property color muted:mode==="light"?"#556070":"#a0acba"
 readonly property color surface:mode==="light"?"white":"#252830"
 readonly property color surfaceAlt:mode==="light"?"#e7eaf0":"#343846"
 property color accent:"#1f6ee7";property color blue:"#4e89d6";property color purple:"#7655a9";property color yellow:"#e8b04a";property color border:"#555"
 readonly property color onAccent:Qt.rgba(1,1,1,1);property color pressed:"#1556af";property color accentHover:"#367cde"
 property bool busy:false;property string error:"";property color red:"red";property bool automatic:false;property string displayName:"Test palette"
 property var palettes:available;property var available:[{id:"day",name:"Day",mode:"light"},{id:"night",name:"Night",mode:"dark"},{id:"ocean",name:"Ocean",mode:"dark"}]
 property bool adaptive:false;property int adaptiveVariant:0;property var adaptiveVariants:[];property var calls:[]
 function toggleAdaptive(){calls=calls.concat([["adaptive"]]);adaptive=!adaptive;adaptiveVariants=adaptive?[{accent:"#6c6",background:"#121"},{accent:"#fc6",background:"#221"},{accent:"#c6f",background:"#212"}]:[]}
 function setAdaptiveVariant(i){calls=calls.concat([["variant",i]]);adaptiveVariant=i} function setMode(m){calls=calls.concat([["mode",m]]);mode=m}
 property string iconFamily:"nirvana";property string iconDefault:"nirvana";property bool adaptiveFolders:true
 property var iconFamilies:[{id:"nirvana",label:"Nirvana"},{id:"sevi",label:"SeviDDE"}]
 property string themeId:"night";property string dayTheme:"day";property string nightTheme:"night";property string dayStart:"07:00";property string nightStart:"17:00"
 function setTheme(id){themeId=id} function toggleAutomatic(){automatic=!automatic} function setScheduledTheme(m,id){if(m==="light")dayTheme=id;else nightTheme=id}
 property string adaptiveId:"wallpaper";property color selectionInk:"#fff"
 function alpha(c,a){return Qt.rgba(c.r,c.g,c.b,a)}''',
    'Appearance': '''readonly property bool light:Theme.mode==="light"
 property color panel:"#202226";property string uiFont:"sans"
 property int controlRadius:8;property color menuAccentInk:"white"
 readonly property color hover:Theme.alpha(Theme.text,.1)
 readonly property color control:Theme.alpha(Theme.text,.06)
 readonly property color pressed:Theme.alpha(Theme.text,.17)
 readonly property color selection:Theme.alpha(Theme.accent,.3)
 readonly property color hairline:Theme.alpha(Theme.text,.15)
 readonly property color divider:Theme.alpha(Theme.text,.1)''',
    'AppearanceSettings': '''property string desktopStyle:"current";property bool ready:true
 property string desktopPaletteMode:"original";property string webSearchEngine:"g";property string archLogoMode:"theme"
 property var snapshot:({});readonly property var clock:Clock.settings(snapshot)
 function setClockOption(k,v){snapshot=Clock.validChange(snapshot,k,v)||snapshot}
 function setClockChoice(part,v){snapshot=Clock.choose(snapshot,part,v)||snapshot} function resetClock(){snapshot=Clock.restored(snapshot)}
 function setWebSearchEngine(v){webSearchEngine=v}
 function setDesktopPaletteMode(value){desktopPaletteMode=value}
 property bool snapFlush:false;property string snapFullCorners:"rounded"
 property bool stageEnabled:false;property var stageModes:({});function setStageEnabled(v){stageEnabled=v}
 function setStageMode(o,v){stageModes=Object.assign({},stageModes,{[o]:v})}
 function setSnapFlush(value){snapFlush=value}
 function setSnapFullCorners(value){if(ready && ["rounded","square"].includes(value))snapFullCorners=value}
 function setDesktopIcons(value){if(ready && !Theme.busy)Theme.iconFamily=value}
 function setAdaptiveFolders(value){if(ready && !Theme.busy)Theme.adaptiveFolders=value}
 function setDesktopStyle(value){if(ready && ["current","bottom","deepin","kali"].includes(value))desktopStyle=value}''',
    'DesktopStyle': 'readonly property bool kali:AppearanceSettings.desktopStyle==="kali";property bool deepin:AppearanceSettings.desktopStyle==="deepin";property bool i3:false;readonly property bool skyline:AppearanceSettings.desktopStyle==="current"',
    'Language': '''property bool english:false;function tr(es,en){return english?en:es} function t(s){return s}
 property string code:"es";property string displayName:"Español";property bool busy:false;property bool translateTerminal:true;property string error:""
 property var locale:Qt.locale("es_PE");function select(v){code=v}function setTerminalTranslation(v){translateTerminal=v}''',
    'DockConfig': '''property bool ready:true;property bool enabled:true;property string position:"bottom";property string monitor:"all";property bool autoHide:true
 property int iconSize:48;property bool magnificationEnabled:false;property real magnification:1;property int recentLimit:5;property string error:""
 function update(p){for(const k in p)this[k]=p[k]}function setPosition(v){position=v}function setAutoHide(v){autoHide=v}function setMagnificationEnabled(v){magnificationEnabled=v}''',
    'WidgetSpace': 'property var spaces:({})',
    'HyprSettings': '''property var schema:SCHEMA
 property var saved:({options:{},monitors:{}});property bool ready:true;property bool loaded:true;property bool gestureBusy:false;property string error:""
 property var monitors:[{name:"eDP-1",description:"Panel A",width:1366,height:768,refreshRate:60,x:0,y:0,scale:1,transform:0,modes:["1366x768@60.00","1366x768@40.01","1280x720@60.00"]},
                        {name:"HDMI-A-1",description:"Screen B",width:1920,height:1080,refreshRate:60,x:1366,y:0,scale:1,transform:0,modes:["1920x1080@60.00","1920x1080@100.00"]}]
 property var pendingMonitor:null;property int revertSeconds:0;property var calls:[];property var monitorCalls:[]
 function option(k){return schema.options.find(o=>o.key===k)||null}
 function supported(k){return !!option(k)}
 function value(k){return saved.options[k]!==undefined?saved.options[k]:option(k)?.default}
 function changed(k){return saved.options[k]!==undefined}
 function set(k,v){saved=Object.assign({},saved,{options:Object.assign({},saved.options,{[k]:v})});calls=calls.concat([[k,v]]);return true}
 function reset(k){const o=Object.assign({},saved.options);delete o[k];saved=Object.assign({},saved,{options:o});calls=calls.concat([[k,"reset"]])}
 function refresh(){}
 property string defaultLayout:"auto";property bool stateReady:true;function setDefaultLayout(m){defaultLayout=m}property string windowButtonsSide:"right";function setWindowButtonsSide(v){windowButtonsSide=v}
 function changeMonitor(n,p){pendingMonitor={name:n,patch:p};revertSeconds=15;monitorCalls=monitorCalls.concat([[n,p]])}
 function keepMonitor(){pendingMonitor=null} function revertMonitor(){pendingMonitor=null} function resetMonitor(n){}''',
}

TEST = r'''pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import "core"
import "panels"
import "widgets"
import "services"
TestCase {
 id:test;name:"Settings";when:windowShown;visible:true;width:940;height:680
 Rectangle{anchors.fill:parent;color:Theme.background}
 QtObject{id:desktopStore;property bool preferencesReady:true;property bool enabled:true;property int iconSizeIndex:1;property string sort:"name";property bool autoArrange:false;property var monitorNames:["eDP-1"];property bool organized:false
  property string monitorChoice:"eDP-1";property var widgetMonitors:({});function widgetMonitor(id){return widgetMonitors[id]??""}function setMonitor(n){monitorChoice=n}function setWidgetMonitor(id,n){widgetMonitors=Object.assign({},widgetMonitors,{[id]:n})}
  property var categories:({documents:true,pictures:true,apps:false});property bool hideShortcut:true;property string error:""
  property var countdowns:[{id:"w",name:"Weekend",color:"#92D0FF",icon:"",date:"2026-12-26",days:1,progress:.8},{id:"y",name:"New Year",color:"#F796A7",icon:"",date:"2027-01-01",days:7,progress:.9}]
  property var enabledWidgets:({countdowns:true,now:true,today:true,habits:false,week:true,progress:true,focus:true,english:true});property var englishOptions:({});property int englishNew:0;property var english:({look:englishOptions.style||"card",group:englishOptions.group||"all",mixed:true,period:60,words:[],message:"",face:"browse",reviewError:"",review:(englishOptions.style||"card")==="card"?{counts:{},settings:{new:7}}:null,setNew:n=>desktopStore.englishNew=n,shownFile:englishOptions.file||"~/a.md",openFile:()=>{}});property var focusOptions:({});function widgetOptions(id){return id==="focus"?focusOptions:({})}function updateWidget(id,p){if(id==="english")englishOptions=Object.assign({},englishOptions,p);else focusOptions=Object.assign({},focusOptions,p)}readonly property bool countdownEnabled:widgetEnabled("countdowns");property string countdownStyle:"list";property string widgetSize:"normal";property var countdownHidden:[];property var widgetMessages:({habits:"Sin hábitos"});readonly property var visibleCountdowns:countdowns.filter(c=>!countdownHidden.includes(c.id))
  function widgetEnabled(id){return enabledWidgets[id]}function setWidgetEnabled(id,v){enabledWidgets=Object.assign({},enabledWidgets,{[id]:v})}function setCountdownStyle(v){countdownStyle=v}function setWidgetSize(v){widgetSize=v}function setCountdownVisible(id,v){countdownHidden=countdownHidden.filter(o=>o!==id).concat(v?[]:[id])}
  function organize(){organized=true}function ungroup(){organized=false}function setHideShortcut(v){hideShortcut=v}function setCategory(id,v){categories=Object.assign({},categories,{[id]:v})}
  function setEnabled(value){enabled=value}function setIconSize(v){iconSizeIndex=v}function setSort(v){sort=v}function setAutoArrange(v){autoArrange=v}}
 QtObject{id:universal;property bool preferencesReady:true;property var enabledSources:["apps","files","web"];property bool indexing:false;property int reindexed:0
  function toggleSource(s){enabledSources=enabledSources.includes(s)?enabledSources.filter(x=>x!==s):enabledSources.concat([s])}function reindex(){reindexed++}}
 DesktopPersonalization{id:page;anchors.fill:parent;desktopFiles:desktopStore;universal:universal;searchEngines:[{value:"g",label:"Google"},{value:"d",label:"DuckDuckGo"}]
  onNavigateRequested:p=>page.path=p}
 Item{id:controlsContent;parent:page.contentItem;anchors.fill:parent;visible:page.controlsActive}
 QtObject{id:nativeWindow;property var edges:[];function startSystemResize(edge){edges=edges.concat([edge])}}
 WindowResizeHandles{anchors.fill:parent;window:nativeWindow}
 SignalSpy{id:moved;target:page;signalName:"moveRequested"}
 SignalSpy{id:closed;target:page;signalName:"closeRequested"}
 SignalSpy{id:barEdits;target:page;signalName:"barEditRequested"}
 function init(){page.path="personalization";page.barReport=[];barEdits.clear();desktopStore.enabled=true;desktopStore.preferencesReady=true;test.width=940;test.height=680;Language.english=false;Theme.mode="dark";AppearanceSettings.ready=true;AppearanceSettings.desktopStyle="current";HyprSettings.saved={options:{},monitors:{}};HyprSettings.calls=[];HyprSettings.pendingMonitor=null;page.searchField.clear();closed.clear();moved.clear();nativeWindow.edges=[];wait(20);waitForPolish(page);}
 // Let positioners lay out new delegates and the page slide finish.
 function settle(){wait(260);waitForPolish(page)}
 function open(path){page.path=path;settle();return findChild(page,"settings-page-loader").item}
 function test_sidebar_sections_landing_and_breadcrumbs(){
  for(const id of ["system","personalization","windows","devices","search"])verify(findChild(page,"desktop-nav-"+id).visible);
  compare(findChild(page,"desktop-nav-personalization").background.color,Theme.accent);
  verify(!findChild(page,"desktop-settings-back").enabled);
  mouseClick(findChild(page,"desktop-nav-system"));compare(page.path,"system");settle();
  const link=findChild(page,"settings-link-display");verify(link.visible);compare(link.title,"Pantalla");
  mouseClick(link);compare(page.path,"system/display");settle();
  compare(findChild(page,"desktop-settings-crumb-section").text,"Sistema");compare(findChild(page,"desktop-settings-crumb-page").text,"Pantalla");
  const back=findChild(page,"desktop-settings-back");verify(back.enabled);mouseClick(back);compare(page.path,"system");
  mouseClick(findChild(page,"desktop-nav-search"));compare(page.path,"search/sources");verify(!findChild(page,"desktop-settings-back").enabled);
  Language.english=true;mouseClick(findChild(page,"desktop-nav-windows"));settle();compare(findChild(page,"settings-link-effects").title,"Effects");
 }
 function test_search_finds_pages_across_sections(){
  const input=findChild(page,"personalization-search");
  input.text="desenfoque";settle();verify(page.searching);compare(page.results.length,1);compare(page.results[0].path,"windows/effects");
  verify(findChild(page,"settings-search-results").visible);compare(findChild(page,"desktop-settings-crumb-section").text,"Resultados de búsqueda");
  mouseClick(findChild(page,"settings-result-windows/effects"));compare(page.path,"windows/effects");verify(!page.searching);
  input.text="resolucion";compare(page.results[0].path,"system/display");
  input.text="nada que coincida";compare(page.results.length,0);
  input.clear();verify(!page.searching);
 }
 function test_colors_are_built_in(){
  const colors=open("personalization/colors");verify(colors);
  const ocean=findChild(colors,"palette-ocean");verify(ocean.visible);verify(!ocean.selected);verify(findChild(colors,"palette-night").selected);
  ocean.clicked();compare(Theme.themeId,"ocean");
  const auto=findChild(colors,"palette-automatic");auto.toggled();verify(Theme.automatic);Theme.automatic=false;
 }
 function test_theme_page_switches_styles(){
  const themePage=open("personalization/theme");
  const current=findChild(themePage,"desktop-style-current"),bottom=findChild(themePage,"desktop-style-bottom");
  verify(current.selected);verify(current.width>200);verify(current.width<=320);verify(bottom.x>current.x);
  mouseClick(bottom);compare(AppearanceSettings.desktopStyle,"bottom");
  AppearanceSettings.setDesktopStyle("kali");wait(20);waitForPolish(page);
  const palette=findChild(themePage,"desktop-palette-mode");verify(palette.visible);palette.picked("shared");compare(AppearanceSettings.desktopPaletteMode,"shared");
  AppearanceSettings.ready=false;mouseClick(findChild(themePage,"desktop-style-current"));compare(AppearanceSettings.desktopStyle,"kali");
 }
 function test_icons_follow_the_style_and_hide_the_folder_switch_for_other_sets(){
  const themePage=open("personalization/theme");
  const set=findChild(themePage,"desktop-icon-set"),row=findChild(themePage,"desktop-adaptive-folders-row"),toggle=findChild(themePage,"desktop-adaptive-folders");
  verify(set.visible);compare(set.options[0].label,"Nirvana · predeterminado");compare(set.options[1].label,"SeviDDE");
  verify(row.visible);verify(toggle.checked);
  toggle.checked=false;toggle.toggled();compare(Theme.adaptiveFolders,false);
  set.picked("sevi");compare(Theme.iconFamily,"sevi");wait(20);verify(!row.visible);
  Theme.busy=true;set.picked("nirvana");compare(Theme.iconFamily,"sevi");Theme.busy=false;
  const colors=open("personalization/colors");verify(!findChild(colors,"palette-folders-note").visible);
  const again=findChild(open("personalization/theme"),"desktop-icon-set");again.picked("nirvana");
  Theme.adaptiveFolders=true;wait(20);verify(findChild(open("personalization/colors"),"palette-folders-note").visible);
 }
 function test_adaptive_colours_live_in_the_colours_page(){
  const colors=open("personalization/colors");
  const variants=findChild(colors,"adaptive-variants"),sw=findChild(colors,"adaptive-switch"),dark=findChild(colors,"colour-mode-switch");
  verify(!variants.visible);verify(!sw.checked);verify(dark.checked);
  sw.toggled();compare(Theme.calls[0][0],"adaptive");wait(20);verify(sw.checked);verify(variants.visible);
  verify(findChild(colors,"adaptive-variant-0").chosen);
  mouseClick(findChild(colors,"adaptive-variant-2"));compare(Theme.calls[1][1],2);compare(Theme.adaptiveVariant,2);
  dark.toggled();compare(Theme.calls[2][0],"mode");compare(Theme.calls[2][1],"light");wait(20);verify(!dark.checked);
  Theme.busy=true;verify(!sw.enabled);verify(!dark.enabled);Theme.busy=false;
 }
 function test_style_previews_stay_small_in_a_wide_window(){
  const themePage=open("personalization/theme");
  const first=findChild(themePage,"desktop-style-current"),second=findChild(themePage,"desktop-style-bottom"),last=findChild(themePage,"desktop-style-i3");
  verify(second.y>first.y||second.x>first.x);const narrow=first.width;
  test.width=1900;wait(40);waitForPolish(page);
  verify(first.width<=320);compare(first.y,last.y);verify(last.x>second.x);
  compare(first.y,second.y);verify(first.width>=240);
  test.width=500;wait(40);waitForPolish(page);compare(first.width<=320,true);verify(second.y>first.y);
 }
 function test_i3_bar_page_edits_privacy_and_modules(){
  // Opened from the floating button on the i3 card, not from the section list.
  page.path="personalization";settle();verify(!findChild(page,"settings-link-i3bar"));
  const themePage=open("personalization/theme");const options=findChild(themePage,"i3-options");verify(options.visible);
  mouseClick(options);compare(page.path,"personalization/i3bar");settle();
  verify(findChild(page,"settings-page-loader").item);
  page.back();compare(page.path,"personalization/theme");
  const bar=open("personalization/i3bar");verify(bar);
  const privacy=findChild(bar,"i3-privacy");verify(privacy.checked);
  mouseClick(privacy);verify(!I3StatusState.settings.privacy.enabled);mouseClick(privacy);verify(I3StatusState.settings.privacy.enabled);
  const essid=findChild(bar,"i3-privacy-essid");compare(essid.text,"Wi-Fi");
  essid.text="Red";essid.editingFinished();compare(I3StatusState.settings.privacy.essid,"Red");
  const wifi=findChild(bar,"i3-module-wireless");mouseClick(wifi);compare(I3StatusState.settings.modules[1].enabled,false);
  const time=findChild(bar,"i3-format-tztime");time.text="%H:%M:%S";time.editingFinished();compare(I3StatusState.settings.modules[2].format,"%H:%M:%S");
  const reset=findChild(bar,"i3-reset");verify(reset.enabled);mouseClick(reset);verify(!I3StatusState.customized);
 }
 function test_window_buttons_side_defaults_to_the_right_and_can_move_left(){
  const effects=open("windows/effects");const side=findChild(effects,"window-buttons-side");verify(side.visible);
  compare(side.value,"right");side.picked("left");compare(HyprSettings.windowButtonsSide,"left");
  side.picked("right");compare(HyprSettings.windowButtonsSide,"right");
 }
 function test_desktop_page_toggles_the_desktop(){
  const desktop=open("personalization/desktop");const toggle=findChild(desktop,"desktop-enabled-switch");
  verify(toggle.checked);mouseClick(toggle);verify(!desktopStore.enabled);mouseClick(toggle);verify(desktopStore.enabled);
  desktopStore.preferencesReady=false;verify(!toggle.enabled);
 }
 function test_grouping_the_desktop_is_one_switch_with_its_kinds_beneath(){
  const desktop=open("personalization/desktop");const group=findChild(desktop,"desktop-group-switch"),kinds=findChild(desktop,"desktop-categories"),hide=findChild(desktop,"desktop-hide-shortcut");
  verify(!group.checked);verify(!kinds.visible);verify(!hide.visible);
  group.toggle();group.toggled();verify(desktopStore.organized);settle();verify(kinds.visible);verify(hide.visible);
  const apps=findChild(kinds,"desktop-category-apps"),documents=findChild(kinds,"desktop-category-documents");
  verify(!apps.checked);verify(documents.checked);
  desktop.contentItem.contentY=Math.max(0,desktop.contentHeight-desktop.height);waitForPolish(page);
  mouseClick(apps);verify(desktopStore.categories.apps);verify(apps.checked);mouseClick(documents);verify(!desktopStore.categories.documents);
  const shortcut=findChild(hide,"desktop-hide-shortcut-switch");mouseClick(shortcut);verify(!desktopStore.hideShortcut);
  const error=findChild(desktop,"desktop-error");verify(!error.visible);desktopStore.error="x";verify(error.visible);desktopStore.error="";
  group.toggle();group.toggled();verify(!desktopStore.organized);verify(!kinds.visible);
 }
 function test_monitors_for_every_widget_or_one(){
  let desktop=open("personalization/desktop");
  verify(!findChild(desktop,"desktop-monitors").visible);
  desktopStore.monitorNames=["eDP-1","HDMI-A-1"];settle();verify(findChild(desktop,"desktop-monitors").visible);
  const general=findChild(desktop,"widget-monitor-all"),icons=findChild(desktop,"widget-monitor-icons"),counts=findChild(desktop,"widget-monitor-countdowns");
  compare(general.options.map(o=>o.value),["*","eDP-1","HDMI-A-1"]);compare(general.value,"eDP-1");
  compare(icons.options.map(o=>o.value),["","*","eDP-1","HDMI-A-1"]);compare(icons.value,"");
  general.picked("*");compare(desktopStore.monitorChoice,"*");compare(general.displayText,"Todos los monitores");
  icons.picked("HDMI-A-1");compare(icons.value,"HDMI-A-1");compare(counts.value,"");
  for(const id of ["countdowns","now","today","week","progress","focus","english"]){const own=findChild(desktop,"widget-monitor-"+id);verify(own.visible);own.picked("eDP-1");compare(desktopStore.widgetMonitors[id],"eDP-1");}
  desktopStore.monitorNames=["eDP-1"];desktopStore.widgetMonitors={};desktopStore.monitorChoice="eDP-1";settle();verify(!counts.visible);
 }
 function test_the_ticktick_widgets_are_in_the_desktop_page(){
  // One place for the three; the countdowns' own options are a page inside it.
  verify(!findChild(page,"settings-link-countdowns"));
  const desktop=open("personalization/desktop");settle();const group=findChild(desktop,"desktop-widgets");verify(group.visible);
  for(const id of ["countdowns","now","today","habits","week","progress","focus","english"]){const toggle=findChild(group,"widget-switch-"+id),before=desktopStore.widgetEnabled(id);
   compare(toggle.checked,before);toggle.toggle();toggle.toggled();compare(desktopStore.widgetEnabled(id),!before);compare(toggle.checked,!before);
   toggle.toggle();toggle.toggled();compare(desktopStore.widgetEnabled(id),before);}
  findChild(group,"widget-size").picked("large");compare(desktopStore.widgetSize,"large");desktopStore.widgetSize="normal";
  const options=findChild(group,"widget-options-countdowns");verify(options.visible);verify(!findChild(group,"widget-options-today").visible);
  verify(findChild(group,"widget-options-focus").visible);
  desktopStore.enabled=false;verify(!group.visible);desktopStore.enabled=true;settle();
  mouseClick(options);compare(page.path,"personalization/countdowns");const crumb=findChild(page,"desktop-settings-crumb-parent");verify(crumb.visible);compare(crumb.text,"Escritorio");settle();mouseClick(crumb);verify(!crumb.visible);compare(page.path,"personalization/desktop");
 }
 function test_focus_options(){
  const focus=open("personalization/focus");settle();const work=findChild(focus,"focus-work"),save=findChild(focus,"focus-save");
  compare(work.value,25);work.picked(50);compare(desktopStore.focusOptions.work,50);compare(work.value,50);
  findChild(focus,"focus-rounds").picked(2);compare(desktopStore.focusOptions.rounds,2);
  verify(save.checked);save.toggle();save.toggled();compare(desktopStore.focusOptions.save,false);verify(!save.checked);desktopStore.focusOptions={};
 }
 function test_english_options(){
  const english=open("personalization/english");settle();
  for(const id of ["card","compact","list"])verify(findChild(english,"english-style-"+id),id);
  const fresh=findChild(english,"english-new");mouseClick(findChild(english,"english-style-compact"));settle();verify(!fresh.visible);mouseClick(findChild(english,"english-style-card"));settle();verify(fresh.visible);compare(fresh.value,7);verify(fresh.options.some(o=>o.value===7));fresh.picked(10);compare(desktopStore.englishNew,10);
  verify(findChild(english,"english-style-card").chosen);const compact=findChild(english,"english-style-compact");mouseClick(compact);compare(desktopStore.englishOptions.style,"compact");verify(compact.chosen);
  findChild(english,"english-group").picked("phrasal");compare(findChild(english,"english-group").value,"phrasal");
  findChild(english,"english-period").picked(15);compare(desktopStore.englishOptions.period,15);
  const file=findChild(english,"english-file");compare(file.text,"~/a.md");file.text=" ~/b.md ";file.editingFinished();compare(desktopStore.englishOptions.file,"~/b.md");compare(file.text,"~/b.md");
  desktopStore.englishOptions={};compare(file.text,"~/a.md");
 }
 function test_countdown_widget_options(){
  const desktop=open("personalization/countdowns");settle();
  const styles=findChild(desktop,"countdown-styles");verify(styles.visible);verify(findChild(styles,"countdown-style-list").chosen);
  for(const id of ["card","mosaic","rings","timeline","number","list"]){
   const option=findChild(styles,"countdown-style-"+id);verify(option);option.clicked();compare(desktopStore.countdownStyle,id);verify(option.chosen);}
  const first=findChild(desktop,"countdown-visible-w");verify(first.checked);first.toggle();first.toggled();
  compare(desktopStore.countdownHidden,["w"]);verify(!first.checked);first.toggle();first.toggled();compare(desktopStore.countdownHidden,[]);
  const toggle=findChild(desktop,"countdown-switch");toggle.toggle();toggle.toggled();verify(!desktopStore.countdownEnabled);verify(!styles.visible);
  toggle.toggle();toggle.toggled();verify(styles.visible);
  desktopStore.enabled=false;verify(!toggle.enabled);verify(!toggle.checked);verify(!styles.visible);desktopStore.enabled=true;verify(toggle.checked);
 }
 function test_hyprland_rows_set_and_restore(){
  const effects=open("windows/effects");
  const blur=findChild(effects,"hypr-switch-decoration.blur.enabled");verify(blur.visible);verify(blur.checked);
  mouseClick(blur);compare(HyprSettings.calls[0],["decoration.blur.enabled",false]);verify(!blur.checked);settle();
  const reset=findChild(effects,"hypr-reset-decoration.blur.enabled");verify(reset.visible);mouseClick(reset);
  compare(HyprSettings.calls[1],["decoration.blur.enabled","reset"]);verify(blur.checked);verify(!reset.visible);
  verify(findChild(effects,"hypr-slider-decoration.rounding").visible);verify(!findChild(effects,"hypr-switch-decoration.rounding").visible);
  const layout=open("windows/layout");const choice=findChild(layout,"default-workspace-layout");verify(choice.visible);
  compare(choice.value,"auto");
  // The layout beside the widget is only for who has one on the desktop.
  verify(!choice.options.some(o=>o.value==="beside"));WidgetSpace.spaces={"A":[0,300]};verify(choice.options.some(o=>o.value==="beside"));WidgetSpace.spaces={};
  choice.picked("dwindle");compare(HyprSettings.defaultLayout,"dwindle");
  // Full-screen corners: rounded as they always were, square only on request and only edge to edge.
  const flush=findChild(layout,"snap-flush"),corners=findChild(layout,"snap-full-corners");verify(flush.visible&&corners.visible);
  verify(!flush.checked);verify(!corners.checked);verify(!corners.enabled);
  mouseClick(flush);verify(AppearanceSettings.snapFlush);verify(corners.enabled);compare(AppearanceSettings.snapFullCorners,"rounded");
  corners.forceActiveFocus();keyClick(Qt.Key_Space);compare(AppearanceSettings.snapFullCorners,"square");verify(corners.checked);
  keyClick(Qt.Key_Space);compare(AppearanceSettings.snapFullCorners,"rounded");
  AppearanceSettings.snapFlush=false;AppearanceSettings.snapFullCorners="rounded";
  const mouse=open("devices/mouse");verify(findChild(mouse,"hypr-switch-input.touchpad.tap_to_click").visible);
 }
 function test_display_changes_wait_for_confirmation(){
  const display=open("system/display");
  verify(findChild(display,"display-monitor-HDMI-A-1").visible);verify(!findChild(display,"display-confirm").visible);
  findChild(display,"display-resolution").picked("1280x720");
  compare(HyprSettings.monitorCalls[HyprSettings.monitorCalls.length-1],["eDP-1",{mode:"1280x720@60.00"}]);
  settle();verify(findChild(display,"display-confirm").visible);
  mouseClick(findChild(display,"display-keep"));verify(!HyprSettings.pendingMonitor);
  mouseClick(findChild(display,"display-monitor-HDMI-A-1"));findChild(display,"display-rate").picked("100.00");
  compare(HyprSettings.monitorCalls[HyprSettings.monitorCalls.length-1],["HDMI-A-1",{mode:"1920x1080@100.00"}]);
 }
 function test_search_page_toggles_sources(){
  const search=open("search/sources");const files=findChild(search,"search-source-files");
  verify(files.checked);mouseClick(files);verify(!universal.enabledSources.includes("files"));
  verify(!findChild(search,"search-source-clipboard").checked);
 }
 function test_bar_and_controls_pages(){
  const material={target:"appearance",key:"barMaterial",type:"choice",value:"none",defaultRaw:"glass",options:[{value:"glass",label:"Cristal"},{value:"none",label:"Sin efecto"}]};
  page.barReport=[{id:"bar",title:"Apariencia de la barra",rows:[{id:"barMaterial",label:"Fondo",defaultValue:"Cristal",currentValue:"Sin efecto",changed:true,edit:material}]}];
  page.path="personalization/bar";waitForPolish(page);const barPage=findChild(page,"bar-defaults-page");verify(barPage.visible);
  const picker=findChild(barPage,"bar-defaults-choice-barMaterial");picker.activated(0);compare(barEdits.count,1);compare(barEdits.signalArguments[0][1],"glass");
  const themed={target:"appearance",key:"barTheme",type:"choice",value:"glass",defaultRaw:"glass",options:[]};
  verify(!findChild(barPage,"bar-themes").visible);
  page.barReport=[{id:"bar",title:"Apariencia de la barra",rows:[{id:"barTheme",label:"Tema",defaultValue:"Clásica",currentValue:"Clásica",changed:false,edit:themed}]}];settle();
  verify(findChild(barPage,"bar-themes").visible);verify(findChild(barPage,"bar-theme-glass").selected);verify(!findChild(barPage,"bar-theme-mix").selected);
  mouseClick(findChild(barPage,"bar-theme-mix"));compare(barEdits.count,2);compare(barEdits.signalArguments[1][0].key,"barTheme");compare(barEdits.signalArguments[1][1],"mix");
  // Restoring an order asks first; a double click is not an answer.
  const all={target:"orders",key:"orders",type:"reset",value:null,defaultRaw:null,options:[],outputs:["eDP-1"]},left={target:"order",key:"leftOrder",type:"reset",value:null,defaultRaw:null,options:[]};
  page.barReport=[{id:"order",title:"Orden de los elementos",reset:all,rows:[{id:"order:left",label:"Lado izquierdo",defaultValue:"Predeterminado",currentValue:"Personalizado",changed:true,edit:left}]}];settle();
  const reset=findChild(barPage,"bar-defaults-reset-order");verify(reset.visible);const calm=reset.text;
  mouseClick(reset);mouseClick(reset);verify(reset.armed);verify(reset.text!==calm);compare(barEdits.count,2);
  wait(400);mouseClick(reset);compare(barEdits.count,3);compare(barEdits.signalArguments[2][0].outputs,["eDP-1"]);verify(!reset.armed);
  const one=findChild(barPage,"bar-defaults-restore-order:left");mouseClick(one);compare(barEdits.count,3);wait(400);mouseClick(one);compare(barEdits.count,4);compare(barEdits.signalArguments[3][0].key,"leftOrder");
  page.barReport=[{id:"order",title:"Orden de los elementos",reset:null,rows:[]},{id:"bar",title:"Apariencia de la barra",rows:[{id:"barMaterial",label:"Fondo",defaultValue:"Cristal",currentValue:"Sin efecto",changed:true,edit:material}]}];settle();
  mouseClick(findChild(barPage,"bar-defaults-restore-barMaterial"));compare(barEdits.count,5);
  page.path="personalization/controls";waitForPolish(page);verify(page.controlsActive);verify(controlsContent.visible);verify(!barPage.visible);
  compare(controlsContent.width,page.width-page.sidebarWidth);verify(findChild(page,"desktop-settings-close").visible);
  compare(findChild(page,"desktop-settings-crumb-section").text,"Personalización");compare(findChild(page,"desktop-settings-crumb-page").text,"Controles");
  mouseClick(findChild(page,"desktop-settings-back"));compare(page.path,"personalization");page.path="personalization/controls";waitForPolish(page);
 }
 function test_the_bar_page_leads_to_what_has_its_own_page(){
  const place={target:"control",key:"vpn",type:"choice",value:"bar",defaultRaw:"both",options:[{value:"both",label:"Barra y panel"},{value:"bar",label:"Solo en la barra"}]};
  page.barReport=[{id:"stats",title:"Indicadores",rows:[]},{id:"controls",title:"Controles en la barra",rows:[{id:"control:vpn",label:"VPN",defaultValue:"Barra y panel",currentValue:"Solo en la barra",changed:true,edit:place}]}];
  page.path="personalization/bar";waitForPolish(page);const barPage=findChild(page,"bar-defaults-page");
  compare(barPage.changedCount,0);compare(barPage.links.map(link=>link.path),["personalization/locations","personalization/controls","system/datetime"]);
  mouseClick(findChild(barPage,"bar-link-system/datetime"));compare(page.path,"system/datetime");
  page.path="personalization/bar";settle();mouseClick(findChild(barPage,"bar-link-personalization/locations"));compare(page.path,"personalization/locations");
  const places=findChild(page,"settings-page-loader").item;compare(places.changedCount,1);compare(places.links.length,0);
  const before=barEdits.count;findChild(places,"bar-defaults-choice-control:vpn").activated(0);compare(barEdits.count,before+1);compare(barEdits.signalArguments[before][1],"both");
  page.back();compare(page.path,"personalization/bar");page.barReport=[];
 }
 function test_the_time_zone_is_with_the_facts_of_the_computer(){
  page.searchField.text="zona horaria";settle();verify(findChild(page,"settings-result-system/about")!==null||findChild(page,"settings-link-about")!==null);page.searchField.clear();
  const about=open("system/about");about.info={timezone:"America/Argentina/Buenos_Aires"};waitForPolish(page);
  const texts=[];(function walk(item){if(item.text!==undefined)texts.push(item.text);for(const child of item.children||[])walk(child)})(about);
  verify(texts.includes("Zona horaria"));verify(texts.includes("America/Argentina/Buenos Aires"));
 }
 function test_the_clock_is_three_choices(){
  AppearanceSettings.snapshot={};const time=open("system/datetime");
  const day=findChild(time,"clock-weekday"),date=findChild(time,"clock-date"),hour=findChild(time,"clock-time"),reset=findChild(time,"clock-reset");
  compare([day.value,date.value,hour.value],["short","text","12h"]);verify(!reset.visible);compare(hour.options.length,4);
  verify(hour.options.every(o=>o.label));verify(findChild(time,"clock-seconds").visible);verify(findChild(time,"clock-order").visible);
  hour.picked("24h");compare(hour.value,"24h");verify(AppearanceSettings.clock.clock24Hour);verify(reset.visible);
  hour.picked("none");verify(!findChild(time,"clock-seconds").visible);verify(!findChild(time,"clock-order").visible);
  date.picked("none");verify(!findChild(time,"clock-year").visible);
  // The only part left cannot be hidden.
  verify(!day.options.some(o=>o.value==="none"));day.picked("none");compare(day.value,"short");
  settle();mouseClick(reset);wait(400);mouseClick(reset);compare([day.value,date.value,hour.value],["short","text","12h"]);verify(!reset.visible);
 }
 function test_icon_buttons_show_their_glyphs(){
  // The default 10 px padding of DesktopButton once elided the close glyph away.
  const img=grabImage(page);
  function bright(item){const p=item.mapToItem(page,0,0);let n=0;
   for(let x=0;x<item.width;x++)for(let y=0;y<item.height;y++){const c=img.pixel(p.x+x,p.y+y);if(c.r+c.g+c.b>1.5)n++}return n}
  const close=findChild(page,"desktop-settings-close");verify(!close.contentItem.truncated);
  verify(bright(close)>10,"close glyph is drawn");
 }
 function test_native_move_resize_and_close(){
  const header=findChild(page,"desktop-settings-titlebar");
  mousePress(header,100,24);compare(moved.count,1);mouseRelease(header,100,24);
  const edges=[Qt.LeftEdge,Qt.RightEdge,Qt.TopEdge,Qt.BottomEdge,Qt.TopEdge|Qt.LeftEdge,Qt.TopEdge|Qt.RightEdge,Qt.BottomEdge|Qt.LeftEdge,Qt.BottomEdge|Qt.RightEdge];
  for(const edge of edges){const grip=findChild(test,"resize-edge-"+edge);mouseClick(grip);compare(nativeWindow.edges[nativeWindow.edges.length-1],edge);}
  mouseClick(findChild(page,"desktop-settings-close"));compare(closed.count,1);
 }
 // The folder the wallpaper picker reads is chosen in Settings; the script does the work.
 function test_wallpaper_page_shows_and_changes_the_folder(){
  const wall=open("personalization/wallpaper");verify(wall);
  const helper=findChild(wall,"wallpaper-helper");verify(helper);
  const info={root:"/pics/Wallpapers",default:"/pics/Wallpapers",custom:false,exists:true,count:5,light:2,dark:2,error:""};
  wall.info=info;wait(20);
  compare(findChild(wall,"wallpaper-folder").detail,"/pics/Wallpapers");
  verify(!findChild(wall,"wallpaper-folder-reset").visible);verify(!findChild(wall,"wallpaper-folder-error").visible);
  verify(findChild(wall,"wallpaper-folder-count").visible);
  compare(findChild(wall,"wallpaper-folder-count").title,"5 imágenes");
  compare(findChild(wall,"wallpaper-folder-count").detail,"2 claras · 2 oscuras · 1 sin clasificar");
  helper.running=false;
  mouseClick(findChild(wall,"wallpaper-folder-choose"));
  verify(helper.running);compare(helper.command.slice(-2),["choose-folder","Elegir carpeta de fondos"]);
  verify(helper.command[1].endsWith("scripts/wallpaper-picker.py"));
  helper.running=false;
  wall.info={root:"/gone",default:"/pics/Wallpapers",custom:true,exists:false,count:0,light:0,dark:0,error:""};wait(20);
  verify(findChild(wall,"wallpaper-folder-reset").visible);verify(findChild(wall,"wallpaper-folder-error").visible);
  verify(!findChild(wall,"wallpaper-folder-count").visible);
  mouseClick(findChild(wall,"wallpaper-folder-reset"));
  compare(helper.command.slice(-1),["reset-folder"]);
  helper.running=false;wall.info={root:"/pics/x",default:"/pics/Wallpapers",custom:true,exists:true,count:1,light:0,dark:0,error:"zenity"};wait(20);
  verify(findChild(wall,"wallpaper-folder-error").visible);compare(findChild(wall,"wallpaper-folder-count").title,"1 imagen");
  Language.english=true;wait(20);compare(findChild(wall,"wallpaper-folder-count").title,"1 image");Language.english=false;
 }
 function test_the_strip_of_workspaces_is_chosen_for_each_monitor(){
  const strip=open("windows/strip"),toggle=findChild(strip,"stage-enabled"),laptop=findChild(strip,"stage-mode-eDP-1"),big=findChild(strip,"stage-mode-HDMI-A-1");
  verify(!toggle.checked);verify(!laptop.enabled);compare(laptop.value,"auto");compare(big.value,"fixed");
  mouseClick(toggle);verify(AppearanceSettings.stageEnabled);verify(big.enabled);
  // The shortcut turns it off while the page is open.
  AppearanceSettings.stageEnabled=false;verify(!toggle.checked);AppearanceSettings.stageEnabled=true;verify(toggle.checked);
  laptop.picked("fixed");big.picked("off");compare(laptop.value,"fixed");compare(big.value,"off");
  AppearanceSettings.stageEnabled=false;AppearanceSettings.stageModes={};
 }
 function test_the_settings_search_finds_the_wallpaper_page(){
  const input=findChild(page,"personalization-search");
  input.text="fondos carpeta";settle();compare(page.results.map(r=>r.path),["personalization/wallpaper"]);
  mouseClick(findChild(page,"settings-result-personalization/wallpaper"));compare(page.path,"personalization/wallpaper");
  input.clear();
 }
 function test_every_page_renders_in_light_dark_and_narrow(){
  for(const path of ["system/account","system/display","system/language","system/datetime","personalization/theme","personalization/colors","personalization/dock","personalization/desktop","personalization/countdowns","personalization/focus","personalization/english","personalization/wallpaper","windows/effects","windows/layout","windows/strip","devices/keyboard","devices/mouse","devices/gestures","search/sources"]){
   const item=open(path);verify(item,path);verify(item.contentItem.children.length>0,path);
  }
  for(const mode of ["light","dark"]){Theme.mode=mode;waitForPolish(page);verify(grabImage(page).width===940);}
  test.width=680;test.height=460;tryCompare(page,"width",680);open("personalization/theme");
  verify(page.sidebarWidth<200);
 }
 Component{id:themesComponent;ThemeContent{}}
 // The short panel: the wallpaper, light or dark, and the palettes of the mode in use.
 function test_the_colours_panel_is_short(){
  Theme.mode="dark";Theme.busy=false;Theme.automatic=false;Theme.adaptive=false;Theme.adaptiveVariants=[];Theme.dayTheme="day";Theme.nightTheme="night";Theme.themeId="night";Theme.calls=[];
  const panel=createTemporaryObject(themesComponent,test,{width:300,height:900});verify(panel);wait(120);
  const night=findChild(panel,"theme-card-night"),ocean=findChild(panel,"theme-card-ocean"),note=findChild(panel,"colours-schedule-note");
  verify(night&&ocean);verify(!findChild(panel,"theme-card-day"));verify(night.selected);
  compare(night.y,ocean.y);verify(ocean.x>night.x);verify(night.width>=90&&night.height>=70);
  mouseClick(ocean);compare(Theme.themeId,"ocean");compare(Theme.nightTheme,"night");
  Theme.busy=true;mouseClick(night);compare(Theme.themeId,"ocean");Theme.busy=false;
  verify(!note.visible);Theme.automatic=true;verify(note.visible);Theme.automatic=false;
  const mode=findChild(panel,"colour-mode"),follow=findChild(panel,"adaptive-theme");
  mouseClick(findChild(panel,"colour-mode-switch"));compare(Theme.calls[0],["mode","light"]);compare(Theme.mode,"light");wait(120);
  verify(findChild(panel,"theme-card-day"));verify(!findChild(panel,"theme-card-ocean"));
  mouseClick(mode,40,16);compare(Theme.mode,"dark");verify(mode.on);verify(findChild(panel,"colour-mode-switch").checked);
  verify(!findChild(panel,"adaptive-variants").visible);mouseClick(follow,40,16);compare(Theme.calls[2],["adaptive"]);wait(20);
  verify(findChild(panel,"adaptive-variants").visible);mouseClick(findChild(panel,"adaptive-variant-1"));compare(Theme.adaptiveVariant,1);
  const spy=createTemporaryObject(spyComponent,test,{target:panel,signalName:"settingsRequested"});
  wait(120);mouseClick(findChild(panel,"colours-settings"));compare(spy.count,1);
  Theme.adaptive=false;Theme.adaptiveVariants=[];Theme.adaptiveVariant=0;panel.width=180;wait(120);
  const narrow=findChild(panel,"theme-card-ocean");verify(narrow.x+narrow.width<=panel.width&&narrow.width>=80);
  Theme.themeId="night";Theme.calls=[];
 }
 // Each mode has a palette, with or without the schedule: Dark mode uses it too.
 function test_the_palette_of_each_mode_is_chosen_in_settings(){
  Theme.adaptive=false;Theme.automatic=false;Theme.dayTheme="day";Theme.nightTheme="night";
  const colors=open("personalization/colors"),dark=findChild(colors,"dark-palette"),row=findChild(colors,"dark-palette-row");
  verify(row.visible);verify(findChild(colors,"light-palette-row").visible);compare(dark.value,"night");
  dark.picked("ocean");compare(Theme.nightTheme,"ocean");compare(Theme.dayTheme,"day");
  Theme.adaptive=true;verify(!row.visible);Theme.adaptive=false;Theme.nightTheme="night";
 }
 Component{id:arcComponent;WallpaperArc{}}
 Component{id:spyComponent;SignalSpy{}}
 function arcItems(){return [
  {path:"/w/a.jpg",name:"Night one",mode:"dark"},
  {path:"/w/b.jpg",name:"Café Mañana",mode:"dark"},
  {path:"/w/c.jpg",name:"Eren",mode:"dark"},
  {path:"/w/d.jpg",name:"Sunrise",mode:"light"},
  {path:"/w/e.jpg",name:"Sunset",mode:"light"},
  {path:"/w/f.jpg",name:"Odd one",mode:""}]}
 function names(arc){return arc.shown.map(i=>i.name)}
 // The wallpaper picker has its own search: mode tabs, words and accents.
 function test_wallpaper_arc_filters_by_mode_and_search(){
  Theme.mode="light";
  const arc=createTemporaryObject(arcComponent,test,{width:900,height:380,items:arcItems(),current:"/w/e.jpg"});verify(arc);
  arc.open();wait(150);
  compare(arc.tab,"light");compare(names(arc),["Sunrise","Sunset"]);
  compare(findChild(arc,"wallpaper-tab-light").text,"Claros 2");compare(findChild(arc,"wallpaper-tab-all").text,"Todos 6");
  compare(findChild(arc,"wallpaper-arc").currentIndex,1);
  compare(findChild(arc,"wallpaper-name").text,"Sunset");compare(findChild(arc,"wallpaper-info").text,"Claro · 2 / 2");
  verify(findChild(arc,"wallpaper-current-1").visible);verify(!findChild(arc,"wallpaper-current-0").visible);
  mouseClick(findChild(arc,"wallpaper-tab-all"));wait(100);
  compare(names(arc),["Night one","Café Mañana","Eren","Odd one","Sunrise","Sunset"]);
  const field=findChild(arc,"wallpaper-search");
  field.text="cafe";wait(100);compare(names(arc),["Café Mañana"]);
  field.text="eren";wait(100);compare(names(arc),["Eren"]);
  field.text="claro";wait(100);compare(arc.shown.length,0);field.text="oscuro";wait(100);compare(arc.shown.length,0);
  field.text="zzz";wait(100);compare(arc.shown.length,0);verify(findChild(arc,"wallpaper-notice").visible);
  field.text="";wait(100);compare(arc.shown.length,6);verify(!findChild(arc,"wallpaper-notice").visible);
  compare(findChild(arc,"wallpaper-group"),null);
 }
 // A search ignores light and dark: it finds both, counts them per mode, and gives the tab back.
 function test_wallpaper_arc_search_does_not_tell_light_from_dark(){
  Theme.mode="light";
  const arc=createTemporaryObject(arcComponent,test,{width:900,height:380,items:arcItems(),current:""});verify(arc);
  arc.open();wait(150);
  compare(arc.tab,"light");compare(names(arc),["Sunrise","Sunset"]);
  const field=findChild(arc,"wallpaper-search");
  field.text="e";wait(150);
  compare(arc.tab,"all");compare(names(arc),["Night one","Café Mañana","Eren","Odd one","Sunrise","Sunset"]);
  compare(findChild(arc,"wallpaper-tab-all").text,"Todos 6");compare(findChild(arc,"wallpaper-tab-light").text,"Claros 2");compare(findChild(arc,"wallpaper-tab-dark").text,"Oscuros 3");
  field.text="ere";wait(150);compare(names(arc),["Eren"]);compare(findChild(arc,"wallpaper-tab-all").text,"Todos 1");compare(findChild(arc,"wallpaper-tab-light").text,"Claros 0");
  field.text="";wait(150);
  compare(arc.tab,"light");compare(names(arc),["Sunrise","Sunset"]);compare(findChild(arc,"wallpaper-tab-all").text,"Todos 6");
  // Narrowing by hand while searching is a choice of its own: it stays when the search is cleared.
  field.text="n";wait(150);compare(arc.tab,"all");compare(arc.shown.length,6);
  mouseClick(findChild(arc,"wallpaper-tab-dark"));wait(150);compare(arc.tab,"dark");compare(names(arc),["Night one","Café Mañana","Eren"]);
  field.text="";wait(150);compare(arc.tab,"dark");compare(arc.shown.length,3);
  // Starting from All, a search and its clearing leave All.
  arc.tab="all";wait(100);field.text="sun";wait(150);compare(arc.tab,"all");field.text="";wait(150);compare(arc.tab,"all");
  arc.open();wait(150);compare(arc.tab,"light");
 }
 // Tab and Shift+Tab walk the wallpapers of the theme in use, which is what it opens on.
 function test_wallpaper_arc_tab_and_shift_tab_walk_the_wallpapers_of_the_theme(){
  for(const mode of ["light","dark"]){
   Theme.mode=mode;
   const arc=createTemporaryObject(arcComponent,test,{width:900,height:380,items:arcItems(),current:""});verify(arc);
   arc.open();wait(150);
   compare(arc.tab,mode);
   const ring=names(arc);verify(ring.length>=2);
   compare(arc.focused.name,ring[0]);
   keyClick(Qt.Key_Tab);wait(300);compare(arc.focused.name,ring[1]);
   keyClick(Qt.Key_Tab,Qt.ShiftModifier);wait(300);compare(arc.focused.name,ring[0]);
   keyClick(Qt.Key_Backtab);wait(300);compare(arc.focused.name,ring[ring.length-1]);
   keyClick(Qt.Key_Tab);wait(300);compare(arc.focused.name,ring[0]);
   arc.destroy();
  }
 }
 function test_wallpaper_arc_applies_closes_and_picks_at_random(){
  Theme.mode="dark";
  const arc=createTemporaryObject(arcComponent,test,{width:900,height:380,items:arcItems()});verify(arc);
  const applied=createTemporaryObject(spyComponent,test,{target:arc,signalName:"applyRequested"});
  const closing=createTemporaryObject(spyComponent,test,{target:arc,signalName:"closeRequested"});
  arc.open();wait(150);
  compare(arc.tab,"dark");compare(arc.shown.length,3);
  mouseClick(findChild(arc,"wallpaper-random"));wait(50);
  compare(applied.count,1);verify(arc.shown.some(i=>i.path===applied.signalArguments[0][0]));compare(applied.signalArguments[0][1],false);
  compare(arc.current,applied.signalArguments[0][0]);compare(arc.focused.path,arc.current);
  keyClick(Qt.Key_Return);compare(applied.count,2);compare(applied.signalArguments[1][1],true);compare(applied.signalArguments[1][0],arc.focused.path);
  arc.tab="all";wait(100);
  keyClick(Qt.Key_Down);compare(arc.tab,"light");keyClick(Qt.Key_Down);compare(arc.tab,"dark");keyClick(Qt.Key_Down);compare(arc.tab,"all");keyClick(Qt.Key_Up);compare(arc.tab,"dark");
  keyClick(Qt.Key_Up);keyClick(Qt.Key_Up);compare(arc.tab,"all");wait(100);
  const before=findChild(arc,"wallpaper-arc").currentIndex;keyClick(Qt.Key_Right);wait(300);compare(findChild(arc,"wallpaper-arc").currentIndex,(before+1)%arc.shown.length);
  keyClick(Qt.Key_R,Qt.ControlModifier);wait(50);compare(applied.count,3);
  keyClick(Qt.Key_Escape);compare(closing.count,1);
  arc.items=[];wait(50);compare(arc.shown.length,0);
  mouseClick(findChild(arc,"wallpaper-random"));compare(applied.count,3);
 }
}
'''


I3_STUB = '''pragma Singleton
import QtQuick
QtObject {
 property var defaults: ({privacy:{enabled:true,ipv6:"fe80::1",ip:"192.168.0.2",essid:"Wi-Fi"},modules:[{type:"ipv6",format_up:"%ip"},{type:"wireless",format_up:"W: %essid"},{type:"tztime",format:"%H:%M"}]})
 property var saved: null
 readonly property var settings: saved ?? defaults
 readonly property bool customized: saved !== null
 function copy(){return JSON.parse(JSON.stringify(settings))}
 function setPrivacy(k,v){const n=copy();n.privacy=Object.assign({},n.privacy,{[k]:v});saved=n}
 function setModule(i,k,v){const n=copy();n.modules[i][k]=v;saved=n}
 function reset(){saved=null}
}
'''


class SettingsWindowTests(unittest.TestCase):
    @unittest.skipUnless(RUNNER.exists(), 'Qt Quick Test unavailable')
    def test_settings_window(self):
        schema = json.loads((ROOT / 'config/hypr-options.json').read_text())
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            (root / 'core').mkdir()
            shutil.copytree(ROOT / 'widgets', root / 'widgets')
            shutil.copytree(ROOT / 'panels/settings', root / 'panels/settings')
            for name in ['DesktopPersonalization', 'BarDefaultsPage', 'ThemeContent', 'WallpaperArc']:
                shutil.copyfile(ROOT / 'panels' / f'{name}.qml', root / 'panels' / f'{name}.qml')
            for name in ['ClockFormat.js', 'HyprSettingsLogic.js', 'DesktopStyles.js']:
                shutil.copyfile(ROOT / 'core' / name, root / 'core' / name)
            for name, body in STUBS.items():
                body = body.replace('SCHEMA', json.dumps(schema))
                (root / 'core' / f'{name}.qml').write_text('pragma Singleton\nimport QtQuick\nimport "."\nimport "ClockFormat.js" as Clock\nQtObject{' + body + '}')
            (root / 'core/qmldir').write_text(''.join(f'singleton {n} 1.0 {n}.qml\n' for n in STUBS))
            # Quickshell's plugins only load inside qs: stand-ins for what pages use.
            modules = root / 'imports'
            stubs = {
                'Quickshell': {'Quickshell': 'singleton', 'body': 'property var screens:[{name:"eDP-1",width:1366,height:768},{name:"HDMI-A-1",width:1920,height:1080}];function env(n){return n==="HOME"?"/nonexistent":""} function shellPath(p){return "/nonexistent/"+p}'},
                'Quickshell/Io': {'Process': 'property var command:[];property bool running:false;property var stdout:null',
                                  'StdioCollector': 'property string text:"";signal streamFinished()',
                                  'FileView': 'property string path:"";property bool blockLoading:false;property bool printErrors:true;property bool watchChanges:false;signal loaded();signal fileChanged();function reload(){}function text(){return ""}'},
                'Quickshell/Hyprland': {'Hyprland': 'singleton', 'body': 'property var monitors:({values:[{name:"eDP-1"}]})'},
            }
            for folder, types in stubs.items():
                target = modules / folder
                target.mkdir(parents=True)
                lines = ['module ' + folder.replace('/', '.')]
                if types.get(list(types)[0]) == 'singleton':
                    name = list(types)[0]
                    (target / f'{name}.qml').write_text('pragma Singleton\nimport QtQuick\nQtObject{' + types['body'] + '}')
                    lines.append(f'singleton {name} 1.0 {name}.qml')
                else:
                    for name, body in types.items():
                        (target / f'{name}.qml').write_text('import QtQuick\nQtObject{default property list<QtObject> data;' + body + '}')
                        lines.append(f'{name} 1.0 {name}.qml')
                (target / 'qmldir').write_text('\n'.join(lines) + '\n')
            # A visual type, so it cannot be the plain QtObject used above.
            widgets = modules / 'Quickshell/Widgets'
            widgets.mkdir(parents=True)
            (widgets / 'ClippingRectangle.qml').write_text('import QtQuick\nRectangle{clip:true}')
            (widgets / 'qmldir').write_text('module Quickshell.Widgets\nClippingRectangle 1.0 ClippingRectangle.qml\n')
            shutil.copytree(ROOT / 'modules/desktop', root / 'modules/desktop')
            (root / 'services').mkdir()
            for name in ('Countdowns.js', 'DesktopOutputs.js', 'DesktopWidgets.js', 'FocusTimer.js', 'English.js', 'StageLogic.js'):
                shutil.copyfile(ROOT / 'services' / name, root / 'services' / name)
            (root / 'services/I3StatusState.qml').write_text(I3_STUB)
            (root / 'services/qmldir').write_text('singleton I3StatusState 1.0 I3StatusState.qml\n')
            (root / 'tst_settings.qml').write_text(TEST)
            result = subprocess.run([str(RUNNER), '-import', str(root / 'imports'), '-input', str(root / 'tst_settings.qml')],
                                    env={**os.environ, 'QT_QPA_PLATFORM': 'offscreen'},
                                    capture_output=True, text=True, errors='replace', timeout=60)
            self.assertEqual(result.returncode, 0, result.stdout[-6000:] + result.stderr[-4000:])


if __name__ == '__main__':
    unittest.main()
