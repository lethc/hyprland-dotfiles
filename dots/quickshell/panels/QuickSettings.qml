pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Wayland
import Quickshell.Services.UPower
import Quickshell.Services.Mpris
import QtQuick
import QtQuick.Controls
import "../core"
import "../core/NetworkRate.js" as Rate
import "../widgets"
import "../services/AudioMixerLogic.js" as Audio
import "../services/LauncherGeometry.js" as Geometry
import "../core/DesktopStyles.js" as Styles

PanelWindow {
    id: panel
    required property var audioStatus
    required property var barWindow
    required property var hub
    required property var sunset
    required property string memory
    required property var desktop
    required property var launcherState
    required property var updates
    required property var vpn
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property var status: desktop.quickStatus
    readonly property var player: Mpris.players.values.find(p => p.isPlaying) || Mpris.players.values[0] || null
    readonly property var origin: barWindow.monitor?.lastIpcObject || ({
            x: 0,
            y: 0
        })
    readonly property var availableArea: Geometry.bounds(width, height, barWindow.height, {
        enabled: !DesktopStyle.bottom && DockConfig.enabled && (DockConfig.monitor === "all" || DockConfig.monitor === "focused" || DockConfig.monitor === screen.name),
        position: DockConfig.position,
        iconSize: DockConfig.iconSize,
        magnification: DockConfig.magnification,
        padding: DockConfig.padding,
        margin: DockConfig.margin
    }, DesktopStyle.bottom)
    property bool vpnOpen: false
    property bool wifiOpen: false
    property bool themeOpen: false
    property bool languageOpen: false
    property bool mixerOpen: false
    property bool galleryOpen: false
    property bool openedForDrag: false
    property string selectedControl: ""
    property string detailControl: ""
    readonly property bool detailOpen: vpnOpen || wifiOpen || themeOpen || languageOpen || mixerOpen || detailControl.length > 0
    // The page the column shows, and how deep it is: the control grid, a
    // detail pane, then the mixer opened from a detail. Views slide in from
    // the right when going deeper and from the left when coming back.
    readonly property string viewKey: mixerOpen ? "mixer" : wifiOpen ? "wifi" : vpnOpen ? "vpn" : themeOpen ? "theme"
        : languageOpen ? "language" : detailControl.length > 0 ? "control:" + detailControl : "grid"
    readonly property int viewDepth: mixerOpen ? 2 : detailOpen ? 1 : 0
    property int shownDepth: 0
    readonly property bool viewForward: viewDepth >= shownDepth
    onViewKeyChanged: Qt.callLater(() => panel.shownDepth = panel.viewDepth)
    readonly property var items: ControlCenter.panelIds.map(id => ({
                id,
                shape: ControlCenter.shape(id)
            }))
    readonly property var arrangement: controlGrid.arrangement
    readonly property int contentInset:DesktopStyle.deepin?12:0
    readonly property int controlsTop:DesktopStyle.deepin && !ControlCenter.editing?124:56
    readonly property int controlsBottom:12
    signal powerRequested
    signal systemRequested(string id)
    function handleEscape() {
        if (ControlCenter.editing || BarLayout.unlocked || ControlCenter.drag) {
            ControlCenter.finishEditing();
            return;
        }
        if (selectedControl)
            selectedControl = "";
        else if (detailOpen)
            resetDetails();
        else if (galleryOpen) {
            galleryOpen = false;
            ControlCenter.editing = false;
        } else
            shown = false;
    }
    function refresh() {
        desktop.refreshQuickStatus();
    }
    function run(args) {
        Language.execDetached(args);
        refreshDelay.restart();
    }
    function nodes(id) {
        return ControlCenter.playback.filter(node => Audio.appId(node) === id.slice(6));
    }
    function mediaPlayer(id) {
        return id === "media" ? player : Mpris.players.values.find(p => (p.desktopEntry || p.identity) === id.slice(7));
    }
    function dataFor(id) {
        const meta = ControlCenter.meta(id) || {
            name: id,
            icon: "widgets",
            kind: "system"
        };
        const d = Object.assign({}, meta, {
            enabled: !meta.offline
        });
        const p = (id === "media" || meta.kind === "player") ? mediaPlayer(id) : null;
        if (meta.kind === "app") {
            const app = launcherState.apps.find(app => app.id === id.slice(4));
            d.enabled = !!app;
            d.subtitle = Language.tr("Abrir aplicación", "Open application");
            d.iconSource = app ? desktop.appIcon(app.icon || app.id) : "";
            return d;
        }
        if (meta.kind === "audio") {
            const streams = nodes(id);
            d.enabled = !!streams.length;
            d.slider = true;
            d.value = Audio.percentage(streams);
            d.details = true;
            d.active = !Audio.allMuted(streams);
            d.subtitle = d.enabled ? d.value + "%" : Language.tr("Sin audio activo", "No active audio");
            d.icon = "volume_up";
            if (meta.icon)
                d.iconSource = desktop.appIcon(meta.icon);
            return d;
        }
        if (meta.kind === "player" || id === "media") {
            d.media = true;
            d.canPrevious = !!p?.canGoPrevious;
            d.canNext = !!p?.canGoNext;
            d.canToggle = !!p?.canTogglePlaying;
            d.artwork = p?.trackArtUrl || "";
            d.enabled = !!p;
            d.playing = !!p?.isPlaying;
            d.active = d.playing;
            d.name = p?.trackTitle || meta.name;
            d.subtitle = p?.trackArtist || p?.identity || Language.tr("Nada en reproducción", "Nothing playing");
            d.icon = d.playing ? "pause" : "play_arrow";
            return d;
        }
        switch (id) {
        case "record":
            d.enabled=launcherState.apps.some(app=>/obsproject|^obs(?:$|[.-])/i.test(app.id));
            d.subtitle=d.enabled?"OBS Studio":Language.tr("Grabador no disponible", "Recorder unavailable");
            break;
        case "network":
            d.active = status.wifi === true;
            d.subtitle = d.active ? status.network || "Wi-Fi" : Language.t("Desactivado");
            d.details = true;
            break;
        case "bluetooth":
            d.active = !!adapter?.enabled;
            d.subtitle = d.active ? Language.t("Activado") : Language.t("Desactivado");
            d.details = true;
            d.enabled = !!adapter;
            break;
        case "vpn":
            d.active = vpn.active;
            d.subtitle = vpn.active ? vpn.state.location || "VPN" : "Proton VPN";
            d.details = true;
            break;
        case "theme":
            d.subtitle = Language.t(Theme.displayName);
            d.details = true;
            break;
        case "colour-mode":
            d.active = Theme.mode === "dark";
            // Not a moon: Night light already uses one.
            d.icon = "contrast";
            d.subtitle = d.active ? Language.tr("Oscuro", "Dark") : Language.tr("Claro", "Light");
            d.enabled = !Theme.busy;
            break;
        case "language":
            d.subtitle = Language.displayName;
            d.details = true;
            break;
        case "presentation":
            d.active = PresentationMode.active;
            d.subtitle = PresentationMode.description;
            d.details = true;
            break;
        case "notifications":
            d.active = hub.quiet;
            d.icon = hub.quiet ? "notifications_off" : "notifications";
            d.subtitle = hub.quiet ? Language.t("Activado") : Language.t("Desactivado");
            break;
        case "microphone":
            d.active = status.micMuted === false;
            d.subtitle = d.active ? Language.t("Activado") : Language.t("Silenciado");
            break;
        case "volume":
            d.slider = true;
            d.value = Number(audioStatus?.percentage || 0);
            d.active = audioStatus?.alt !== "muted";
            d.icon = desktop.audioIcon;
            d.enabled = !!audioStatus;
            d.details = true;
            break;
        case "brightness":
            d.slider = true;
            d.minimum = 10;
            d.value = sunset.brightness;
            d.active = true;
            break;
        case "sunset":
            d.active = sunset.enabled;
            d.subtitle = sunset.brightness + "%";
            break;
        case "battery":
            d.subtitle = Math.round(UPower.displayDevice.percentage * 100) + "%";
            break;
        case "ram":
            d.subtitle = memory + "%";
            break;
        case "cpu":
            d.subtitle = desktop.cpu + "%";
            break;
        case "disk":
            d.subtitle = desktop.disk ? desktop.disk.percentage + "%" : "—";
            break;
        case "network-speed":
            d.subtitle = "↓ " + Rate.format(desktop.networkTraffic?.download) + " · ↑ " + Rate.format(desktop.networkTraffic?.upload);
            break;
        case "system":
            d.subtitle = "RAM " + memory + "% · " + Math.floor((status.uptime || 0) / 3600) + "h";
            break;
        case "clock":
            d.subtitle = desktop.controlDate.toLocaleDateString(Language.locale, "ddd d MMM");
            break;
        case "updates":
            d.subtitle = updates.barLabel;
            break;
        }
        return d;
    }
    function resetDetails() {
        detailControl = "";
        wifiOpen = false;
        vpnOpen = false;
        themeOpen = false;
        languageOpen = false;
        mixerOpen = false;
    }
    function details(id) {
        resetDetails();
        selectedControl = "";
        shown = true;
        if (id === "network")
            wifiOpen = true;
        else if (id === "vpn")
            vpnOpen = true;
        else if (id === "theme")
            themeOpen = true;
        else if (id === "language") {
            languageOpen = true;
            Language.refresh();
        } else if (id === "volume")
            mixerOpen = true;
        else if (["audio", "player"].includes(ControlCenter.meta(id)?.kind) || ["brightness", "media", "presentation"].includes(id))
            detailControl = id;
        else if (id === "bluetooth") {
            shown = false;
            run(["bluedevil-wizard"]);
        } else
            trigger(id);
    }
    function trigger(id) {
        const meta = ControlCenter.meta(id);
        if (!meta || !dataFor(id).enabled)
            return;
        if (meta.kind === "app") {
            shown = false;
            launcherState.launch(launcherState.apps.find(app => app.id === id.slice(4)));
            return;
        }
        if (meta.kind === "audio") {
            Audio.toggleMute(nodes(id));
            return;
        }
        if (meta.kind === "player" || id === "media") {
            const p = mediaPlayer(id);
            if (p?.canTogglePlaying)
                p.togglePlaying();
            return;
        }
        switch (id) {
        case "record":{
            const app=launcherState.apps.find(app=>/obsproject|^obs(?:$|[.-])/i.test(app.id));
            if(app){visible=false;launcherState.launch(app);}break;
        }
        case "screenshot":
            visible=false;captureDelay.restart();break;
        case "search":
        case "clipboard":
            visible=false;systemRequested(id);break;
        case "network":
            wifiPane.request("toggle", {
                enabled: !status.wifi
            });
            break;
        case "bluetooth":
            if (adapter)
                adapter.enabled = !adapter.enabled;
            break;
        case "vpn":
            details("vpn");
            break;
        case "theme":
            details("theme");
            break;
        case "colour-mode":
            Theme.toggleMode();
            break;
        case "language":
            details("language");
            break;
        case "presentation":
            details(id);
            break;
        case "notifications":
            hub.quiet = !hub.quiet;
            if (hub.quiet)
                hub.toastIds = [];
            break;
        case "microphone":
            run(["wpctl", "set-mute", "@DEFAULT_AUDIO_SOURCE@", "toggle"]);
            break;
        case "volume":
            run(["python3", Paths.script("audio-command.py"), "mute", "toggle"]);
            break;
        case "brightness":
            sunset.setBrightness(sunset.brightness <= 10 ? 100 : 10);
            break;
        case "sunset":
            sunset.request("toggle");
            break;
        case "lock":
            shown = false;
            run(["sh", "-c", "pidof hyprlock || python3 \"$HOME/.config/hypr/lock/lock.py\" || hyprlock"]);
            break;
        case "power":
            shown = false;
            powerRequested();
            break;
        case "launcher":
            shown = false;
            barWindow.dockState.launchpadRequested(screen.name);
            break;
        case "settings":
            shown = true;
            galleryOpen = true;
            ControlCenter.editing = true;
            break;
        default:
            shown = false;
            systemRequested(id);
            break;
        }
    }
    Timer {id:captureDelay;interval:200;onTriggered:Language.execDetached([Quickshell.env("HOME")+"/.scripts/utils/screenshot","screenshot"])}
    function setValue(id, value) {
        if (id === "brightness")
            sunset.setBrightness(value);
        else if (id === "volume") {
            const delta = Math.round(value) - Number(audioStatus?.percentage || 0);
            if (delta)
                run(["python3", Paths.script("audio-command.py"), "change", (delta > 0 ? "+" : "") + delta + "%"]);
        } else if (id.startsWith("audio:"))
            Audio.setPercentage(nodes(id), value);
    }
    function mediaCommand(id, command) {
        const p = mediaPlayer(id);
        if (!p)
            return;
        if (command === "previous" && p.canGoPrevious)
            p.previous();
        else if (command === "next" && p.canGoNext)
            p.next();
        else if (!["previous", "next"].includes(command) && p.canTogglePlaying)
            p.togglePlaying();
    }
    function openOptions(id) {
        shown = true;
        selectedControl = id;
    }
    function point(item, x, y) {
        const p = item.mapToItem(panel.contentItem, x, y);
        return Qt.point(origin.x + p.x, origin.y + p.y);
    }
    function startDrag(id, source, item, x, y) {
        const p = point(item, x, y);
        ControlCenter.beginDrag(id, source, screen.name, p.x, p.y);
    }
    function moveDrag(item, x, y) {
        const p = point(item, x, y);
        ControlCenter.updateDrag(p.x, p.y);
    }
    function endDrag(item, x, y) {
        const p = point(item, x, y);
        ControlCenter.finishDrag(p.x, p.y);
    }
    function updateRegions() {
        const p = controls.mapToItem(panel.contentItem, 0, 0);
        ControlCenter.setRegion(screen.name, "panel", visible && !detailOpen ? {
            x: origin.x + p.x,
            y: origin.y + p.y,
            width: controls.width,
            height: controls.height
        } : {
            x: 0,
            y: 0,
            width: 0,
            height: 0
        });
        ControlCenter.setRegion(screen.name, "boxes", controlGrid.currentBoxes().map(b => ({
                    id: b.id,
                    x: origin.x + p.x + b.x,
                    y: origin.y + p.y + b.y - controls.contentY,
                    width: b.width,
                    height: b.height
                })));
    }
    // Do not steal the bar's native pointer grab while it is dragging into this surface.
    // Keep native keyboard interactivity stable while the button is held.
    // Changing it on drag start makes Hyprland release the bar's pointer grab.
    // `shown` is the logical state; the surface stays mapped for the exit
    // animation, without keyboard or input, so it never blocks what follows.
    property bool shown: false
    WlrLayershell.keyboardFocus: openedForDrag || !shown ? WlrKeyboardFocus.None : WlrKeyboardFocus.Exclusive
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-settings"
    screen: barWindow.screen
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    visible: shown || closeHold.running
    mask: Region {
        x: 0
        y: DesktopStyle.bottom ? 0 : panel.barWindow.height
        width: panel.shown ? panel.width : 0
        height: panel.shown ? panel.height - panel.barWindow.height : 0
    }
    Timer {
        id: closeHold
        interval: 180
    }
    onShownChanged: {
        if (shown) {
            closeHold.stop();
            refresh();
            sunset.request("status");
        } else {
            closeHold.restart();
        }
    }
    onVisibleChanged: {
        if (!visible) {
            if (ControlCenter.drag?.output === screen.name)
                ControlCenter.cancelDrag("settings hidden");
            resetDetails();
            galleryOpen = false;
            selectedControl = "";
            ControlCenter.editing = false;
        }
        Qt.callLater(updateRegions);
    }
    onOriginChanged: Qt.callLater(updateRegions)
    onItemsChanged: Qt.callLater(updateRegions)
    onDetailOpenChanged: Qt.callLater(updateRegions)
    Timer {
        id: refreshDelay
        interval: 500
        onTriggered: panel.refresh()
    }
    Connections {
        target: panel.vpn
        function onAuthenticationRequested() {
            panel.shown = false;
        }
    }
    Connections {
        target: ControlCenter
        function onEditingFinished() {
            panel.galleryOpen = false;
            panel.selectedControl = "";
        }
        function onDragStarted(output) {
            if (output !== panel.screen.name || ControlCenter.drag?.barOnly)
                return;
            panel.openedForDrag = !panel.shown;
            panel.shown = true;
        }
        function onDragCompleted(place) {
            if (panel.openedForDrag && ["gallery", "cancel"].includes(place))
                panel.shown = false;
            panel.openedForDrag = false;
        }
    }
    FocusScope {
        anchors.fill: parent
        Rectangle {
            width: panel.width
            height: panel.barWindow.height
            y: DesktopStyle.barY(panel.height,panel.barWindow.height)
            z: 990
            color: Theme.alpha(Theme.accent, .18)
            enabled: false
            visible: BarLayout.unlocked && ControlCenter.drag !== null && ControlCenter.destination(ControlCenter.drag.x, ControlCenter.drag.y).place === "bar"
        }
        focus: true
        Keys.onEscapePressed: panel.handleEscape()
        MouseArea {
            anchors.fill: parent
            onClicked: {
                panel.selectedControl = "";
                panel.shown = false;
            }
        }
        Item {
            id: column
            width: panel.height < 850 ? 312 : 344
            x: panel.availableArea.x + panel.availableArea.width - width
            y: DesktopStyle.bottom ? Math.max(14,panel.height-panel.barWindow.height-height-14) : panel.barWindow.height + 14
            height: Styles.quickSettingsHeight(panel.height,DesktopStyle.bottom ? panel.availableArea.height : panel.availableArea.y+panel.availableArea.height-panel.barWindow.height-14,controlGrid.height+panel.controlsTop+panel.controlsBottom,panel.detailOpen,DesktopStyle.deepin)
            onXChanged: Qt.callLater(panel.updateRegions)
            onYChanged: Qt.callLater(panel.updateRegions)
            onHeightChanged: Qt.callLater(panel.updateRegions)
            Keys.onEscapePressed: panel.handleEscape()
            focus: true
            BarReveal {
                shown: panel.shown
            }
            GlassSurface {
                anchors.fill:parent
                visible:DesktopStyle.deepin
                MouseArea{anchors.fill:parent}
            }
            GlassSurface {
                id: header
                embedded:DesktopStyle.deepin
                width: parent.width
                height: 44
                radius:DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 6 : DesktopStyle.deepin ? 12 : 18)
                MouseArea {
                    anchors.fill: parent
                }
                // Whose settings these are; opens the account page.
                Rectangle {
                    id: accountButton
                    objectName: "quick-settings-account"
                    x: 8
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(accountName.implicitWidth + 48, headerActions.x - x - 8)
                    height: 34
                    radius: DesktopStyle.i3 ? 0 : 17
                    color: accountMouse.containsMouse || activeFocus ? Appearance.hover : "transparent"
                    activeFocusOnTab: true
                    Accessible.role: Accessible.Button
                    Accessible.name: Language.tr("Tu cuenta", "Your account")
                    Keys.onReturnPressed: panel.systemRequested("account")
                    Keys.onSpacePressed: panel.systemRequested("account")
                    UserAvatar {
                        id: accountAvatar
                        x: 3
                        anchors.verticalCenter: parent.verticalCenter
                        width: 28
                        height: 28
                        current: panel.shown
                    }
                    Text {
                        id: accountName
                        x: 39
                        width: parent.width - x - 9
                        anchors.verticalCenter: parent.verticalCenter
                        text: accountAvatar.userName
                        elide: Text.ElideRight
                        color: Theme.text
                        font.family: Appearance.uiFont
                        font.pixelSize: 14
                        font.bold: true
                    }
                    MouseArea {
                        id: accountMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: panel.systemRequested("account")
                    }
                }
                Row {
                    id: headerActions
                    anchors.right: parent.right
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4
                    ChoiceChip {
                        id: editControlsButton
                        property string hint: ControlCenter.editing ? Language.tr("Terminar edición", "Finish editing") : Language.tr("Editar controles", "Edit controls")
                        Accessible.name: hint
                        ControlToolTip {
                            parent: editControlsButton
                            text: editControlsButton.hint
                            visible: editControlsButton.hovered
                        }

                        width: 28
                        text: ControlCenter.editing ? "✓" : "✎"
                        onClicked: {
                            ControlCenter.editing = !ControlCenter.editing;
                            if (!ControlCenter.editing)
                                panel.galleryOpen = false;
                        }
                    }
                    ChoiceChip {
                        id: addControlsButton
                        property string hint: Language.tr("Añadir controles", "Add controls")
                        Accessible.name: hint
                        ControlToolTip {
                            parent: addControlsButton
                            text: addControlsButton.hint
                            visible: addControlsButton.hovered
                        }

                        width: 28
                        text: "+"
                        onClicked: {
                            panel.galleryOpen = !panel.galleryOpen;
                            ControlCenter.editing = panel.galleryOpen;
                        }
                    }
                    ChoiceChip {
                        id: closeSettingsButton
                        property string hint: Language.tr("Cerrar ajustes rápidos", "Close quick settings")
                        Accessible.name: hint
                        ControlToolTip {
                            parent: closeSettingsButton
                            text: closeSettingsButton.hint
                            visible: closeSettingsButton.hovered
                        }

                        width: 28
                        text: "×"
                        onClicked: panel.shown = false
                    }
                }
            }
            Row {
                x:panel.contentInset;y:56;width:parent.width-2*panel.contentInset;height:60;spacing:6
                visible:DesktopStyle.deepin && !panel.detailOpen && !ControlCenter.editing
                Repeater {
                    model:["screenshot","record","clipboard","system"]
                    DeepinControlFace {
                        required property string modelData
                        width:(parent.width-18)/4;height:60;shape:"circle";info:panel.dataFor(modelData)
                        enabled:info.enabled!==false;opacity:enabled?1:.45
                        onTriggered:panel.trigger(modelData)
                    }
                }
            }
            ViewSlide {
                target: controls
                key: panel.viewKey
                forward: panel.viewForward
            }
            Flickable {
                id: controls
                objectName: "controls-grid"
                x: panel.contentInset
                y: panel.controlsTop
                width: Math.max(0,parent.width-2*panel.contentInset)
                height: Math.max(0,parent.height-y-panel.controlsBottom)
                visible: !panel.detailOpen
                contentHeight: controlGrid.height
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                onContentYChanged: panel.updateRegions()
                onHeightChanged: Qt.callLater(panel.updateRegions)
                ScrollBar.vertical: ScrollBar {
                    width: 4
                    policy: ScrollBar.AsNeeded
                }
                ControlGrid {
                    id: controlGrid
                    width: controls.width
                    entries: panel.items
                    provider: panel
                    editing: ControlCenter.editing
                    onGeometryChanged: panel.updateRegions()
                    onTriggered: id => panel.trigger(id)
                    onDetailsRequested: id => panel.details(id)
                    onMenuRequested: id => panel.openOptions(id)
                    onValueCommitted: (id, value) => panel.setValue(id, value)
                    onMediaCommand: (id, command) => panel.mediaCommand(id, command)
                    onResizeRequested: (id, shape) => ControlCenter.resize(id, shape)
                    onRemoved: id => Qt.callLater(() => ControlCenter.move(id, "gallery"))
                    onDragBegin: (id, item, x, y) => panel.startDrag(id, "panel", item, x, y)
                    onDragMove: (item, x, y) => panel.moveDrag(item, x, y)
                    onDragEnd: (item, x, y) => panel.endDrag(item, x, y)
                }
            }


            GlassSurface {
                x: panel.contentInset
                y: 56
                width: parent.width-2*panel.contentInset
                height: parent.height-y-panel.contentInset
                visible: panel.detailOpen
                embedded:DesktopStyle.deepin
                radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 6 : DesktopStyle.deepin?8:20)
                ViewSlide {
                    key: panel.viewKey
                    forward: panel.viewForward
                }
                MouseArea {
                    anchors.fill: parent
                }
                ChoiceChip {
                    id: back
                    visible:!DesktopStyle.deepin || !(panel.wifiOpen || panel.vpnOpen || panel.languageOpen)
                    x: 14
                    y: 12
                    width: 28
                    text: "‹"
                    onClicked: panel.resetDetails()
                }
                WifiPane {
                    id: wifiPane
                    x: DesktopStyle.deepin?0:16
                    y: DesktopStyle.deepin?0:48
                    width: parent.width-(DesktopStyle.deepin?0:32)
                    height: parent.height-y-(DesktopStyle.deepin?0:16)
                    visible: panel.wifiOpen
                    onBack: panel.resetDetails()
                    onChanged: panel.refresh()
                    onAdvanced: {
                        panel.shown = false;
                        panel.run(["nm-connection-editor"]);
                    }
                }
                VpnPane {
                    id: vpnPane
                    x: DesktopStyle.deepin?0:16
                    y: DesktopStyle.deepin?0:48
                    width: parent.width-(DesktopStyle.deepin?0:32)
                    height: parent.height-y-(DesktopStyle.deepin?0:16)
                    visible: panel.vpnOpen
                    vpn: panel.vpn
                    onBack: panel.resetDetails()
                    onTerminalRequested: mode => {
                        panel.shown = false;
                        panel.vpn.terminal(mode);
                    }
                }
                LanguagePane {
                    x: DesktopStyle.deepin?0:16
                    y: DesktopStyle.deepin?0:48
                    width: parent.width-(DesktopStyle.deepin?0:32)
                    height: parent.height-y-(DesktopStyle.deepin?0:16)
                    visible: panel.languageOpen
                    onBack: panel.resetDetails()
                }
                ThemeContent {
                    x: 16
                    y: 48
                    width: parent.width - 32
                    height: parent.height - y - 16
                    visible: panel.themeOpen
                }
                Column {
                    id: presentationPane
                    x: 16
                    y: 48
                    width: parent.width - 32
                    visible: panel.detailControl === "presentation"
                    spacing: 8

                    Text {
                        width: parent.width
                        text: Language.tr("Modo presentación", "Presentation mode")
                        color: Theme.text
                        font.family: Appearance.uiFont
                        font.pixelSize: 14
                        font.bold: true
                    }
                    Text {
                        width: parent.width
                        text: PresentationMode.active ? PresentationMode.description : Language.tr(
                            "Mantiene la pantalla encendida y silencia las notificaciones.",
                            "Keeps the screen awake and silences notifications.")
                        wrapMode: Text.WordWrap
                        color: Theme.muted
                        font.family: Appearance.uiFont
                        font.pixelSize: 12
                    }
                    Repeater {
                        model: [30, 60, 120, 0]
                        ChoiceChip {
                            required property int modelData
                            width: presentationPane.width
                            text: modelData === 0 ? Language.tr("Hasta desactivar", "Until turned off")
                                : modelData + " min"
                            chosen: modelData === 0 && PresentationMode.active && !PresentationMode.timed
                            onClicked: PresentationMode.start(modelData)
                        }
                    }
                    DesktopButton {
                        width: parent.width
                        visible: PresentationMode.active
                        text: Language.tr("Terminar presentación", "End presentation")
                        onClicked: PresentationMode.stop()
                    }
                }
                ControlTile {
                    x: 16
                    y: 48
                    width: parent.width - 32
                    height: 244
                    visible: panel.detailControl.length > 0 && !presentationPane.visible
                    controlId: panel.detailControl
                    shape: "square"
                    info: panel.dataFor(controlId)
                    onTriggered: panel.trigger(controlId)
                    onMediaCommand: command => panel.mediaCommand(controlId, command)
                    onValueCommitted: value => panel.setValue(controlId, value)
                    onMenuRequested: panel.openOptions(controlId)
                    onDetailsRequested: {
                        panel.detailControl = "";
                        panel.mixerOpen = true;
                    }
                }
                Flickable {
                    x: 16
                    y: 48
                    width: parent.width - 32
                    height: parent.height - y - 16
                    visible: panel.mixerOpen
                    clip: true
                    contentHeight: audioMixer.implicitHeight
                    AudioMixer {
                        id: audioMixer
                        width: parent.width
                        active: panel.shown && panel.mixerOpen
                        onAdvancedRequested: {
                            panel.shown = false;
                            panel.run(["pavucontrol"]);
                        }
                    }
                    ScrollBar.vertical: ScrollBar {
                        policy: ScrollBar.AsNeeded
                    }
                }
            }
        }
        ControlGallery {
            id: gallery
            provider: panel
            width: Math.min(750, column.x - 40)
            height: Math.min(720, panel.availableArea.height)
            x: column.x - width - 20
            y: column.y
            visible: panel.galleryOpen
            onSelected: id => panel.openOptions(id)
            // Side panels enter from the column they belong to.
            ViewSlide {
                key: panel.galleryOpen
            }
            onCloseRequested: {
                panel.galleryOpen = false;
                ControlCenter.editing = false;
            }
            onDragBegin: (id, item, x, y) => panel.startDrag(id, "gallery", item, x, y)
            onDragMove: (item, x, y) => panel.moveDrag(item, x, y)
            onDragEnd: (item, x, y) => panel.endDrag(item, x, y)
        }
        GlassSurface {
            id: options
            x: Math.max(16, column.x - width - 16)
            y: column.y
            width: 244
            height: optionList.implicitHeight + 24
            radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 6 : 16)
            visible: panel.selectedControl.length > 0
            ViewSlide {
                key: panel.selectedControl
            }
            MouseArea {
                anchors.fill: parent
            }
            Column {
                id: optionList
                x: 12
                y: 12
                width: parent.width - 24
                spacing: 5
                Text {
                    width: parent.width
                    text: ControlCenter.meta(panel.selectedControl)?.name || ""
                    elide: Text.ElideRight
                    color: Theme.text
                    font.family: Appearance.uiFont
                    font.pixelSize: 13
                    font.bold: true
                }
                ChoiceChip {
                    width: parent.width
                    text: Language.tr("Abrir control", "Open control")
                    onClicked: panel.details(panel.selectedControl)
                }
                Repeater {
                    model: [
                        {
                            id: "circle",
                            label: Language.tr("Círculo", "Circle")
                        },
                        {
                            id: "square",
                            label: Language.tr("Cuadrado", "Square")
                        },
                        {
                            id: "pill",
                            label: Language.tr("Pastilla", "Pill")
                        },
                        {
                            id: "wide",
                            label: Language.tr("Pastilla ancha", "Wide pill")
                        }
                    ]
                    ChoiceChip {
                        required property var modelData
                        width: optionList.width
                        text: modelData.label
                        chosen: ControlCenter.shape(panel.selectedControl) === modelData.id
                        onClicked: ControlCenter.resize(panel.selectedControl, modelData.id)
                    }
                }
                Repeater {
                    model: [
                        {
                            id: "panel",
                            label: Language.tr("Mover a ajustes rápidos", "Move to quick settings")
                        },
                        {
                            id: "bar",
                            label: Language.tr("Mover a la barra superior", "Move to menu bar")
                        },
                        {
                            id: "gallery",
                            label: Language.tr("Guardar en la galería", "Store in gallery")
                        }
                    ]
                    ChoiceChip {
                        required property var modelData
                        width: optionList.width
                        text: modelData.label
                        onClicked: {
                            ControlCenter.placeFromMonitor(panel.screen.name,panel.selectedControl,modelData.id);
                            panel.selectedControl = "";
                        }
                    }
                }
                ChoiceChip {
                    width: parent.width
                    text: Language.t("Cerrar")
                    onClicked: panel.selectedControl = ""
                }
            }
        }
        ControlTile {
            visible: ControlCenter.drag !== null && ControlCenter.drag.output === panel.screen.name
            enabled: false
            z: 1000
            ghost: true
            x: (ControlCenter.drag?.x || 0) - panel.origin.x - width / 2
            y: (ControlCenter.drag?.y || 0) - panel.origin.y - height / 2
            width: 82
            height: 82
            shape: "circle"
            controlId: ControlCenter.drag?.id || ""
            info: panel.dataFor(controlId)
        }
    }

    BusyCursor { busy: Theme.busy || Language.busy }
}
