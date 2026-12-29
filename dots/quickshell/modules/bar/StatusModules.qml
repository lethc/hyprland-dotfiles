pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Services.UPower
import QtQuick
import QtQuick.Layouts
import Quickshell.Services.SystemTray
import "../../core"
import "../../core/BarDefaults.js" as Defaults
import "../../core/BluetoothLogic.js" as BluetoothLogic
import "../../core/BarIslands.js" as Islands
import "../../core/BarPreview.js" as Preview
import "../../core/NetworkRate.js" as Rate
import "../../widgets"

GridLayout {
    id: status
    required property var barWindow
    required property var desktop
    required property var hub
    required property var network
    required property var updates
    required property var sunset
    property var light: null
    required property var vpn
    required property var bluetooth
    // Shared AudioCaptureState: who records audio.
    property var capture: null
    // Shared ScreenRecorderState.
    property var recorder: null
    required property var controlProvider
    signal detailsRequested(bool battery, var item)
    signal statsMenuRequested(var item)
    signal powerRequested
    signal controlRequested(string id, bool details)
    signal controlOptionsRequested(string id)
    signal settingsRequested
    signal updatesRequested(var item)
    signal updatesMenuRequested(var item)
    signal themeRequested(var item)
    signal coloursRequested
    signal trayRequested(var item, real positionX)
    signal wifiRequested
    signal vpnRequested
    signal bluetoothRequested(var item)
    signal recordingRequested(var item)
    signal screenRecorderRequested(var item)
    signal calendarRequested(var item)
    signal notificationsRequested(var item)
    signal clockPointed(string tab)
    signal clockMenuRequested(var item)

    property bool deepinExpanded:false
    // The arrow folds only the tray icons; every other control stays in the bar. Editing the
    // bar shows the tray, without the arrow, so it can be arranged. Deepin has its own arrow,
    // left of all the controls (BarWindow).
    readonly property bool trayFolded: !BarLayout.unlocked && !(DesktopStyle.deepin ? deepinExpanded : AppearanceSettings.trayExpanded)
    readonly property bool trayArrow: !DesktopStyle.deepin && !BarLayout.unlocked
    property real trayReveal: trayFolded ? 0 : 1
    readonly property bool trayShown: trayReveal > 0
    Behavior on trayReveal {
        NumberAnimation {
            duration: 180
            easing.type: Easing.OutCubic
        }
    }
    function showControl(id) {
        // What is on can be turned off from here, also where its control is not in the bar.
        return (id === "presentation" && PresentationMode.active) || (id === "record" && !!recorder?.active) || ControlCenter.inBar(id, barWindow.screen.name);
    }
    readonly property var extraControls: ControlCenter.barIdsFor(barWindow.screen.name).filter(id => !Defaults.status.includes(id))
    readonly property var defaultKeys: {
        const keys = Defaults.right(SystemTray.items.values.map((item, index) => Defaults.trayHidden(item) ? "" : trayKey(item, index)).filter(key => key)).filter(key => key.startsWith("tray:") || status.showControl(key));
        const extras = extraControls.map(id => ControlCenter.barKey(id));
        keys.splice(Math.max(0, keys.indexOf("clock")), 0, ...extras);
        return keys;
    }
    readonly property var arrangedKeys: BarLayout.arrangeOutput(ControlCenter.arrangeBar(BarLayout.arrange(defaultKeys), barWindow.screen.name), "right", barWindow.screen.name)
    // Use the first configured metric's position. Editing restores the original
    // slots so per-monitor placements and drag targets keep their identities.
    readonly property string groupedMetricKey: AppearanceSettings.systemStatsMode === "grouped" && !BarLayout.unlocked
        ? arrangedKeys.find(key => Defaults.systemMetrics.includes(key)) || "" : ""
    readonly property var controlKeys: groupedMetricKey
        ? arrangedKeys.filter(key => key === groupedMetricKey || !Defaults.systemMetrics.includes(key))
        : arrangedKeys
    // What is in the bar now, in its order. With islands the system gathers in one, except
    // while editing, when everything is where it was put.
    readonly property var orderedKeys: {
        const keys = Defaults.foldTray(controlKeys, trayShown).filter(key => (trayArrow || key !== Defaults.trayToggle)
            && (key !== "battery" || UPower.displayDevice.isLaptopBattery) && (key !== "bluetooth" || bluetooth.available));
        const all = Defaults.withRecording(keys, !!capture?.recording, "volume", Defaults.afterVolume, Defaults.recording);
        return Appearance.barIslands && !BarLayout.unlocked ? Islands.gather(all) : all;
    }
    readonly property var islands: Appearance.barIslands ? Islands.islands(orderedKeys) : []
    readonly property bool metricColumns: Appearance.barLook === "mix" && AppearanceSettings.systemStatsMode === "compact"
    function leadFor(key) {
        return Appearance.barIslands ? Islands.lead(orderedKeys, key, columnSpacing, metricColumns) : 0;
    }
    function trailFor(key) {
        return Appearance.barIslands ? Islands.trail(orderedKeys, key) : 0;
    }
    readonly property var previewItems: controlKeys.map(key => {
        if (key.startsWith("tray:")) {
            const index = SystemTray.items.values.findIndex((item, index) => trayKey(item, index) === key), item = SystemTray.items.values[index];
            return {
                key,
                id: "",
                icon: "apps",
                iconSource: item?.icon || "",
                name: item?.title || item?.tooltipTitle || Language.tr("Bandeja del sistema", "System tray")
            };
        }
        if (key === groupedMetricKey)
            return {key, id: "", icon: "monitoring", name: Language.tr("Resumen del sistema", "System overview")};
        const id = ControlCenter.controlIdForKey(key), info = controlProvider.dataFor(id);
        return {
            key,
            id,
            icon: info.icon || "widgets",
            iconSource: info.iconSource || "",
            name: info.name || id,
            absent: key === "battery" ? !UPower.displayDevice.isLaptopBattery : key === "bluetooth" && !bluetooth.available,
            look: lookOf(key)
        };
    })
    // Only while Settings draws the bar: it follows every reading.
    function lookOf(key) {
        if (!BarLayout.previewRequested)
            return null;
        if (key === "network-speed") {
            const history = desktop.metricHistory;
            return {kind: "rate", download: Array.from(history.download).slice(-12), upload: Array.from(history.upload).slice(-12)};
        }
        return Preview.look(Array.from(children).find(child => child.reorderKey === key)?.control);
    }
    function publishPreview() {
        BarLayout.publishPreview(barWindow.screen.name, "right", previewItems);
    }
    onPreviewItemsChanged: Qt.callLater(publishPreview)
    Component.onCompleted: Qt.callLater(publishPreview)
    columns: Math.max(1, orderedKeys.length)
    rows: 1
    columnSpacing: DesktopStyle.skyline ? 6 : Appearance.barControlSpacing
    rowSpacing: 0
    height: Appearance.barControlHeight

    function publishControlGeometry() {
        const origin = barWindow.monitor?.lastIpcObject || {
            x: 0,
            y: 0
        };
        const group = status.mapToItem(barWindow.contentItem, 0, 0);
        ControlCenter.setRegion(barWindow.screen.name, "barControls", children.filter(child => child.managedControl && child.visible).map(child => ({
                    id: child.controlId,
                    x: origin.x + group.x + child.x,
                    y: origin.y + (barWindow.barOffsetY || 0) + group.y + child.y,
                    width: child.width,
                    height: child.height
                })));
    }
    Connections {
        target: ControlCenter
        function onGeometryRequested() {
            status.publishControlGeometry();
        }
        function onBarDrop(id, output, globalX) {
            if (output !== status.barWindow.screen.name)
                return;
            Qt.callLater(() => {
                const p = status.mapToItem(status.barWindow.contentItem, 0, 0);
                status.drop(ControlCenter.barKey(id), globalX - (status.barWindow.monitor?.lastIpcObject?.x || 0) - p.x);
            });
        }
    }
    Repeater {
        model: status.extraControls
        BarReorderItem {
            id: extra
            required property string modelData
            reorderKey: ControlCenter.barKey(modelData)
            column: status.columnFor(reorderKey)
            reorderSurface: status
            onDropped: (key, x) => status.drop(key, x)
            control: BarTile {
                id: extraTile
                readonly property var info: status.controlProvider.dataFor(extra.modelData)
                tiled: DesktopStyle.skyline
                bare: Appearance.barIslands
                iconSize: tiled ? 14 : 16
                implicitWidth: tiled ? 18 : 28
                implicitHeight: 20
                icon: info.iconSource ? "" : info.icon || "widgets"
                interactive: true
                secondaryClick: true
                tooltipText: info.name + (info.subtitle ? " · " + info.subtitle : "")
                Image {
                    anchors.centerIn: parent
                    width: extraTile.tiled ? 14 : 17
                    height: width
                    source: extraTile.info.iconSource || ""
                    smooth: true
                    mipmap: true
                    fillMode: Image.PreserveAspectFit
                }
                onClicked: status.controlRequested(extra.modelData, !!info.slider || !!info.media)
                onRightClicked: status.controlOptionsRequested(extra.modelData)
            }
        }
    }
    function trayKey(item, index) {
        return Defaults.trayKey(SystemTray.items.values, index);
    }
    function columnFor(key) {
        return Math.max(0, orderedKeys.indexOf(key));
    }
    function hasControlAt(x, y) {
        return children.some(child => child.reorderKey !== undefined && child.visible && x >= child.x && x < child.x + child.width && y >= child.y && y < child.y + child.height);
    }
    function drop(key, positionX) {
        const candidates = children.filter(child => child.reorderKey !== undefined && child.reorderKey !== key && !child.fixed && child.visible).sort((a, b) => a.x - b.x);
        const next = candidates.find(child => positionX < child.x + child.width / 2);
        const before = next ? next.reorderKey : "";
        // Keep the object holding the pointer grab alive until release finishes.
        Qt.callLater(() => {
            if (ControlCenter.managed(key))
                ControlCenter.moveBarControl(barWindow.screen.name, ControlCenter.controlIdForKey(key), ControlCenter.controlIdForKey(before));
            BarLayout.move(key, before, status.controlKeys, "right", barWindow.screen.name);
        });
    }
    Repeater {
        model: SystemTray.items
        BarReorderItem {
            id: traySlot
            required property var modelData
            required property int index
            visible: status.trayShown && !Defaults.trayHidden(modelData)
            // They slide into the arrow, each with its gap.
            opacity: status.trayReveal
            clip: status.trayReveal < 1
            Layout.preferredWidth: implicitWidth * status.trayReveal
            Layout.rightMargin: trail - status.columnSpacing * (1 - status.trayReveal)
            reorderKey: status.trayKey(modelData, index)
            column: status.columnFor(reorderKey)
            reorderSurface: status
            onDropped: (key, positionX) => status.drop(key, positionX)
            control: TrayItem {
                item: traySlot.modelData
                barWindow: status.barWindow
                onMenuRequested: (item, positionX) => status.trayRequested(item, positionX)
            }
        }
    }
    BarReorderItem {
        reorderKey: Defaults.trayToggle
        visible: status.orderedKeys.includes(reorderKey)
        column: status.columnFor(reorderKey)
        reorderSurface: status
        control: StatusTile {
            anchors.verticalCenter: parent.verticalCenter
            tiled: DesktopStyle.skyline
            bare: true
            implicitWidth: 18
            icon: AppearanceSettings.trayExpanded ? "chevron_right" : "chevron_left"
            interactive: true
            tooltipText: AppearanceSettings.trayExpanded ? Language.tr("Ocultar los iconos de la bandeja", "Hide the tray icons") : Language.tr("Mostrar los iconos de la bandeja", "Show the tray icons")
            Accessible.name: tooltipText
            onClicked: AppearanceSettings.setTrayExpanded(!AppearanceSettings.trayExpanded)
        }
    }
    BarReorderItem {
        reorderKey: "vpn"
        visible: status.showControl("vpn")
        column: status.columnFor(reorderKey)
        reorderSurface: status
        onDropped: (key, positionX) => status.drop(key, positionX)
        control: BarCell {
            id: vpnTile
            busy: status.vpn.busy
            anchors.verticalCenter: parent.verticalCenter
            // Connected: a filled shield on a pill in the theme accent with a
            // "VPN" label, so it reads at a glance; connecting pulses.
            icon: status.vpn.active ? "verified_user" : "shield"
            label: status.vpn.active ? "VPN" : ""
            emphasized: status.vpn.active
            ink: status.vpn.active ? Theme.accent : Theme.text
            hoverInk: status.vpn.active ? Theme.accent : Theme.text
            fill: status.vpn.active ? Qt.alpha(Theme.accent, .16) : "transparent"
            hoverFill: status.vpn.active ? Qt.alpha(Theme.accent, .26) : Appearance.hover
            outline: status.vpn.active ? Qt.alpha(Theme.accent, .45) : "transparent"
            padding: status.vpn.active ? 8 : tiled ? 6 : 5
            SequentialAnimation on opacity {
                running: status.vpn.busy
                loops: Animation.Infinite
                onRunningChanged: if (!running) vpnTile.opacity = 1
                NumberAnimation { to: 0.45; duration: 700; easing.type: Easing.InOutSine }
                NumberAnimation { to: 1; duration: 700; easing.type: Easing.InOutSine }
            }
            tooltipText: "Proton VPN · " + (status.vpn.active ? Language.t("Conectada") + (status.vpn.state.location ? " · " + status.vpn.state.location : "") : Language.t("Desconectada"))
            interactive: true

            onClicked: status.vpnRequested()
        }
    }
    BarReorderItem {
        reorderKey: "bluetooth"
        visible: status.showControl("bluetooth") && status.bluetooth.available
        column: status.columnFor(reorderKey)
        reorderSurface: status
        onDropped: (key, positionX) => status.drop(key, positionX)
        control: BarCell {
            id: bluetoothTile
            readonly property bool problem: status.bluetooth.summary === "problem"
            anchors.verticalCenter: parent.verticalCenter
            busy: status.bluetooth.busy
            icon: BluetoothLogic.icon(status.bluetooth.summary)
            active: status.bluetooth.summary !== "off" && !problem
            interactive: true
            // A problem (connected without sound, no audio card...) is orange so it is seen at a glance.
            emphasized: status.bluetooth.summary === "connected" || problem
            ink: problem ? Theme.orange : status.bluetooth.summary === "off" ? Theme.muted : Theme.text
            hoverInk: ink
            fill: problem ? Qt.alpha(Theme.orange, .16) : "transparent"
            hoverFill: problem ? Qt.alpha(Theme.orange, .26) : Appearance.hover
            outline: problem ? Qt.alpha(Theme.orange, .45) : "transparent"
            tooltipText: BluetoothLogic.tooltip(status.bluetooth, Language.tr)
            Accessible.name: tooltipText
            SequentialAnimation on opacity {
                running: status.bluetooth.busy
                loops: Animation.Infinite
                onRunningChanged: if (!running) bluetoothTile.opacity = 1
                NumberAnimation { to: 0.45; duration: 700; easing.type: Easing.InOutSine }
                NumberAnimation { to: 1; duration: 700; easing.type: Easing.InOutSine }
            }
            onClicked: status.bluetoothRequested(bluetoothTile)
        }
    }
    BarReorderItem {
        reorderKey: "sunset"
        visible: status.showControl("sunset")
        column: status.columnFor(reorderKey)
        reorderSurface: status
        onDropped: (key, positionX) => status.drop(key, positionX)
        control: BarCell {
            Accessible.name: "Filtro de luz azul: " + (status.sunset.enabled ? "activado" : "desactivado")
            anchors.verticalCenter: parent.verticalCenter
            active: status.sunset.enabled
            emphasized: status.sunset.enabled
            busy: status.sunset.busy
            icon: status.sunset.error ? "warning" : status.sunset.enabled ? "bedtime" : "light_mode"
            ink: Theme.text
            interactive: true
            scrollable: true
            tooltipText: Language.t("Filtro de luz azul · ") + (status.sunset.enabled ? Language.t("Activado") : Language.t("Desactivado")) + Language.t(" · Rueda: brillo de esta pantalla")

            onClicked: status.sunset.request("toggle")
            onScrolled: direction => status.light.step(status.barWindow.screen.name, direction)
        }
    }
    BarReorderItem {
        reorderKey: "presentation"
        visible: status.showControl(reorderKey)
        column: status.columnFor(reorderKey)
        reorderSurface: status
        onDropped: (key, positionX) => status.drop(key, positionX)
        control: BarCell {
            icon: "present_to_all"
            interactive: true
            active: PresentationMode.active
            emphasized: PresentationMode.active
            ink: PresentationMode.active ? Theme.accent : Theme.text
            tooltipText: Language.tr("Modo presentación", "Presentation mode") + " · " + PresentationMode.description
            Accessible.name: tooltipText
            onClicked: status.controlRequested("presentation", true)
        }
    }
    BarReorderItem {
        reorderKey: "volume"
        visible: status.showControl("volume")
        column: status.columnFor(reorderKey)
        reorderSurface: status
        onDropped: (key, positionX) => status.drop(key, positionX)
        control: BarCell {
            anchors.verticalCenter: parent.verticalCenter
            icon: status.desktop.audioIcon
            interactive: true
            label: status.desktop.audioStatus ? String(status.desktop.audioStatus.percentage) : "—"
            level: status.desktop.audioStatus && !status.desktop.audioStatus.muted ? status.desktop.audioStatus.percentage / 100 : -1
            volumeControls: true
            tooltipText: "Volumen · " + label + Language.t("% · Clic: ajustes de audio · Clic derecho: silenciar · Rueda: ajustar")

            onClicked: status.controlRequested("volume", true)
            onRightClicked: status.desktop.toggleMute()
            onVolumeStep: direction => status.desktop.stepVolume(direction)
        }
    }
    // Only while something records audio, always beside the volume: lit, and blinking.
    BarReorderItem {
        reorderKey: Defaults.recording
        fixed: true
        visible: !!status.capture?.recording
        column: status.columnFor(reorderKey)
        reorderSurface: status
        control: BarCell {
            id: recordingTile
            anchors.verticalCenter: parent.verticalCenter
            icon: "mic"
            active: true
            emphasized: true
            ink: Theme.accent
            hoverInk: Theme.accent
            fill: Appearance.barActive
            hoverFill: Appearance.barActive
            outline: Appearance.barActiveRim
            interactive: true
            tooltipText: Language.tr("Grabando audio", "Recording audio") + " · " + (status.capture?.recorders ?? []).map(app => app.appName + (app.pages ? " (" + app.pages + ")" : "")).join(", ")
            Accessible.name: tooltipText
            SequentialAnimation on opacity {
                running: !!status.capture?.recording
                loops: Animation.Infinite
                NumberAnimation { to: .35; duration: 600; easing.type: Easing.InOutSine }
                NumberAnimation { to: 1; duration: 600; easing.type: Easing.InOutSine }
            }
            onClicked: status.recordingRequested(recordingTile)
        }
    }
    BarReorderItem {
        reorderKey: "battery"
        column: status.columnFor(reorderKey)
        reorderSurface: status
        onDropped: (key, positionX) => status.drop(key, positionX)
        visible: status.showControl("battery") && UPower.displayDevice.isLaptopBattery
        control: BarCell {
            id: batteryTile

            readonly property var device: UPower.displayDevice
            readonly property bool charging: device.state === UPowerDeviceState.Charging || device.state === UPowerDeviceState.PendingCharge
            readonly property string description: (charging ? Language.t("Cargando") : !UPower.onBattery ? "Conectada a la corriente" : Language.t("Batería")) + " · " + Math.round(device.percentage * 100) + "%"

            Accessible.name: description
            anchors.verticalCenter: parent.verticalCenter
            // Low and unplugged asks for attention. In a tile, the tile is the battery.
            readonly property bool plugged: !UPower.onBattery
            ink: tone
            hoverInk: tone
            tone: plugged || device.percentage > .2 ? Theme.text : device.percentage > .1 ? Theme.orange : Theme.red
            icon: !tiled ? "" : plugged ? "bolt" : "battery_full"
            label: tiled ? String(Math.round(device.percentage * 100)) : ""
            level: device.percentage
            implicitWidth: tiled ? labelContentWidth : 30
            interactive: true
            tooltipText: description
            visible: device.isLaptopBattery

            onClicked: status.detailsRequested(true, batteryTile)

            BatteryGlyph {
                anchors.centerIn: parent
                visible: !batteryTile.tiled
                charging: batteryTile.charging
                percentage: batteryTile.device.percentage
                plugged: batteryTile.plugged
            }
        }
    }
    BarReorderItem {
        reorderKey: status.groupedMetricKey
        visible: reorderKey !== ""
        column: status.columnFor(reorderKey)
        reorderSurface: status
        control: BarCell {
            id: systemTile
            readonly property string metricKey: "cpu"
            readonly property string cpu: status.desktop.cpu === "—" ? "—" : status.desktop.cpu + "%"
            readonly property string memory: status.desktop.memory === "—" ? "—" : status.desktop.memory + "%"
            readonly property string disk: status.desktop.disk ? status.desktop.disk.percentage + "%" : "—"

            icon: "monitoring"
            interactive: true
            secondaryClick: true
            tooltipText: Language.tr("Resumen del sistema", "System overview") + "\n"
                + "CPU " + cpu + " · RAM " + memory + " · " + Language.tr("Disco ", "Disk ") + disk
            Accessible.name: tooltipText
            onClicked: status.detailsRequested(false, systemTile)
            onRightClicked: status.statsMenuRequested(systemTile)
        }
    }
    BarReorderItem {
        reorderKey: "ram"
        visible: !status.groupedMetricKey && status.showControl("ram")
        column: status.columnFor(reorderKey)
        reorderSurface: status
        onDropped: (key, positionX) => status.drop(key, positionX)
        control: RingMetric {
            id: ramTile
            metricKey: "ram"
            title: "RAM"
            tiled: DesktopStyle.skyline

            anchors.verticalCenter: parent.verticalCenter
            label: status.desktop.memory === "—" ? "—" : status.desktop.memory + "%"
            symbol: "memory"
            tooltipText: Language.t("Uso de RAM · ") + label + Language.t(" · Abrir resumen del sistema")
            value: Number(status.desktop.memory) / 100

            onClicked: status.detailsRequested(false, ramTile)
            onRightClicked: status.statsMenuRequested(ramTile)
        }
    }
    BarReorderItem {
        reorderKey: "disk"
        visible: !status.groupedMetricKey && status.showControl("disk")
        column: status.columnFor(reorderKey)
        reorderSurface: status
        onDropped: (key, positionX) => status.drop(key, positionX)
        control: RingMetric {
            id: diskTile
            metricKey: "disk"
            title: Language.tr("DISCO", "DISK")
            tiled: DesktopStyle.skyline
            anchors.verticalCenter: parent.verticalCenter
            label: status.desktop.disk ? status.desktop.disk.percentage + "%" : "—"
            symbol: "storage"
            tooltipText: status.desktop.disk ? Language.t("Disco · ") + status.desktop.disk.path + "\n" + (status.desktop.disk.used / 1073741824).toFixed(1) + " / " + (status.desktop.disk.total / 1073741824).toFixed(1) + Language.t(" GiB usados · ") + (status.desktop.disk.free / 1073741824).toFixed(1) + Language.t(" GiB libres") : Language.t("Disco · No disponible")
            Accessible.name: tooltipText
            value: status.desktop.disk ? status.desktop.disk.percentage / 100 : 0
            onClicked: status.detailsRequested(false, diskTile)
            onRightClicked: status.statsMenuRequested(diskTile)
        }
    }
    BarReorderItem {
        reorderKey: "cpu"
        visible: !status.groupedMetricKey && status.showControl("cpu")
        column: status.columnFor(reorderKey)
        reorderSurface: status
        onDropped: (key, positionX) => status.drop(key, positionX)
        control: RingMetric {
            id: cpuTile
            metricKey: "cpu"
            title: "CPU"
            tiled: DesktopStyle.skyline
            anchors.verticalCenter: parent.verticalCenter
            label: status.desktop.cpu + (status.desktop.cpu === "—" ? "" : "%")
            symbol: "speed"
            tooltipText: Language.t("Uso de CPU · ") + label + Language.t(" · Abrir resumen del sistema")
            Accessible.name: tooltipText
            value: status.desktop.cpu === "—" ? 0 : Number(status.desktop.cpu) / 100
            onClicked: status.detailsRequested(false, cpuTile)
            onRightClicked: status.statsMenuRequested(cpuTile)
        }
    }
    BarReorderItem {
        reorderKey: "network-speed"
        visible: status.showControl(reorderKey)
        column: status.columnFor(reorderKey)
        reorderSurface: status
        onDropped: (key, positionX) => status.drop(key, positionX)
        control: BarCell {
            id: networkRateTile
            readonly property string metricKey: "network-speed"
            readonly property string download: Rate.format(status.desktop.networkTraffic?.download)
            readonly property string upload: Rate.format(status.desktop.networkTraffic?.upload)

            implicitWidth: tiled ? (bare ? 39 : 49) : Math.ceil(rateWidth.advanceWidth) + 10
            interactive: true
            secondaryClick: true
            tooltipText: Language.tr("Descarga", "Download") + " · " + download + "\n"
                + Language.tr("Subida", "Upload") + " · " + upload
            Accessible.name: Language.tr("Velocidad de red", "Network speed") + " · " + tooltipText
            onClicked: status.detailsRequested(false, networkRateTile)
            onRightClicked: status.statsMenuRequested(networkRateTile)

            TextMetrics {
                id: rateWidth
                font.family: Appearance.uiFont; font.pixelSize: 9; font.bold: true
                text: "↓ 1000 Mbps"
            }
            Loader {
                anchors.centerIn: parent
                active: networkRateTile.tiled
                sourceComponent: NetworkSpark {
                    download: status.desktop.metricHistory.download
                    upload: status.desktop.metricHistory.upload
                }
            }
            Column {
                visible: !networkRateTile.tiled
                anchors.centerIn: parent
                width: rateWidth.advanceWidth
                Text {
                    renderType: Text.CurveRendering
                    width: parent.width; height: 10
                    text: "↓ " + networkRateTile.download
                    verticalAlignment: Text.AlignVCenter
                    elide: Text.ElideRight
                    color: Theme.text
                    font: rateWidth.font
                }
                Text {
                    renderType: Text.CurveRendering
                    width: parent.width; height: 10
                    text: "↑ " + networkRateTile.upload
                    verticalAlignment: Text.AlignVCenter
                    elide: Text.ElideRight
                    color: Theme.muted
                    font: rateWidth.font
                }
            }
        }
    }
    // A click opens its panel, or stops the recording; right click always opens the panel.
    BarReorderItem {
        reorderKey: "record"
        visible: status.showControl("record")
        column: status.columnFor(reorderKey)
        reorderSurface: status
        onDropped: (key, positionX) => status.drop(key, positionX)
        control: BarCell {
            id: recorderTile
            readonly property bool on: !!status.recorder?.active
            readonly property bool running: !!status.recorder?.running
            readonly property bool paused: !!status.recorder?.paused
            anchors.verticalCenter: parent.verticalCenter
            icon: !on ? "screen_record" : paused ? "pause_circle" : "stop_circle"
            label: running ? status.recorder.time : ""
            emphasized: on
            ink: !on ? Theme.text : paused ? Theme.orange : Theme.red
            hoverInk: ink
            // As wide as any time with those digits.
            implicitWidth: running ? iconSize + (tiled ? 3 : 4) + Math.ceil(recorderTime.advanceWidth) + padding * 2 : tiled ? 18 : implicitHeight
            tooltipText: !on ? Language.tr("Grabar pantalla", "Record the screen")
                : running ? (paused ? Language.tr("Grabación en pausa", "Recording paused") : Language.tr("Grabando la pantalla", "Recording the screen")) + " · " + status.recorder.summary
                    + "\n" + Language.tr("Clic: detener y guardar · Clic derecho: más opciones", "Click: stop and save · Right-click: more options")
                : status.recorder.summary
            Accessible.name: tooltipText
            interactive: true
            secondaryClick: true
            onClicked: on ? status.recorder.stop() : status.screenRecorderRequested(recorderTile)
            onRightClicked: status.screenRecorderRequested(recorderTile)
            TextMetrics {
                id: recorderTime
                font.family: Appearance.uiFont; font.pixelSize: recorderTile.textSize; font.weight: recorderTile.tiled ? Font.Bold : Font.Medium
                text: recorderTile.label.replace(/[0-9]/g, "0")
            }
        }
    }
    BarReorderItem {
        reorderKey: "updates"
        visible: status.showControl("updates")
        column: status.columnFor(reorderKey)
        reorderSurface: status
        onDropped: (key, positionX) => status.drop(key, positionX)
        control: BarCell {
            id: updatesTile
            busy: status.updates.busy || status.updates.upgrading
            anchors.verticalCenter: parent.verticalCenter
            icon: status.updates.barIcon
            label: status.updates.barLabel
            emphasized: status.updates.upgrading
            ink: status.updates.upgrading ? Theme.accent : status.updates.error ? Theme.red : Theme.text
            // A slow pulse tells the upgrade is still running.
            SequentialAnimation on opacity {
                running: status.updates.upgrading
                loops: Animation.Infinite
                onRunningChanged: if (!running) updatesTile.opacity = 1
                NumberAnimation { to: 0.45; duration: 900; easing.type: Easing.InOutSine }
                NumberAnimation { to: 1; duration: 900; easing.type: Easing.InOutSine }
            }
            tooltipText: status.updates.tooltip
            Accessible.name: tooltipText
            interactive: true
            secondaryClick: true
            onClicked: status.updatesRequested(updatesTile)
            onRightClicked: status.updatesMenuRequested(updatesTile)
        }
    }
    BarReorderItem {
        reorderKey: "theme"
        visible: status.showControl("theme")
        column: status.columnFor(reorderKey)
        reorderSurface: status
        onDropped: (key, positionX) => status.drop(key, positionX)
        control: BarCell {
            id: themeTile
            busy: Theme.busy
            Accessible.name: Language.t("Cambiar colores") + ": " + Theme.displayName
            anchors.verticalCenter: parent.verticalCenter
            icon: Theme.busy ? "hourglass_empty" : "palette"
            ink: Theme.text
            interactive: !Theme.busy
            padding: 4
            secondaryClick: true
            tooltipText: Language.t("Colores · ") + Theme.displayName + Language.tr(" · Clic derecho: más opciones", " · Right-click: more options")

            onClicked: {
                status.themeRequested(themeTile);
            }
            onRightClicked: status.coloursRequested()
        }
    }
    BarReorderItem {
        reorderKey: "power"
        visible: status.showControl("power")
        column: status.columnFor(reorderKey)
        reorderSurface: status
        onDropped: (key, positionX) => status.drop(key, positionX)
        control: BarCell {
            id: powerTile

            anchors.verticalCenter: parent.verticalCenter
            icon: "power_settings_new"
            tooltipText: Language.t("Apagar, reiniciar o cerrar sesión")
            ink: Theme.text
            interactive: true
            padding: 3

            onClicked: {
                status.powerRequested();
            }
        }
    }
    BarReorderItem {
        reorderKey: "network"
        visible: status.showControl("network")
        column: status.columnFor(reorderKey)
        reorderSurface: status
        onDropped: (key, positionX) => status.drop(key, positionX)
        control: BarCell {
            hoverFill: Appearance.hover
            Accessible.name: Language.t("Conexión a internet")
            icon: status.network.status.icon
            active: status.network.status.connected === true
            tooltipText: Language.t("Wi-Fi y conexiones de red")
            ink: Theme.text
            interactive: true

            onClicked: status.wifiRequested()
        }
    }
    BarReorderItem {
        reorderKey: "settings"
        visible: status.showControl("settings")
        column: status.columnFor(reorderKey)
        reorderSurface: status
        onDropped: (key, positionX) => status.drop(key, positionX)
        control: BarCell {
            hoverFill: Appearance.hover
            Accessible.name: Language.t("Ajustes rápidos")
            id: settingsTile
            active: status.controlProvider.shown
            fill: status.controlProvider.shown ? Appearance.selection : "transparent"
            // The glyph needs more room than a round piece of glass has.
            icon: tiled && !bare ? "tune" : ""
            tooltipText: Language.t("Ajustes rápidos")
            ink: Theme.text
            interactive: true
            padding: 5

            onClicked: status.settingsRequested()

            ControlCenterGlyph {
                anchors.centerIn: parent
                visible: settingsTile.icon === ""
            }
        }
    }
    BarReorderItem {
        reorderKey: "clock"
        visible: status.showControl("clock")
        column: status.columnFor(reorderKey)
        reorderSurface: status
        onDropped: (key, positionX) => status.drop(key, positionX)
        control: BarClock {
            compact: status.barWindow.width < 1500
            onCalendarRequested: item => status.calendarRequested(item)
            onNotificationsRequested: item => status.notificationsRequested(item)
            onPointed: tab => status.clockPointed(tab)
            onMenuRequested: item => status.clockMenuRequested(item)
        }
    }
}
