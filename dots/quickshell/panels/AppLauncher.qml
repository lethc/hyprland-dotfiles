pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import QtQuick
import QtQuick.Controls
import "../core"
import "../widgets"
import "../services/WebSearchLogic.js" as WebSearch
import "../services/UniversalSearchLogic.js" as SearchLogic
import "../services/LauncherGeometry.js" as LauncherGeometry
import "../core/DesktopStyles.js" as DesktopStyles
import "../services/EmojiLogic.js" as EmojiLogic
import "../services/AppIndexLogic.js" as AppIndex

PanelWindow {
    id: launcher
    property bool opened: false
    required property var barWindow
    // WorkspaceLayoutState of this bar, for the Layout mode.
    property var workspaceLayouts: null
    required property var dockState
    required property var resolveIcon
    required property var state
    readonly property var universal: state.universal
    readonly property var searchArea: LauncherGeometry.bounds(width, height, barWindow.height, {
        enabled: !DesktopStyle.bottom && DockConfig.enabled && (DockConfig.monitor === "all" || DockConfig.monitor === "focused" || DockConfig.monitor === screen.name),
        position: DockConfig.position,
        iconSize: DockConfig.iconSize,
        magnification: DockConfig.magnification,
        padding: DockConfig.padding,
        margin: DockConfig.margin
    }, DesktopStyle.bottom)
    property string requestedMode: "all"
    // i3 style: dmenu's colours, square corners and a monospace font.
    readonly property bool i3: DesktopStyle.i3
    readonly property var i3Menu: DesktopStyle.i3Colors.menu
    readonly property string uiFont: i3 ? DesktopStyle.monoFont : Appearance.uiFont
    readonly property color ink: i3 ? i3Menu.text : Theme.text
    readonly property color inkMuted: i3 ? i3Menu.muted : Theme.muted
    readonly property color inkAccent: i3 ? i3Menu.selectedText : Theme.accent
    readonly property color selFill: i3 ? i3Menu.selectedBackground : Appearance.selection
    readonly property color hoverFill: i3 ? i3Menu.hover : Appearance.hover
    readonly property color controlFill: i3 ? i3Menu.background : Appearance.control
    readonly property bool deepinCompact:DesktopStyle.deepin && mode==="all" && !query.text && !preferencesOpen && !previewOpen && !navigationActive
    property string mode: "all"
    property string scopePath: ""
    property string kind: ""
    property string chosenEngine: ""
    property bool choosingDefault: false
    property string savedWebQuery: ""
    property bool preferencesOpen: false
    property bool previewOpen: false
    property bool navigationActive: false
    property bool showPath: false
    property int selected: 0
    property var previewItem: null
    readonly property var modes: SearchLogic.modes(Language.english)
    readonly property var currentMode: modes.find(m => m.id === mode) || modes[0]
    readonly property bool translating: mode === "translate"
    readonly property bool emojiMode: mode === "emoji"
    readonly property bool dictionaryMode: mode === "dictionary"
    readonly property bool fileMode: !translating && !dictionaryMode && (["files", "places", "wallpaper"].includes(mode) || query.text.startsWith("/") || /(?:ext|type|kind|tag|tipo|etiqueta):/.test(query.text) || query.text.startsWith("#"))
    readonly property var defaultEngine: WebSearch.engine(universal.engines, AppearanceSettings.webSearchEngine)
    readonly property var webIntent: WebSearch.intent(universal.engines, AppearanceSettings.webSearchEngine, chosenEngine, query.text)
    readonly property var matches: buildResults()
    readonly property bool grid: !query.text && !previewOpen && mode === "files"
    // Apps without a query: the whole catalogue, with an A–Z index at the edge.
    readonly property bool appIndex: mode === "apps" && !query.text && !preferencesOpen
    readonly property bool alphabetical: appIndex && state.alphabetical
    // Fondos: a list with the selected wallpaper previewed large beside it.
    readonly property bool wallpaperMode: mode === "wallpaper"
    readonly property real previewSplit: wallpaperMode ? .36 : .50
    // As wide as a 16:9 wallpaper fits the height left for it, so short
    // screens get a narrower launcher instead of empty space beside the image.
    readonly property real wallpaperWidth: {
        const imageHeight=dialog.height-120-16-56-36;
        return Math.max(860,Math.min(1360,imageHeight*16/9/(1-previewSplit)+60));
    }
    // Closing the preview (× or Esc) keeps it closed until Fondos is opened again.
    property bool wallpaperPreviewDismissed: false
    readonly property var filters: [
        {id:"",label:Language.tr("Todos", "All")}, {id:"pdf",label:"PDF"},
        {id:"documents",label:Language.tr("Documentos", "Documents")},
        {id:"images",label:Language.tr("Imágenes", "Images")}, {id:"video",label:Language.tr("Vídeo", "Video")},
        {id:"audio",label:Language.tr("Audio", "Audio")}, {id:"folders",label:Language.tr("Carpetas", "Folders")}
    ]
    function icon(app) { return app.icon?.startsWith("/") ? "file://" + app.icon : resolveIcon(app.icon || app.id); }
    // Opens the A–Z list at a letter, with its first application selected.
    function showLetter(letter) {
        state.setAlphabetical(true);
        const index=matches.findIndex(m=>m.letter===letter);
        if (index<0) return;
        selected=index;
        results.positionViewAtIndex(index,ListView.Beginning);
        results.pickedLetter=letter;results.pickedY=results.contentY;
        query.forceActiveFocus();
    }
    function setAlphabetical(value) {
        state.setAlphabetical(value);
        selected=0;results.positionViewAtBeginning();query.forceActiveFocus();
    }
    function appResult(app) { return {source: "app", letter: AppIndex.letter(app.name), id: app.id, title: app.name, subtitle: app.genericName || app.id, app: app, icon: app.icon}; }
    // Workspace layouts matching `text` (name, description or "layout").
    function layoutResults(text) {
        const current=workspaceLayouts?.mode || "";
        const words=text.toLocaleLowerCase().trim().split(/\s+/).filter(Boolean);
        return (workspaceLayouts?.layouts || []).filter(l=>{
            const haystack=(l.name+" "+l.shortName+" "+l.detail+" layout diseño workspace").toLocaleLowerCase();
            return words.every(w=>haystack.includes(w));
        }).map(l=>({source:"layout",id:l.id,title:l.name,
            subtitle:l.detail+(l.id===current ? Language.tr(" · actual", " · current") : ""),icon:l.id===current ? "check" : l.icon}));
    }
    // Desktop styles (i3, Deepin, Kali…) matching `text`.
    function styleResults(text) {
        const words=text.toLocaleLowerCase().trim().split(/\s+/).filter(Boolean);
        return DesktopStyles.catalog(Language.english).filter(s=>{
            const haystack=(s.id+" "+s.title+" "+s.subtitle+" estilo tema escritorio desktop style theme").toLocaleLowerCase();
            return words.every(w=>haystack.includes(w));
        }).map(s=>({source:"style",id:s.id,title:s.title,
            subtitle:s.subtitle+(s.id===AppearanceSettings.desktopStyle ? Language.tr(" · actual", " · current") : ""),
            icon:s.id===AppearanceSettings.desktopStyle ? "check" : "desktop_windows"}));
    }
    // Colour palettes (Theme profiles) matching `text`; light or dark included.
    function colorResults(text) {
        const words=text.toLocaleLowerCase().trim().split(/\s+/).filter(Boolean);
        // First, the palette that follows the wallpaper: Enter turns it on or off.
        const adaptiveText=("adaptativo adaptive fondo de pantalla wallpaper automatico automatic color colour colores tema theme paleta palette").toLocaleLowerCase();
        const adaptive=words.every(w=>adaptiveText.includes(w)) ? [{source:"palette",adaptive:true,id:Theme.adaptiveId,
            title:Language.tr("Adaptativo · fondo de pantalla", "Adaptive · wallpaper"),scheduled:Theme.adaptive,
            subtitle:Theme.adaptive ? Language.tr("Activado: los colores siguen al fondo de pantalla · Enter lo desactiva", "On: the colours follow the wallpaper · Enter turns it off")
                : Language.tr("Toma los colores del fondo de pantalla y mantiene el modo claro u oscuro actual", "Takes the colours from the wallpaper and keeps the current light or dark mode"),
            icon:"wallpaper"}] : [];
        return adaptive.concat(Theme.palettes.filter(c=>{
            const kind=c.mode==="light" ? "claro light" : "oscuro dark";
            const haystack=(c.id+" "+c.name+" "+kind+" color colour colores tema theme paleta palette").toLocaleLowerCase();
            return words.every(w=>haystack.includes(w));
        }).map(c=>{
            // The palette the automatic light/dark switch uses for this mode.
            const scheduled=c.id===(c.mode==="light" ? Theme.dayTheme : Theme.nightTheme);
            return {source:"palette",id:c.id,title:Language.t(c.name),scheduled:scheduled,
                subtitle:(c.mode==="light" ? Language.tr("Claro", "Light") : Language.tr("Oscuro", "Dark"))
                    +(scheduled ? (c.mode==="light" ? Language.tr(" · predeterminado de día", " · day default") : Language.tr(" · predeterminado de noche", " · night default")) : "")
                    +(c.id===Theme.themeId ? Language.tr(" · actual", " · current") : ""),
                icon:"palette"};
        }));
    }
    function buildResults() {
        if (translating || emojiMode || dictionaryMode) return [];
        if (mode === "colors") return colorResults(query.text);
        if (mode === "layout") return layoutResults(query.text);
        if (mode === "style") return styleResults(query.text);
        if (choosingDefault) return WebSearch.filter(universal.engines, query.text).map(e => ({source:"engine",id:e.value,title:"["+e.value+"]  "+e.label,subtitle:Language.tr("Usar como buscador predeterminado", "Use as default search engine"),icon:"language",iconFile:e.iconFile,logo:true}));
        if (mode === "web") {
            if (webIntent.kind === "engine" || (!chosenEngine && !query.text)) return WebSearch.filter(universal.engines,query.text).map(e => ({source:"engine",id:e.value,title:"["+e.value+"]  "+e.label,subtitle:Language.tr("Escribe el código y Espacio", "Type the code and Space"),icon:"language",iconFile:e.iconFile,logo:true}));
            return query.text.trim() ? [{source:"web",id:webIntent.engine,title:Language.tr("Buscar con ", "Search with ")+(WebSearch.engine(universal.engines,webIntent.engine)?.label || "")+": "+webIntent.query,subtitle:"↵",icon:"language",iconFile:WebSearch.engine(universal.engines,webIntent.engine)?.iconFile || "",logo:true,query:webIntent.query}] : [];
        }
        let apps=[];
        if (["all","apps"].includes(mode) && universal.enabledSources.includes("apps") && !query.text.startsWith("/") && !/(?:ext|type|tag|tipo|etiqueta):/.test(query.text) && !query.text.startsWith("#")) {
            // Apps lists them all; All keeps a few before the other sources.
            apps=mode === "apps" ? (query.text || !state.alphabetical ? state.results(query.text) : state.byName()).map(appResult)
                : (query.text ? state.results(query.text) : state.pinnedApps).slice(0,5).map(appResult);
        }
        let items = mode === "apps" ? [] : universal.items;
        if (mode === "all" && query.text.trim() && !fileMode && universal.enabledSources.includes("apps")) {
            const windows=Hyprland.toplevels.values.filter(w=>w?.workspace?.name && w.workspace.name!==DockConfig.minimizedWorkspace && w.lastIpcObject?.mapped!==false)
                .map(w=>({source:"window",id:w.address,title:w.title,subtitle:w.lastIpcObject?.class || "",window:w,icon:"desktop_windows"}));
            items=SearchLogic.filter(windows,query.text).slice(0,5).concat(items);
        }
        // Typing a layout's name in All offers to switch the workspace to it.
        if (mode === "all" && query.text.trim() && !fileMode && universal.enabledSources.includes("actions"))
            items=layoutResults(query.text).concat(styleResults(query.text),items);
        if (mode === "actions" || (mode === "all" && query.text.trim())) {
            const menus=SearchLogic.filter(SearchLogic.flattenMenus(barWindow.globalMenus.items,Language.english,""),query.text);
            if (universal.enabledSources.includes("actions")) items=menus.concat(items);
        }
        if (mode === "all" && query.text.trim() && universal.enabledSources.includes("web") && !fileMode) {
            const engines=WebSearch.filter(universal.engines,query.text);
            const recognized=engines.filter(e => WebSearch.matchScore(e,WebSearch.normalize(query.text)) <= 3);
            if (recognized.length) return recognized.map(e=>({source:"engine",id:e.value,title:"["+e.value+"]  "+e.label,subtitle:Language.tr("Buscar en la web", "Search the web"),icon:"language",iconFile:e.iconFile,logo:true})).concat(apps,items);
            items=items.concat([{source:"web",id:defaultEngine?.value || "g",title:Language.tr("Buscar en la web: ", "Search the web: ")+query.text.trim(),subtitle:defaultEngine?.label || "Google",query:query.text.trim(),icon:"language",iconFile:defaultEngine?.iconFile || "",logo:true}]);
        }
        return apps.concat(items);
    }
    function refresh() {
        if (!opened) return;
        if (translating) { universal.translate(query.text); return; }
        if (dictionaryMode) { universal.define(query.text); return; }
        if (emojiMode) return;
        if (mode === "layout") { workspaceLayouts?.refresh(); return; }
        if (mode === "style" || mode === "colors") return;
        universal.search(mode, kind === "pdf" ? "ext:pdf " + query.text : query.text, scopePath, kind === "pdf" ? "" : kind);
    }
    function setMode(value, text = "") {
        closeTimer.stop();universal.clear();dictionaryPane.reset();
        if (value==="emoji") state.emoji.load();
        mode=value; kind=""; scopePath=""; chosenEngine=""; choosingDefault=false;
        previewOpen=false; preferencesOpen=false; query.text=text; selected=0; navigationActive=false;
        wallpaperPreviewDismissed=false;
        // The list keeps its scroll while its contents do not change.
        results.pickedLetter="";results.positionViewAtBeginning();
        query.forceActiveFocus(); debounce.restart();
        Qt.callLater(showModeChip);
    }
    // Scrolls the mode strip so the chip of the current mode is visible.
    function showModeChip() {
        const chip=modeRow.children[modes.findIndex(m=>m.id===mode)];
        if (chip) modeStrip.scrollTo(Math.min(chip.x, Math.max(modeStrip.contentX, chip.x+chip.width-modeStrip.width)));
    }
    function toggleDefault() {
        if (choosingDefault) { choosingDefault=false;query.text=savedWebQuery; }
        else { savedWebQuery=query.text;choosingDefault=true;query.text=""; }
        selected=0;query.forceActiveFocus();
    }
    function edited() {
        navigationActive=false; selected=0; previewOpen=false;
        if (!choosingDefault) {
            const prefix=SearchLogic.modePrefix(query.text);
            if (prefix) { setMode(prefix.mode,prefix.query); return; }
            const keyword=mode === "all" ? SearchLogic.keywordMode(query.text) : null;
            if (keyword) { setMode(keyword.mode,keyword.query); return; }
            if (["all","web"].includes(mode) && !chosenEngine) {
                const engine=WebSearch.keywordPrefix(universal.engines,query.text);
                if (engine) { mode="web"; chosenEngine=engine.engine; query.text=engine.query; query.cursorPosition=query.text.length; }
            }
        }
        debounce.restart();
    }
    function move(delta) {
        if (!matches.length) return;
        navigationActive=true; selected=(selected+delta+matches.length)%matches.length;
        if (grid) suggestions.positionViewAtIndex(selected,GridView.Contain);
        else { results.pickedLetter="";results.positionViewAtIndex(selected,ListView.Contain); }
        if (previewOpen) look();
    }
    function look() {
        const item=matches[selected];
        if (!item || (!item.path && item.source !== "clipboard")) return;
        previewItem=item; previewOpen=true; universal.look(item);
    }
    function enterFolder(item) {
        scopePath=item.path; mode="files"; query.text=""; kind=""; selected=0; debounce.restart(); query.forceActiveFocus();
    }
    function accept(item = matches[selected], verb = "open") {
        if (!item) {
            if (universal.answer?.copy) copy(universal.answer.copy);
            return;
        }
        if (item.source === "engine") {
            if (choosingDefault) { AppearanceSettings.setWebSearchEngine(item.id); choosingDefault=false; query.text=savedWebQuery; }
            else { mode="web"; chosenEngine=item.id; query.text=""; }
            query.forceActiveFocus(); return;
        }
        if (item.kind === "folders" && verb === "open" && query.text.startsWith("/")) { enterFolder(item); return; }
        if (item.source === "app") { state.launch(item.app); opened=false; }
        else if (item.source === "web") {
            const engine=WebSearch.engine(universal.engines,item.id);
            if (engine && item.query) Language.execDetached(["xdg-open",engine.url+encodeURIComponent(item.query)]);
            opened=false;
        } else if (item.source === "window") { dockState.activate(item.window,null); opened=false; }
        else if (item.source === "menu") { barWindow.globalMenus.request("trigger",item.id); opened=false; }
        else if (item.source === "layout") { workspaceLayouts?.choose(item.id); opened=false; }
        else if (item.source === "style") { AppearanceSettings.setDesktopStyle(item.id); opened=false; }
        else if (item.source === "palette" && item.adaptive) { Theme.setAdaptive(!Theme.adaptive); opened=false; }
        else if (item.source === "palette") { Theme.setTheme(item.id); opened=false; }
        else { universal.activate(item,verb); opened=false; }
    }
    // Pins live in clipse's own history (shared with clipse-gui). The worker
    // handles activate before the next search, so refreshing right away
    // already shows the new state; the launcher stays open.
    function togglePinClip(item) {
        universal.activate(item, "pin");
        debounce.restart();
    }
    // Alt+P / "Solo fijados": switch between the whole clipboard and pins,
    // keeping what was typed.
    function togglePinnedOnly() {
        setMode(mode === "pinned" ? "clipboard" : "pinned", query.text);
    }
    function copy(value) { Language.execDetached(["wl-copy","--",value]); }
    // Enter writes the emoji into the window that had focus (when wtype is
    // installed) and copies it; Ctrl+Enter only copies and keeps the picker open.
    function chooseEmoji(entry, keepOpen) {
        const value=EmojiLogic.withSkin(entry,state.emoji.skin);
        state.emoji.use(entry.e);
        if (keepOpen) { copy(value); emojiPane.flash(); query.forceActiveFocus(); return; }
        opened=false;
        Language.execDetached(["python3",Paths.script("emoji-insert.py"),value]);
    }
    // Copies the selected part of the translation, or all of it.
    function copyTranslation() {
        if (!translatePane.copyText) return;
        copy(translatePane.copyText);
        translatePane.showCopied();
    }
    // The browser would open behind the search.
    function openSite(url) {
        if (!url) return;
        Language.execDetached(["xdg-open",url]);
        opened=false;
    }
    // Ctrl+S: es→en becomes en→es and the translation becomes the new text.
    function swapLanguages() {
        const next=universal.swapLanguages();
        if (next) { query.text=next; query.cursorPosition=next.length; }
        debounce.restart();query.forceActiveFocus();
    }
    function key(event) {
        if(deepinCompact && (event.key===Qt.Key_Return || event.key===Qt.Key_Enter)){event.accepted=true;return;}
        const ctrl=!!(event.modifiers & Qt.ControlModifier);
        if (event.key === Qt.Key_Control) { showPath=true; return; }
        const alt=!!(event.modifiers & Qt.AltModifier);
        if (translating && ctrl && event.key === Qt.Key_S) swapLanguages();
        // Ctrl+O / Ctrl+Shift+O: pick the source / target language by typing its name.
        else if (translating && ctrl && event.key === Qt.Key_O) languagePicker.show(event.modifiers & Qt.ShiftModifier ? "to" : "from");
        else if (translating && (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && !(event.modifiers & Qt.ShiftModifier)) {
            if (universal.translation?.text) { copy(universal.translation.text); opened=false; }
        }
        // Ctrl+C copies the translation (or its selected part) unless text is
        // selected in the search field, which then copies as usual.
        else if (translating && ctrl && event.key === Qt.Key_C && universal.translation?.text && !query.selectedText) copyTranslation();
        else if (emojiMode && emojiPane.handleKey(event)) {}
        else if (dictionaryMode && dictionaryPane.handleKey(event)) {}
        else if (ctrl && event.key >= Qt.Key_0 && event.key <= Qt.Key_4) setMode(["all","apps","files","actions","clipboard"][event.key-Qt.Key_0]);
        else if (alt && event.key === Qt.Key_P) togglePinnedOnly();
        else if (event.key === Qt.Key_Escape) {
            if (appMenu.visible) appMenu.visible=false;
            else if (previewOpen) closePreview();
            else if (preferencesOpen) preferencesOpen=false;
            else if (choosingDefault) { choosingDefault=false; query.text=savedWebQuery; }
            else opened=false;
        } else if (ctrl && event.key === Qt.Key_R) { const item=matches[selected]; if (item?.path) accept(item,"reveal"); }
        else if (ctrl && event.key === Qt.Key_P && matches[selected]?.source === "app") state.togglePin(matches[selected].app);
        else if (ctrl && event.key === Qt.Key_P && matches[selected]?.source === "clipboard") togglePinClip(matches[selected]);
        else if (ctrl && event.key === Qt.Key_O && universal.answer?.sites?.length) openSite(universal.answer.sites[0].url);
        else if (ctrl && event.key === Qt.Key_S && universal.answer?.other) universal.swapAnswer();
        else if (ctrl && event.key === Qt.Key_C && !query.selectedText && universal.answer?.copy) copy(universal.answer.copy);
        else if (event.key === Qt.Key_Space && (ctrl || navigationActive || !query.text)) { if (previewOpen) closePreview(); else look(); }
        else if (event.key === Qt.Key_Tab && matches[selected]?.kind === "folders") enterFolder(matches[selected]);
        else if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) move(event.key === Qt.Key_Backtab ? -1 : 1);
        else if (event.key === Qt.Key_Down || event.key === Qt.Key_Up) move(event.key === Qt.Key_Down ? 1 : -1);
        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            if (universal.answer?.copy && !navigationActive) copy(universal.answer.copy);
            else accept();
        } else if (event.key === Qt.Key_Backspace && !query.text && (scopePath || chosenEngine)) { scopePath="";chosenEngine="";debounce.restart(); }
        else return;
        event.accepted=true;
    }
    onMatchesChanged: {
        selected=Math.min(selected,Math.max(0,matches.length-1));
        if (wallpaperMode && opened && !previewOpen && !wallpaperPreviewDismissed && matches.length) Qt.callLater(look);
    }
    function closePreview() { previewOpen=false; if (wallpaperMode) wallpaperPreviewDismissed=true; }
    onOpenedChanged: {
        if (opened) { setMode(requestedMode); Qt.callLater(()=>query.forceActiveFocus()); }
        else { debounce.stop();appMenu.visible=false;universal.cancel();closeTimer.token=universal.serial;closeTimer.restart(); }
    }
    WlrLayershell.keyboardFocus: opened ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-launcher"
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    screen: barWindow.screen
    visible: reveal.retained
    mask: Region { width: launcher.opened ? launcher.width : 0; height: launcher.opened ? launcher.height : 0 }
    anchors { top:true; bottom:true; left:true; right:true }
    OverlayReveal { id: reveal; shown: launcher.opened }
    Timer {
        id:closeTimer
        property int token:0
        interval:170
        onTriggered: {
            if (launcher.opened) return;
            launcher.previewOpen=false;
            if (token===launcher.universal.serial) launcher.universal.clear();
        }
    }
    // Translations and definitions wait for a pause in typing, to spare the services.
    Timer { id:debounce; interval:launcher.translating || launcher.dictionaryMode ? 380 : 120; onTriggered:launcher.refresh() }
    Connections {
        target: launcher.universal
        function onFilesChanged() { if (launcher.opened) indexRefresh.restart(); }
        function onIndexedCountChanged() { if (launcher.opened && !launcher.universal.busy) indexRefresh.restart(); }
    }
    // File index updates refresh file results; a translation does not depend
    // on them, and re-translating would reset a selection in the result.
    Timer { id:indexRefresh; interval:1200; onTriggered:if (!launcher.translating && !launcher.dictionaryMode) launcher.refresh() }
    MouseArea { anchors.fill:parent; enabled:launcher.opened; onClicked:launcher.opened=false }
    GlassSurface {
        id:dialog
        clip:launcher.deepinCompact
        Keys.onPressed:event=>launcher.key(event)
        Keys.onReleased:event=>{if(event.key===Qt.Key_Control)launcher.showPath=false;}
        x:launcher.searchArea.x+(launcher.searchArea.width-width)/2
        y:launcher.deepinCompact?launcher.searchArea.y+Math.min(100,launcher.searchArea.height*.18):launcher.searchArea.y+(launcher.searchArea.height-height)/2-10*(1-reveal.progress)
        opacity:reveal.progress;scale:.97+.03*reveal.progress
        enabled:launcher.opened
        width:Math.min(launcher.previewOpen ? (launcher.wallpaperMode ? launcher.wallpaperWidth : 1120) : 760,launcher.searchArea.width)
        height:launcher.deepinCompact?76:LauncherGeometry.height(launcher.previewOpen && launcher.wallpaperMode ? 760 : launcher.previewOpen || launcher.preferencesOpen ? 650 : launcher.emojiMode ? 580 : launcher.translating ? 440 : launcher.dictionaryMode ? Math.max(440,Math.min(650,209+dictionaryPane.wanted)) : launcher.grid ? 550 : Math.max(260,205+(launcher.scopePath || launcher.chosenEngine ? 25 : 0)+(launcher.universal.answer ? answerCard.wanted+8 : 0)+Math.min(launcher.matches.length,7)*61),launcher.searchArea)
        Behavior on height { NumberAnimation {duration:120;easing.type:Easing.OutCubic} }
        radius:launcher.i3 ? 0 : DesktopStyle.kali ? 6 : DesktopStyle.deepin?12:20
        color:launcher.i3 ? launcher.i3Menu.background : Appearance.panel
        border.width:launcher.i3 ? 1 : 0
        border.color:DesktopStyle.i3Colors.focused.border
        edgeStrength:launcher.i3 ? 0 : DesktopStyle.kali ? .4 : 1
        MouseArea { anchors.fill:parent; onClicked:query.forceActiveFocus() }
        Row {
            x:20;y:18;spacing:12
            Text { text:launcher.currentMode.icon;color:launcher.inkAccent;font.family:"Material Symbols Rounded";font.pixelSize:28;anchors.verticalCenter:parent.verticalCenter }
            Item {
                // Ends the row at width-18, the right edge of the divider, chips and list.
                width:dialog.width-166;height:36
                Text { anchors.verticalCenter:parent.verticalCenter;visible:!query.text;text:launcher.chosenEngine ? WebSearch.engine(launcher.universal.engines,launcher.chosenEngine)?.label || "Web" : launcher.scopePath ? launcher.scopePath.split("/").pop() : launcher.mode === "apps" ? Language.tr("Buscar aplicaciones…", "Search applications…") : launcher.translating ? Language.tr("Texto para traducir…", "Text to translate…") : launcher.dictionaryMode ? Language.tr("Palabra en español o inglés…", "Word in English or Spanish…") : launcher.emojiMode ? Language.tr("Buscar emoji… (corazón, gato, risa)", "Search emoji… (heart, cat, laugh)") : launcher.mode === "layout" ? Language.tr("Elegir el layout del workspace…", "Choose the workspace layout…") : launcher.mode === "style" ? Language.tr("Elegir el estilo del escritorio…", "Choose the desktop style…") : launcher.mode === "colors" ? Language.tr("Elegir los colores…", "Choose the colours…") : Language.tr("Buscar en todas partes…", "Search everywhere…");color:launcher.inkMuted;font.family:launcher.uiFont;font.pixelSize:21 }
                TextInput {
                    id:query;objectName:"universal-search-query"
                    anchors.fill:parent;color:launcher.ink;font.family:launcher.uiFont;font.pixelSize:21
                    verticalAlignment:TextInput.AlignVCenter;clip:true;selectByMouse:true
                    Keys.priority:Keys.BeforeItem
                    Keys.onPressed:event=>launcher.key(event)
                    Keys.onReleased:event=>{ if(event.key===Qt.Key_Control)launcher.showPath=false; }
                    onTextEdited:launcher.edited()
                }
            }
            DesktopButton { text:launcher.preferencesOpen ? "×" : "☷";width:32;onClicked:launcher.preferencesOpen=!launcher.preferencesOpen }
            DesktopButton { text:"×";width:32;onClicked:launcher.opened=false }
        }
        Rectangle {x:18;y:68;width:parent.width-36;height:1;color:launcher.i3 ? launcher.i3Menu.hover : Appearance.divider}
        Flickable {
            id:modeStrip;x:18;y:78;width:parent.width-68;height:34;contentWidth:modeRow.width;clip:true
            flickableDirection:Flickable.HorizontalFlick
            readonly property real scrollLimit: Math.max(0, contentWidth - width)

            function scrollTo(position: real): void {
                cancelFlick();
                contentX = Math.max(0, Math.min(scrollLimit, position));
            }
            Row {
                id:modeRow;spacing:6
                Repeater {
                    model:launcher.modes
                    Rectangle {
                        id:modeChip;required property var modelData
                        width:modeLabel.implicitWidth+22;height:28;radius:launcher.i3?0:DesktopStyle.kali?4:9
                        color:launcher.mode===modelData.id ? launcher.selFill : modeMouse.containsMouse ? launcher.hoverFill : launcher.controlFill
                        Text {id:modeLabel;anchors.centerIn:parent;text:modeChip.modelData.label;color:launcher.mode===modeChip.modelData.id ? launcher.inkAccent : launcher.ink;font.family:launcher.uiFont;font.pixelSize:12;font.bold:launcher.mode===modeChip.modelData.id}
                        MouseArea {id:modeMouse;anchors.fill:parent;hoverEnabled:true;cursorShape:Qt.PointingHandCursor;onClicked:launcher.setMode(modeChip.modelData.id)}
                    }
                }
            }
        }
        MouseArea {
            anchors.fill: modeStrip
            enabled: modeStrip.scrollLimit > 0
            acceptedButtons: Qt.NoButton
            onWheel: event => {
                const pixels = event.pixelDelta.x || event.pixelDelta.y;
                const delta = pixels || (event.angleDelta.x || event.angleDelta.y) / 2;
                event.accepted = delta !== 0;
                if (delta)
                    modeStrip.scrollTo(modeStrip.contentX + delta);
            }
        }
        DesktopButton {
            x:parent.width-44;y:78;width:28;height:28;text:modeStrip.contentX>0 ? "‹" : "›"
            onClicked: modeStrip.scrollTo(modeStrip.contentX > 0 ? 0 : modeStrip.scrollLimit)
        }
        Flickable {
            x:18;y:118;width:parent.width-36;height:32;contentWidth:filterRow.width;clip:true
            visible:launcher.fileMode && !launcher.wallpaperMode // Type filters mean nothing for wallpapers.
            Row {
                id:filterRow;spacing:6
                Repeater {
                    model:launcher.filters
                    Rectangle {
                        id:filterChip;required property var modelData
                        width:filterLabel.implicitWidth+20;height:26;radius:launcher.i3?0:DesktopStyle.kali?4:8
                        color:launcher.kind===modelData.id ? launcher.selFill : launcher.controlFill
                        Text {id:filterLabel;anchors.centerIn:parent;text:filterChip.modelData.label;color:launcher.kind===filterChip.modelData.id ? launcher.inkAccent : launcher.inkMuted;font.family:launcher.uiFont;font.pixelSize:11}
                        MouseArea {anchors.fill:parent;onClicked:{launcher.kind=filterChip.modelData.id;launcher.refresh();query.forceActiveFocus();}}
                    }
                }
            }
        }
        Row {
            id:languageRow;objectName:"translate-languages"
            x:16;y:114;spacing:6;visible:launcher.translating
            SettingsCombo {
                id:fromCombo
                objectName:"translate-from";height:28
                options:launcher.universal.languages
                value:launcher.universal.translateFrom
                onPicked:v=>{launcher.universal.setLanguages(v,launcher.universal.translateTo);launcher.refresh();query.forceActiveFocus();}
            }
            DesktopButton {
                objectName:"translate-swap";width:34;height:28;leftPadding:0;rightPadding:0
                text:"swap_horiz";font.family:"Material Symbols Rounded";font.pixelSize:18
                onClicked:launcher.swapLanguages()
                ToolTip.visible:hovered;ToolTip.text:Language.tr("Intercambiar idiomas (Ctrl+S)", "Swap languages (Ctrl+S)")
            }
            SettingsCombo {
                id:toCombo
                objectName:"translate-to";height:28
                options:launcher.universal.languages.filter(l=>l.value!=="auto")
                value:launcher.universal.translateTo
                onPicked:v=>{launcher.universal.setLanguages(launcher.universal.translateFrom,v);launcher.refresh();query.forceActiveFocus();}
            }
            Text {anchors.verticalCenter:parent.verticalCenter;leftPadding:6;width:Math.max(0,dialog.width-languageRow.x-16-fromCombo.width-toCombo.width-34-3*languageRow.spacing);elide:Text.ElideRight;text:Language.tr("Ctrl+S intercambia · Ctrl+(Shift+)O idioma", "Ctrl+S swaps · Ctrl+(Shift+)O language");color:launcher.inkMuted;font.family:launcher.uiFont;font.pixelSize:11}
        }
        Row {
            id:dictionaryRow;objectName:"dictionary-languages"
            x:16;y:114;spacing:6;visible:launcher.dictionaryMode
            Repeater {
                model:[{code:"es",label:Language.tr("Español", "Spanish")},{code:"en",label:Language.tr("Inglés", "English")}]
                DesktopButton {
                    required property var modelData
                    objectName:"dictionary-"+modelData.code;height:28
                    text:modelData.label
                    primary:dictionaryPane.found && dictionaryPane.language===modelData.code
                    enabled:launcher.universal.definitions[modelData.code]?.state==="found"
                    onClicked:{dictionaryPane.show(modelData.code);query.forceActiveFocus();}
                }
            }
            Text {anchors.verticalCenter:parent.verticalCenter;leftPadding:6;text:Language.tr("Ctrl+S cambia de idioma", "Ctrl+S changes the language");color:launcher.inkMuted;font.family:launcher.uiFont;font.pixelSize:11}
        }
        TranslateLanguagePicker {
            id:languagePicker;objectName:"translate-language-picker"
            launcher:launcher;universal:launcher.universal
            x:languageRow.x+(side==="to" ? toCombo.x : fromCombo.x);y:languageRow.y+34
            onPicked:{launcher.refresh();query.forceActiveFocus();}
            onClosed:query.forceActiveFocus()
            Connections { target:launcher; function onTranslatingChanged(){ if(!launcher.translating) languagePicker.side=""; } function onOpenedChanged(){ if(!launcher.opened) languagePicker.side=""; } }
        }
        Row {
            x:20;y:117;spacing:8;visible:!launcher.fileMode && !launcher.translating && !launcher.emojiMode && !launcher.dictionaryMode
            Text {text:launcher.mode==="web" ? Language.tr("Predeterminado: ", "Default: ")+(launcher.defaultEngine?.label || "Google") : ["clipboard","pinned"].includes(launcher.mode) ? Language.tr("Ctrl + P · Fijar o quitar · Alt + P · Solo fijados", "Ctrl + P · Pin or unpin · Alt + P · Pinned only") : Language.tr("Ctrl + 1–4 · Cambiar de modo", "Ctrl + 1–4 · Switch modes");color:launcher.inkMuted;font.family:launcher.uiFont;font.pixelSize:11}
            DesktopButton {visible:launcher.mode==="web";text:Language.tr("Cambiar", "Change");height:23;onClicked:launcher.toggleDefault()}
            DesktopButton {
                visible:["clipboard","pinned"].includes(launcher.mode);height:23;y:-5
                primary:launcher.mode==="pinned"
                text:"📌 "+Language.tr("Solo fijados", "Pinned only")
                onClicked:{launcher.togglePinnedOnly();query.forceActiveFocus();}
            }
        }
        Row {
            objectName:"launcher-app-order"
            x:body.x+body.width-letterTab.inset-width;y:113;spacing:6;visible:launcher.appIndex
            ChoiceChip {
                height:26;text:Language.tr("Más usadas", "Most used");chosen:!launcher.state.alphabetical
                onClicked:launcher.setAlphabetical(false)
            }
            ChoiceChip {
                height:26;text:"A–Z";chosen:launcher.state.alphabetical
                onClicked:launcher.setAlphabetical(true)
            }
        }
        Row {
            x:20;y:150;spacing:8
            visible:!!launcher.scopePath || !!launcher.chosenEngine
            Text {text:(launcher.scopePath || WebSearch.engine(launcher.universal.engines,launcher.chosenEngine)?.label || "")+"  ×";color:launcher.inkAccent;font.family:launcher.uiFont;font.pixelSize:12
                MouseArea {anchors.fill:parent;onClicked:{launcher.scopePath="";launcher.chosenEngine="";launcher.refresh();query.forceActiveFocus();}}
            }
        }
        Item {
            id:body
            x:14;y:launcher.scopePath || launcher.chosenEngine ? 178 : launcher.wallpaperMode || launcher.emojiMode ? 120 : 153
            width:parent.width-28;height:parent.height-y-(launcher.wallpaperMode ? 16 : 52)
            Rectangle {
                id:answerCard;x:4;y:0;width:launcher.previewOpen ? body.width*launcher.previewSplit-12 : body.width-8
                readonly property var senses:launcher.universal.answer?.senses || []
                // A word with several meanings takes what they need.
                readonly property real wanted:senses.length ? 44+meanings.implicitHeight+30 : 100
                height:launcher.universal.answer && !launcher.preferencesOpen ? wanted : 0
                visible:height>0;color:launcher.selFill;radius:launcher.i3?0:DesktopStyle.kali?4:12
                Text {x:14;y:12;width:answerButtons.x-22;text:launcher.universal.answer?.title || "";textFormat:Text.PlainText;color:launcher.ink;font.family:launcher.uiFont;font.pixelSize:23;font.bold:true;elide:Text.ElideRight}
                Text {x:14;y:44;width:parent.width-28;height:30;visible:!answerCard.senses.length;text:launcher.universal.answer?.subtitle || "";textFormat:Text.PlainText;color:launcher.inkMuted;font.family:launcher.uiFont;font.pixelSize:11;wrapMode:Text.Wrap;elide:Text.ElideRight}
                AnswerSenses {
                    id:meanings
                    x:14;y:44;width:parent.width-28
                    visible:answerCard.senses.length>0
                    senses:answerCard.senses;more:launcher.universal.answer?.more || 0
                    ink:launcher.ink;inkMuted:launcher.inkMuted;inkAccent:launcher.inkAccent
                    onChosen:text=>launcher.copy(text)
                }
                Text {
                    x:14;y:parent.height-20;width:parent.width-28;text:launcher.universal.answer?.provider || ""
                    color:launcher.inkMuted;font.family:launcher.uiFont;font.pixelSize:10;elide:Text.ElideRight
                    ToolTip.visible:sourceMouse.containsMouse && sourceMouse.enabled
                    ToolTip.text:Language.tr("Abrir fuente", "Open source")
                    MouseArea {
                        id:sourceMouse
                        anchors.fill:parent
                        enabled:!!launcher.universal.answer?.url
                        hoverEnabled:true
                        cursorShape:Qt.PointingHandCursor
                        onClicked:Language.execDetached(["xdg-open",launcher.universal.answer.url])
                    }
                }
                Row {
                    id:answerButtons;x:parent.width-12-width;y:10;spacing:8
                    DictionarySites {sites:launcher.universal.answer?.sites || [];visible:sites.length>0;onOpened:url=>launcher.openSite(url)}
                    DesktopButton {
                        objectName:"answer-language"
                        visible:!!launcher.universal.answer?.other
                        text:launcher.universal.answer?.other?.language==="es" ? Language.tr("Español", "Spanish") : Language.tr("Inglés", "English")
                        onClicked:{launcher.universal.swapAnswer();query.forceActiveFocus();}
                        ToolTip.visible:hovered;ToolTip.text:Language.tr("Ver en este idioma (Ctrl+S)", "See it in this language (Ctrl+S)")
                    }
                    DesktopButton {width:32;text:"⧉";onClicked:launcher.copy(launcher.universal.answer?.copy || "")}
                }
            }
            TranslatePane {
                id:translatePane;objectName:"translate-pane"
                anchors.fill:parent;anchors.bottomMargin:4
                visible:launcher.translating && !launcher.preferencesOpen
                universal:launcher.universal
                source:query.text
                onCopyRequested:launcher.copyTranslation()
                onSelectionCopyRequested:text=>{launcher.copy(text);translatePane.showCopied();}
                onTyped:text=>{query.forceActiveFocus();query.insert(query.cursorPosition,text);launcher.edited();}
            }
            DictionaryPane {
                id:dictionaryPane;objectName:"dictionary-pane"
                anchors.fill:parent;anchors.bottomMargin:4
                visible:launcher.dictionaryMode && !launcher.preferencesOpen
                universal:launcher.universal
                source:launcher.dictionaryMode ? query.text : ""
                onCopyRequested:text=>launcher.copy(text)
                onSiteRequested:url=>launcher.openSite(url)
                onFinished:launcher.opened=false
            }
            EmojiPane {
                id:emojiPane;objectName:"emoji-pane"
                anchors.fill:parent;anchors.bottomMargin:2
                visible:launcher.emojiMode && !launcher.preferencesOpen
                launcher:launcher
                store:launcher.state.emoji
                query:launcher.emojiMode ? query.text : ""
                onChosen:(entry,keepOpen)=>launcher.chooseEmoji(entry,keepOpen)
            }
            ListView {
                id:results;objectName:"universal-search-results"
                x:0;y:answerCard.height+(answerCard.height ? 8 : 0)
                width:launcher.previewOpen ? body.width*launcher.previewSplit-12 : body.width-(launcher.appIndex ? letterTab.inset : 0)
                height:body.height-y;clip:true;spacing:3
                // The letter being read. Near the end of the list a letter cannot
                // reach the top, so the one just picked counts until it scrolls.
                property string pickedLetter:""
                property real pickedY:0
                readonly property string letter: {
                    if (!launcher.alphabetical || !count) return "";
                    if (pickedLetter && Math.abs(contentY-pickedY)<1) return pickedLetter;
                    // Below a letter's heading when that is what is on top.
                    const index=Math.max(indexAt(10,contentY+4),indexAt(10,contentY+letterHeight+4));
                    return launcher.matches[Math.max(0,index)]?.letter || "";
                }
                readonly property int letterHeight:26
                section.property:launcher.alphabetical ? "letter" : ""
                section.delegate:Text {
                    required property string section
                    width:results.width;height:results.letterHeight;leftPadding:14;verticalAlignment:Text.AlignVCenter
                    text:section;color:launcher.inkAccent;font.family:launcher.uiFont;font.pixelSize:12;font.bold:true
                }
                // The letter tab is the scroll bar of the A–Z list.
                // Hidden while translating: even empty, it sat above the
                // translation and took the mouse, so text could not be selected.
                visible:!launcher.grid && !launcher.preferencesOpen && !launcher.translating && !launcher.emojiMode && !launcher.dictionaryMode
                model:launcher.matches
                ScrollBar.vertical:ScrollBar {policy:launcher.alphabetical ? ScrollBar.AlwaysOff : ScrollBar.AsNeeded}
                delegate:Rectangle {
                    id:row;required property var modelData;required property int index
                    width:results.width;height:58;radius:launcher.i3?0:DesktopStyle.kali?4:10
                    color:launcher.selected===index ? launcher.selFill : rowMouse.containsMouse ? launcher.hoverFill : "transparent"
                    AppIcon {x:12;y:12;width:34;height:34;visible:row.modelData.source==="app";iconSource:row.modelData.app ? launcher.icon(row.modelData.app) : ""}
                    SearchFileIcon {x:8;y:5;width:48;height:48;visible:!["app","palette"].includes(row.modelData.source);item:row.modelData;thumbs:launcher.universal.thumbs;glyphSize:27}
                    // Colours: a preview of the palette, and a check when it is the
                    // automatic light/dark default.
                    PaletteSwatch {x:6;y:15;visible:row.modelData.source==="palette";paletteId:visible ? row.modelData.id : ""}
                    Text {
                        x:44;y:19;visible:row.modelData.source==="palette" && !!row.modelData.scheduled
                        text:"check";font.family:"Material Symbols Rounded";font.pixelSize:17;font.bold:true
                        color:launcher.selected===row.index ? launcher.ink : Theme.accent
                    }
                    Text {x:64;y:9;width:parent.width-(row.modelData.source==="clipboard" ? 116 : row.modelData.path ? 110 : 80);text:row.modelData.title;textFormat:Text.PlainText;color:launcher.i3 && launcher.selected===row.index ? launcher.i3Menu.selectedText : launcher.ink;font.family:launcher.uiFont;font.pixelSize:13;font.bold:launcher.selected===row.index;elide:Text.ElideRight}
                    Text {x:64;y:32;width:parent.width-(row.modelData.source==="clipboard" ? 116 : row.modelData.path ? 110 : 80);text:SearchLogic.category(row.modelData.source,Language.english)+" · "+(row.modelData.tags ? "#"+row.modelData.tags+" · " : "")+(row.modelData.source==="file" ? SearchLogic.size(row.modelData.size)+" · "+Qt.formatDateTime(new Date(row.modelData.mtime*1000),"dd/MM/yyyy")+" · " : "")+(row.modelData.subtitle || "");textFormat:Text.PlainText;color:launcher.inkMuted;font.family:launcher.uiFont;font.pixelSize:10;elide:Text.ElideMiddle}
                    MouseArea {
                        id:rowMouse;anchors.fill:parent;acceptedButtons:Qt.LeftButton|Qt.RightButton;hoverEnabled:true;cursorShape:Qt.PointingHandCursor
                        onDoubleClicked:launcher.accept(row.modelData)
                        onClicked:event=>{
                            launcher.selected=row.index;
                            if(event.button===Qt.RightButton && row.modelData.app) {
                                const p=rowMouse.mapToItem(launcher.contentItem,event.x,event.y);appMenu.open(row.modelData.app,p.x,p.y);
                            } else if (row.modelData.path && event.button===Qt.LeftButton) { launcher.navigationActive=true;if(launcher.previewOpen)launcher.look();query.forceActiveFocus(); }
                            else if(event.button===Qt.LeftButton) launcher.accept(row.modelData);
                        }
                    }
                    // Pin / unpin (clipboard); filled while pinned.
                    DesktopButton {
                        x:parent.width-72;y:14;width:28;height:28
                        visible:row.modelData.source==="clipboard"
                        primary:!!row.modelData.pinned
                        ToolTip.visible:hovered;ToolTip.delay:500
                        ToolTip.text:row.modelData.pinned ? Language.tr("Quitar de fijados (Ctrl+P)", "Unpin (Ctrl+P)") : Language.tr("Fijar (Ctrl+P)", "Pin (Ctrl+P)")
                        contentItem:Text {
                            text:"keep";horizontalAlignment:Text.AlignHCenter;verticalAlignment:Text.AlignVCenter
                            font.family:"Material Symbols Rounded";font.pixelSize:16
                            font.variableAxes:({"FILL": row.modelData.pinned ? 1 : 0})
                            color:row.modelData.pinned ? Theme.onAccent : Theme.text
                        }
                        onClicked:{launcher.selected=row.index;launcher.togglePinClip(row.modelData);query.forceActiveFocus();}
                    }
                    DesktopButton {
                        x:parent.width-38;y:14;width:28;height:28;text:"⌕"
                        visible:!!row.modelData.path || row.modelData.source==="clipboard"
                        onClicked:{launcher.selected=row.index;launcher.look();query.forceActiveFocus();}
                    }
                }
            }
            // On the launcher's own edge, beside the list and as tall as it.
            LetterTab {
                id:letterTab;objectName:"launcher-letters"
                // Leaves the rim of the panel in sight.
                x:body.width+body.x-width-1;y:0;height:body.height
                readonly property real inset:width+1-body.x+6
                visible:launcher.appIndex
                names:visible ? launcher.state.apps.map(app=>app.name) : []
                current:results.letter
                ink:launcher.ink;inkMuted:launcher.inkMuted;inkAccent:launcher.inkAccent
                selFill:launcher.selFill;restFill:launcher.controlFill
                uiFont:launcher.uiFont
                onPicked:letter=>launcher.showLetter(letter)
            }
            GridView {
                id:suggestions;x:0;y:0;width:body.width;height:body.height;clip:true
                visible:launcher.grid && !launcher.preferencesOpen
                model:launcher.matches
                cellWidth:width/4;cellHeight:124
                ScrollBar.vertical:ScrollBar {policy:ScrollBar.AsNeeded}
                delegate:Rectangle {
                    id:tile;required property var modelData;required property int index
                    width:suggestions.cellWidth-6;height:118;radius:launcher.i3?0:DesktopStyle.kali?4:12
                    color:launcher.selected===index ? launcher.selFill : tileMouse.containsMouse ? launcher.hoverFill : "transparent"
                    SearchFileIcon {anchors.horizontalCenter:parent.horizontalCenter;y:8;width:110;height:72;item:tile.modelData;thumbs:launcher.universal.thumbs;glyphSize:48}
                    Text {x:8;y:86;width:parent.width-16;text:tile.modelData.title;textFormat:Text.PlainText;color:launcher.ink;font.family:launcher.uiFont;font.pixelSize:11;elide:Text.ElideMiddle;horizontalAlignment:Text.AlignHCenter}
                    MouseArea {id:tileMouse;anchors.fill:parent;hoverEnabled:true;cursorShape:Qt.PointingHandCursor;onClicked:{launcher.selected=tile.index;launcher.accept(tile.modelData);}}
                }
            }
            SearchPreview {
                x:body.width*launcher.previewSplit+2;y:0;width:body.width*(1-launcher.previewSplit)-2;height:body.height
                visible:launcher.previewOpen;previewData:launcher.universal.preview
                clipboard:launcher.previewItem?.source==="clipboard"
                recorded:launcher.previewItem?.subtitle||""
                compact:launcher.wallpaperMode
                onCloseRequested:launcher.closePreview()
                onOpenRequested:launcher.accept(launcher.previewItem)
                onRevealRequested:launcher.accept(launcher.previewItem,"reveal")
            }
            ScrollView {
                anchors.fill:parent;visible:launcher.preferencesOpen;clip:true
                Column {
                    width:body.width;spacing:7
                    Text {text:Language.tr("Fuentes de búsqueda", "Search sources");color:launcher.ink;font.family:launcher.uiFont;font.pixelSize:17;font.bold:true}
                    Repeater {
                        model:[{id:"apps",es:"Aplicaciones",en:"Applications"},{id:"files",es:"Archivos y contenido",en:"Files and contents"},{id:"actions",es:"Acciones y menú de la aplicación",en:"Actions and application menu"},{id:"clipboard",es:"Historial de Clipse",en:"Clipse history"},{id:"bookmarks",es:"Marcadores",en:"Bookmarks"},{id:"config",es:"Configuraciones",en:"Configurations"},{id:"herdr",es:"Sesiones Herdr",en:"Herdr sessions"},{id:"web",es:"Buscadores web",en:"Web search engines"},{id:"online",es:"Clima, divisas y diccionario en línea",en:"Online weather, currency and dictionary"}]
                        DesktopButton {
                            required property var modelData
                            width:body.width-8;height:30
                            text:(launcher.universal.enabledSources.includes(modelData.id) ? "✓  " : "○  ")+(Language.english ? modelData.en : modelData.es)
                            onClicked:{launcher.universal.toggleSource(modelData.id);launcher.refresh();}
                        }
                    }
                    DesktopButton {text:Language.tr("Actualizar índice", "Refresh index");onClicked:launcher.universal.reindex()}
                    Text {width:body.width-20;wrapMode:Text.Wrap;text:Language.tr("Raíces, exclusiones y fuentes: config/universal-search.json. Consultas locales privadas; solo las consultas explícitas de clima, divisas y definiciones usan Internet.", "Roots, exclusions and sources: config/universal-search.json. Local queries stay private; only explicit weather, currency and definition queries use the Internet.");color:launcher.inkMuted;font.family:launcher.uiFont;font.pixelSize:11}
                }
            }
            Text {anchors.centerIn:parent;visible:!launcher.translating && !launcher.emojiMode && !launcher.dictionaryMode && !launcher.matches.length && !launcher.universal.answer && !launcher.preferencesOpen;text:launcher.universal.busy ? Language.tr("Buscando…", "Searching…") : Language.tr("Sin resultados · prueba ext:pdf, #etiqueta, /carpeta o palabra?", "No results · try ext:pdf, #tag, /folder or word?");color:launcher.inkMuted;font.family:launcher.uiFont;font.pixelSize:13}
        }
        Text {
            // Fondos needs the room for the preview; errors still show.
            visible:!launcher.deepinCompact && (!launcher.wallpaperMode || !!launcher.universal.error)
            x:22;y:parent.height-36;width:parent.width-44;height:28
            text:launcher.universal.error || (launcher.showPath && launcher.matches[launcher.selected]?.path ? launcher.matches[launcher.selected].path : launcher.emojiMode ? (launcher.state.emoji.canType ? Language.tr("↵ Escribe y copia · Ctrl+↵: copiar y seguir · ← ↑ ↓ →: moverse · Tab: categoría · Alt+0–5: tono de piel · Esc: cerrar", "↵ Types and copies · Ctrl+↵: copy and stay · ← ↑ ↓ →: move · Tab: category · Alt+0–5: skin tone · Esc: close") : Language.tr("↵ Copia y cierra · Ctrl+↵: copiar y seguir · ← ↑ ↓ →: moverse · Tab: categoría · Alt+0–5: tono de piel · Esc: cerrar", "↵ Copies and closes · Ctrl+↵: copy and stay · ← ↑ ↓ →: move · Tab: category · Alt+0–5: skin tone · Esc: close")) : launcher.translating ? Language.tr("↵ Copia la traducción y cierra · Ctrl+C: copiar sin cerrar · Seleccionar copia esa parte · Ctrl+S: intercambiar · Ctrl+O / Ctrl+Shift+O: idioma · Esc: volver", "↵ Copies the translation and closes · Ctrl+C: copy without closing · Selecting copies that part · Ctrl+S: swap · Ctrl+O / Ctrl+Shift+O: language · Esc: back") : launcher.dictionaryMode ? Language.tr("↵ Copia la acepción y cierra · ↑ ↓: elegir · Clic o Ctrl+C: copiar sin cerrar · Ctrl+S: español o inglés · Ctrl+O: RAE o Cambridge · Esc: cerrar", "↵ Copies the meaning and closes · ↑ ↓: choose · Click or Ctrl+C: copy without closing · Ctrl+S: Spanish or English · Ctrl+O: RAE or Cambridge · Esc: close") : launcher.universal.indexing ? Language.tr("Indexando ", "Indexing ")+launcher.universal.indexedCount+Language.tr(" archivos · ya puedes buscar", " files · search is available") : Language.tr("↵ Abrir · ↓ y Espacio: vista previa · Ctrl+R: mostrar · Esc: volver", "↵ Open · ↓ then Space: preview · Ctrl+R: reveal · Esc: back"))
            textFormat:Text.PlainText;color:launcher.universal.error ? launcher.inkAccent : launcher.inkMuted;font.family:launcher.uiFont;font.pixelSize:10;elide:Text.ElideMiddle;verticalAlignment:Text.AlignVCenter
        }
    }
    LauncherAppMenu {id:appMenu;boundsItem:launcher.contentItem;dockState:launcher.dockState;launcherState:launcher.state}
}
