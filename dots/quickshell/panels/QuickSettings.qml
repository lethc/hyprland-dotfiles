pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Io
import Quickshell.Bluetooth
import Quickshell.Wayland
import Quickshell.Services.UPower
import Quickshell.Services.Mpris
import QtQuick
import QtQuick.Controls
import "../core"
import "../widgets"
import "../services/LauncherGeometry.js" as LauncherGeometry

// NOTE: this must stay a focusable PanelWindow, NOT a PopupWindow with
// grabFocus. An xdg_popup grab needs an input serial from an event on the
// parent bar, so opening via IPC keybind (no prior click/hover on the bar)
// fails with "Failed to create grabbing popup". Layer-shell Exclusive
// keyboard focus needs no input serial.
PanelWindow {
    id: panel

    readonly property var adapter: Bluetooth.defaultAdapter
    required property var audioStatus
    required property var barWindow
    required property var hub
    required property var sunset
    required property string memory
    readonly property var player: Mpris.players.values.find(p => p.isPlaying) || Mpris.players.values[0] || null
    property var status: ({})
    required property var vpn
    property bool vpnOpen: false
    property bool wifiOpen: false
    property bool themeOpen: false
    property bool languageOpen: false
    property bool mixerOpen: false
    readonly property var availableArea: LauncherGeometry.bounds(width, height, barWindow.height, {
        enabled: DockConfig.enabled && (DockConfig.monitor === "all" || DockConfig.monitor === "focused" || DockConfig.monitor === screen.name),
        position: DockConfig.position, iconSize: DockConfig.iconSize,
        magnification: DockConfig.magnification, padding: DockConfig.padding, margin: DockConfig.margin
    })

    signal powerRequested

    function refresh() {
        if (!probe.running)
            probe.running = true;
    }
    function run(args) {
        Language.execDetached({command: args, environment: Language.environment});
        delayed.restart();
    }
    function time(value) {
        const n = Math.max(0, Math.floor(value || 0));
        return Math.floor(n / 60) + ":" + String(n % 60).padStart(2, "0");
    }

    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-settings"
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    screen: barWindow.screen
    visible: false

    onVisibleChanged: {
        if (visible) {
            refresh();
            sunset.request("status");
        } else {
            mixerOpen = false;
            wifiOpen = false;
            vpnOpen = false;
            themeOpen = false;
            languageOpen = false;
        }
    }

    Connections {
        function onAuthenticationRequested() {
            panel.visible = false;
        }

        target: panel.vpn
    }
    anchors {
        bottom: true
        left: true
        right: true
        top: true
    }
    Timer {
        id: delayed

        interval: 500

        onTriggered: panel.refresh()
    }
    Timer {
        interval: 4000
        repeat: true
        running: panel.visible

        onTriggered: panel.refresh()
    }
    Process {
        id: probe

        command: ["python3", Paths.script("quick-settings-status.py")]

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    panel.status = JSON.parse(this.text);
                } catch (e) {}
            }
        }
    }
    // Click-outside-to-close (replaces grabFocus auto-dismiss).
    MouseArea {
        anchors.fill: parent

        onClicked: panel.visible = false
    }
    GlassSurface {
        border.width: 0
        color: Appearance.panel
        focus: true
        height: Math.min(panel.vpnOpen ? (vpnPane.adding ? 620 : 440) : panel.wifiOpen ? (wifiPane.selected ? 520 : 430) : panel.themeOpen ? 620 : panel.languageOpen ? 550 : content.implicitHeight + 40 + sessionFooter.height + 14, panel.availableArea.y + panel.availableArea.height - panel.barWindow.height - 8)
        radius: 20
        width: Math.min(408, panel.availableArea.width)
        Behavior on height { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

        Keys.onPressed: event => {
            if (event.key === Qt.Key_Escape) {
                if (panel.wifiOpen || panel.vpnOpen || panel.themeOpen || panel.languageOpen) {
                    panel.wifiOpen = false;
                    panel.vpnOpen = false;
                    panel.themeOpen = false;
                    panel.languageOpen = false;
                } else if (panel.mixerOpen) {
                    panel.mixerOpen = false;
                } else
                    panel.visible = false;
                event.accepted = true;
            }
        }

        anchors {
            right: parent.right
            rightMargin: panel.width - panel.availableArea.x - panel.availableArea.width
            top: parent.top
            topMargin: panel.barWindow.height + 8
        }
        MouseArea {
            anchors.fill: parent
        } // Keep clicks inside the card from dismissing the overlay.
        WifiPane {
            id: wifiPane

            anchors.fill: parent
            anchors.margins: 20
            visible: panel.visible && panel.wifiOpen

            onAdvanced: {
                panel.visible = false;
                Language.execDetached(["nm-connection-editor"]);
            }
            onBack: panel.wifiOpen = false
            onChanged: panel.refresh()
        }
        VpnPane {
            id: vpnPane

            anchors.fill: parent
            anchors.margins: 20
            visible: panel.visible && panel.vpnOpen
            vpn: panel.vpn

            onBack: panel.vpnOpen = false
            onTerminalRequested: mode => {
                panel.visible = false;
                panel.vpn.terminal(mode);
            }
        }
        LanguagePane {
            anchors.fill: parent
            anchors.margins: 20
            visible: panel.visible && panel.languageOpen
            onBack: panel.languageOpen = false
        }
        Item {
            anchors.fill: parent
            anchors.margins: 20
            visible: panel.visible && panel.themeOpen
            ChoiceChip { id: themeBack; text: "‹"; onClicked: panel.themeOpen = false }
            ThemeContent {
                anchors.fill: parent
                anchors.topMargin: themeBack.height + 10
            }
        }
        Flickable {
            id: overview
            anchors.fill: parent
            anchors.margins: 20
            anchors.bottomMargin: 20 + sessionFooter.height + 14
            clip: true
            contentHeight: content.implicitHeight
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: ScrollBar {
                width: 4
                policy: ScrollBar.AsNeeded
                contentItem: Rectangle { implicitWidth: 4; radius: 2; color: Theme.muted; opacity: parent.active ? 0.45 : 0 }
                background: Item {}
            }
            visible: !panel.wifiOpen && !panel.vpnOpen && !panel.themeOpen && !panel.languageOpen

            Column {
                id: content

                spacing: 14
                width: parent.width

                Row {
                    width: parent.width
                    height: 28
                    Label {
                        font.pixelSize: 18
                        font.bold: true
                        height: 28
                        verticalAlignment: Text.AlignVCenter
                        text: Language.t("Ajustes rápidos")
                        width: parent.width - 28
                    }
                    ChoiceChip {
                        width: 28
                        text: "×"
                        onClicked: panel.visible = false
                    }
                }
                HorizontalModuleStrip {
                    id: moduleStrip
                    width: content.width
                    indicatorColor: Theme.muted
                    modules: [
                        Grid {
                            columns: 2
                            spacing: 8

                            Action {
                                active: !!panel.adapter?.enabled
                                enabled: !!panel.adapter
                                subtitle: panel.adapter?.enabled ? Language.t("Activado") : Language.t("Desactivado")
                                expandable: true
                                onExpanded: { panel.visible = false; panel.run(["bluedevil-wizard"]); }
                                symbol: "bluetooth"
                                title: "Bluetooth"

                                onClicked: panel.adapter.enabled = !panel.adapter.enabled
                            }
                            Action {
                                active: panel.status.wifi === true
                                enabled: !wifiPane.busy && panel.status.wifi !== null && panel.status.wifi !== undefined
                                expandable: true
                                subtitle: panel.status.wifi ? panel.status.network || Language.t("Sin conexión") : Language.t("Desactivado")
                                symbol: "wifi"
                                title: "Wi-Fi"

                                onClicked: wifiPane.request("toggle", {
                                    enabled: !panel.status.wifi
                                })
                                onExpanded: panel.wifiOpen = true
                            }
                            Action {
                                expandable: true
                                subtitle: Language.t(Theme.displayName)
                                symbol: "palette"
                                title: Language.tr("Tema de la interfaz", "Interface theme")
                                onClicked: panel.themeOpen = true
                                onExpanded: panel.themeOpen = true
                            }
                            Action {
                                active: panel.vpn.active
                                enabled: !panel.vpn.busy
                                expandable: true
                                subtitle: panel.vpn.active ? (panel.vpn.state.location || panel.vpn.state.serverId) : "Proton VPN"
                                symbol: panel.vpn.active ? "verified_user" : "shield"
                                title: panel.vpn.busy && panel.vpn.operation !== "status" ? Language.t("Procesando VPN…") : panel.vpn.known ? panel.vpn.active ? Language.t("VPN activada") : Language.t("VPN desactivada") : Language.t("VPN · revisar")

                                onClicked: {
                                    panel.vpnOpen = true;
                                    if (panel.vpn.active)
                                        panel.vpn.request("disconnect");
                                    else if (panel.vpn.known)
                                        panel.vpn.connect();
                                }
                                onExpanded: panel.vpnOpen = true
                            }
                            Action {
                                active: !panel.hub.quiet
                                subtitle: panel.hub.quiet ? Language.t("Ventanas silenciadas") : Language.t("Pulsa para silenciar")
                                symbol: panel.hub.quiet ? "notifications_off" : "notifications"
                                title: Language.t("Notificaciones")

                                onClicked: {
                                    panel.hub.quiet = !panel.hub.quiet;
                                    if (panel.hub.quiet)
                                        panel.hub.toastIds = [];
                                }
                            }
                            Action {
                                active: panel.status.micMuted === false
                                enabled: panel.status.micMuted !== null && panel.status.micMuted !== undefined
                                subtitle: panel.status.micMuted ? Language.t("Silenciado") : Language.t("Activado")
                                symbol: panel.status.micMuted ? "mic_off" : "mic"
                                title: Language.t("Micrófono")

                                onClicked: panel.run(["wpctl", "set-mute", "@DEFAULT_AUDIO_SOURCE@", "toggle"])
                            }
                        },
                        Item {
                            implicitHeight: 56
                            Action {
                                expandable: true
                                subtitle: Language.displayName
                                symbol: "translate"
                                title: Language.tr("Idioma de la interfaz", "Interface language")
                                onClicked: { Language.refresh(); panel.languageOpen = true; }
                                onExpanded: { Language.refresh(); panel.languageOpen = true; }
                            }
                        }
                    ]
                }
                Column {
                    spacing: 6
                    width: content.width

                    Row {
                        spacing: 8
                        width: parent.width

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            color: Theme.muted
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 19
                            text: "volume_up"
                            width: 22
                        }
                        Level {
                            id: volume
                            width: parent.width - 22 - mixerToggle.width - 16

                            property real chosen: 0

                            function commit() {
                                const delta = Math.round(chosen) - Number(panel.audioStatus?.percentage || 0);
                                if (delta)
                                    panel.run(["python3", Paths.script("audio-command.py"), "change", (delta > 0 ? "+" : "") + delta + "%"]);
                            }

                            enabled: !!panel.audioStatus

                            onMoved: {
                                chosen = value;
                                if (!pressed)
                                    commit();
                            }
                            onPressedChanged: {
                                if (pressed)
                                    chosen = value;
                                else
                                    commit();
                            }

                            Binding {
                                property: "value"
                                target: volume
                                value: Number(panel.audioStatus?.percentage || 0)
                                when: !volume.pressed
                            }
                        }
                        StatusTile {
                            id: mixerToggle
                            anchors.verticalCenter: parent.verticalCenter
                            implicitWidth: 28
                            icon: panel.mixerOpen ? "expand_less" : "tune"
                            ink: panel.mixerOpen ? Theme.accent : Theme.muted
                            interactive: true
                            tooltipText: panel.mixerOpen ? Language.t("Ocultar volumen por aplicación") : Language.t("Mostrar volumen por aplicación")
                            Accessible.name: tooltipText
                            Accessible.checkable: true
                            Accessible.checked: panel.mixerOpen
                            activeFocusOnTab: true
                            outline: activeFocus ? Theme.accent : "transparent"
                            Keys.onSpacePressed: mixerToggle.clicked()
                            Keys.onReturnPressed: mixerToggle.clicked()
                            onClicked: panel.mixerOpen = !panel.mixerOpen
                        }
                    }
                    AudioMixer {
                        id: appMixer
                        width: parent.width
                        visible: panel.mixerOpen
                        active: panel.visible && panel.mixerOpen && !panel.wifiOpen && !panel.vpnOpen && !panel.themeOpen && !panel.languageOpen
                    }
                    Row {
                        spacing: 8
                        width: parent.width

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            color: Theme.muted
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 19
                            text: "brightness_6"
                            width: 22
                            HoverHandler { id: brightnessHover }
                            ToolTip.visible: brightnessHover.hovered
                            ToolTip.text: Language.t("Brillo de todas las pantallas")
                        }
                        Level {
                            id: brightness
                            width: parent.width - 30

                            property real chosen: 10

                            function commit() {
                                if (enabled)
                                    panel.sunset.setBrightness(chosen);
                            }

                            enabled: true
                            Accessible.name: Language.t("Brillo de todas las pantallas")
                            from: 10

                            onMoved: {
                                chosen = value;
                                if (!pressed)
                                    commit();
                            }
                            onPressedChanged: {
                                if (pressed)
                                    chosen = value;
                                else
                                    commit();
                            }

                            Binding {
                                property: "value"
                                target: brightness
                                value: panel.sunset.brightness
                                when: !brightness.pressed
                            }
                        }
                    }
                    Label {
                        color: Theme.muted
                        font.pixelSize: 11
                        text: Language.t("Volumen ") + (panel.audioStatus?.percentage ?? "—") + Language.t("%  ·  Brillo ") + panel.sunset.brightness + "%"
                    }
                    Text {
                        width: parent.width
                        visible: panel.sunset.error.length > 0
                        text: Language.t(panel.sunset.error)
                        textFormat: Text.PlainText
                        wrapMode: Text.Wrap
                        color: Theme.muted
                        font.family: "Google Sans Flex"
                        font.pixelSize: 11
                    }
                }
                Rectangle {
                    color: Appearance.control
                    height: 124
                    radius: 14
                    width: parent.width

                    Image {
                        id: art

                        asynchronous: true
                        fillMode: Image.PreserveAspectCrop
                        height: 80
                        source: panel.player?.trackArtUrl || ""
                        width: 80
                        x: 14
                        y: 22
                    }
                    Text {
                        anchors.centerIn: art
                        color: Theme.muted
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 36
                        text: "music_note"
                        visible: art.status !== Image.Ready
                    }
                    Column {
                        spacing: 6
                        width: parent.width - 116
                        x: 104
                        y: 14

                        Label {
                            elide: Text.ElideRight
                            font.bold: true
                            text: panel.player?.trackTitle || Language.t("Nada en reproducción")
                            width: parent.width
                        }
                        Label {
                            color: Theme.muted
                            elide: Text.ElideRight
                            font.pixelSize: 11
                            text: panel.player?.trackArtist || Language.t("Abre una aplicación de música o video")
                            width: parent.width
                        }
                        Row {
                            spacing: 10

                            Repeater {
                                model: ["skip_previous", panel.player?.isPlaying ? "pause" : "play_arrow", "skip_next"]

                                Rectangle {
                                    required property int index
                                    required property string modelData

                                    color: mediaMouse.containsMouse ? Appearance.hover : index === 1 ? Appearance.selection : Appearance.control
                                    enabled: !!panel.player && (index === 1 ? panel.player.canTogglePlaying : index === 0 ? panel.player.canGoPrevious : panel.player.canGoNext)
                                    height: 32
                                    opacity: enabled ? 1 : 0.4
                                    radius: 10
                                    width: 38

                                    Text {
                                        anchors.centerIn: parent
                                        color: parent.index === 1 ? Theme.accent : Theme.text
                                        font.family: "Material Symbols Rounded"
                                        font.pixelSize: 24
                                        text: parent.modelData
                                    }
                                    MouseArea {
                                        id: mediaMouse

                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        hoverEnabled: true

                                        onClicked: {
                                            if (parent.index === 0)
                                                panel.player.previous();
                                            else if (parent.index === 1)
                                                panel.player.togglePlaying();
                                            else
                                                panel.player.next();
                                        }
                                    }
                                }
                            }
                        }
                        Label {
                            color: Theme.muted
                            font.pixelSize: 10
                            text: panel.player ? panel.time(panel.player.position) + " / " + panel.time(panel.player.length) : ""
                        }
                    }
                }
            }
        }
        Row {
            id: sessionFooter
            x: 20
            y: parent.height - height - 20
            width: parent.width - 40
            height: 34
            visible: overview.visible
            spacing: 8

            Column {
                spacing: 4
                width: parent.width - 92

                Label {
                    font.pixelSize: 12
                    text: "RAM " + panel.memory + Language.t("%  ·  Batería ") + (UPower.displayDevice.isLaptopBattery ? Math.round(UPower.displayDevice.percentage * 100) + "%" : "—")
                }
                Label {
                    color: Theme.muted
                    font.pixelSize: 11
                    text: Language.t("Tiempo activo ") + Math.floor((panel.status.uptime || 0) / 3600) + "h " + Math.floor((panel.status.uptime || 0) % 3600 / 60) + "m"
                }
            }
            Repeater {
                model: ["lock", "power_settings_new"]

                Rectangle {
                    required property string modelData

                    color: sessionMouse.containsMouse ? Appearance.hover : Appearance.control
                    height: 34
                    radius: 10
                    width: 38

                    Text {
                        anchors.centerIn: parent
                        color: Theme.text
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 20
                        text: parent.modelData
                    }
                    MouseArea {
                        id: sessionMouse

                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        hoverEnabled: true

                        onClicked: {
                            panel.visible = false;
                            if (parent.modelData === "lock")
                                panel.run(["hyprlock"]);
                            else
                                panel.powerRequested();
                        }
                    }
                }
            }
        }
    }

    component Action: Rectangle {
        id: action

        property bool active: false
        property bool expandable: false
        property string subtitle: ""
        property string symbol: ""
        property string title: ""

        signal clicked
        signal expanded

        color: mouse.pressed || arrow.pressed ? Appearance.pressed : mouse.containsMouse || arrow.containsMouse ? Appearance.hover : active ? Appearance.selection : Appearance.control
        height: 56
        opacity: enabled ? 1 : 0.45
        radius: 12
        width: (moduleStrip.width - 8) / 2

        Behavior on color {
            ColorAnimation {
                duration: 120
            }
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            color: action.active ? Theme.accent : Theme.muted
            font.family: "Material Symbols Rounded"
            font.pixelSize: 23
            text: action.symbol
            x: 12
        }
        Column {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2
            width: parent.width - (action.expandable ? 72 : 54)
            x: 44

            Label {
                color: Theme.text
                elide: Text.ElideRight
                font.pixelSize: 12
                font.weight: Font.DemiBold
                text: action.title
                width: parent.width
            }
            Label {
                color: Theme.muted
                elide: Text.ElideRight
                font.pixelSize: 10
                text: action.subtitle
                visible: text.length > 0
                width: parent.width
            }
        }
        MouseArea {
            id: mouse

            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            hoverEnabled: true

            onClicked: action.clicked()
        }
        Rectangle {
            anchors.right: parent.right
            color: "transparent"
            height: parent.height
            radius: 9
            visible: action.expandable
            width: 30

            Text {
                anchors.centerIn: parent
                color: action.active ? Theme.accent : Theme.muted
                font.family: "Material Symbols Rounded"
                font.pixelSize: 20
                text: "chevron_right"
            }
            MouseArea {
                id: arrow

                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                hoverEnabled: true

                onClicked: action.expanded()
            }
        }
    }
    component Label: Text {
        color: Theme.text
        font.family: "Google Sans Flex"
        font.pixelSize: 13
        textFormat: Text.PlainText
    }
    component Level: Slider {
        id: level

        from: 0
        height: 24
        stepSize: 1
        to: 100
        width: 282

        background: Rectangle {
            color: Appearance.divider
            height: 8
            radius: 4
            width: level.availableWidth
            x: level.leftPadding
            y: (level.height - height) / 2

            Rectangle {
                color: Theme.accent
                height: parent.height
                radius: 4
                width: level.visualPosition * parent.width
            }
        }
        handle: Rectangle {
            color: Theme.text
            height: 14
            radius: 7
            width: 14
            x: level.leftPadding + level.visualPosition * (level.availableWidth - width)
            y: (level.height - height) / 2
        }
    }
}
