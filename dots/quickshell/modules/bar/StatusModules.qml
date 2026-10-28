pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Services.UPower
import QtQuick
import QtQuick.Layouts
import Quickshell.Services.SystemTray
import "../../core"
import "../../core/BarDefaults.js" as Defaults
import "../../widgets"

GridLayout {
    id: status
    required property var barWindow
    required property var desktop
    required property var hub
    required property var network
    required property var updates
    required property var sunset
    required property var vpn
    signal detailsRequested(bool battery, var item)
    signal statsMenuRequested(var item)
    signal notificationsRequested
    signal powerRequested
    signal settingsRequested
    signal updatesRequested(var item)
    signal updatesMenuRequested(var item)
    signal themeRequested(var item)
    signal trayRequested(var item, real positionX)
    signal wifiRequested
    signal vpnRequested
    signal calendarRequested(var item)

    readonly property var defaultKeys: Defaults.right(SystemTray.items.values.map((item, index) => trayKey(item, index)))
    readonly property var orderedKeys: BarLayout.arrange(defaultKeys)
    columns: orderedKeys.length
    rows: 1
    columnSpacing: 5
    rowSpacing: 0
    height: Appearance.barControlHeight

    function trayIdentity(item) {
        // Electron applications often share the generic chrome_status_icon_1 id.
        return String(item.id || "tray") + ":" + String(item.title || item.tooltipTitle || "");
    }
    function trayKey(item, index) {
        const id = trayIdentity(item);
        const previous = SystemTray.items.values.slice(0, index).filter(value => trayIdentity(value) === id).length;
        return "tray:" + encodeURIComponent(id) + (previous ? "#" + previous : "");
    }
    function columnFor(key) {
        return Math.max(0, orderedKeys.indexOf(key));
    }
    function hasControlAt(x, y) {
        return children.some(child => child.reorderKey !== undefined && child.visible && x >= child.x && x < child.x + child.width && y >= child.y && y < child.y + child.height);
    }
    function drop(key, positionX) {
        const candidates = children.filter(child => child.reorderKey !== undefined && child.reorderKey !== key && child.visible).sort((a, b) => a.x - b.x);
        const next = candidates.find(child => positionX < child.x + child.width / 2);
        const before = next ? next.reorderKey : "";
        // Keep the object holding the pointer grab alive until release finishes.
        Qt.callLater(() => BarLayout.move(key, before, status.defaultKeys));
    }
    Repeater {
        model: SystemTray.items
        BarReorderItem {
            id: traySlot
            required property var modelData
            required property int index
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
        reorderKey: "vpn"
        column: status.columnFor(reorderKey)
        reorderSurface: status
        onDropped: (key, positionX) => status.drop(key, positionX)
        control: StatusTile {
            anchors.verticalCenter: parent.verticalCenter
            icon: status.vpn.active ? "verified_user" : "shield"
            tooltipText: "Proton VPN · " + (status.vpn.active ? Language.t("Conectada") : "Desconectada")
            ink: Theme.text
            interactive: true

            onClicked: status.vpnRequested()
        }
    }
    BarReorderItem {
        reorderKey: "sunset"
        column: status.columnFor(reorderKey)
        reorderSurface: status
        onDropped: (key, positionX) => status.drop(key, positionX)
        control: StatusTile {
            Accessible.name: "Filtro de luz azul: " + (status.sunset.enabled ? "activado" : "desactivado")
            anchors.verticalCenter: parent.verticalCenter
            emphasized: status.sunset.enabled
            icon: status.sunset.error ? "warning" : status.sunset.enabled ? "visibility_off" : "visibility"
            ink: Theme.text
            interactive: true
            scrollable: true
            tooltipText: Language.t("Filtro de luz azul · ") + (status.sunset.enabled ? Language.t("Activado") : Language.t("Desactivado")) + Language.t(" · Rueda: ajustar brillo")

            onClicked: status.sunset.request("toggle")
            onScrolled: direction => status.sunset.request(direction > 0 ? "increase" : "decrease")
        }
    }
    BarReorderItem {
        reorderKey: "volume"
        column: status.columnFor(reorderKey)
        reorderSurface: status
        onDropped: (key, positionX) => status.drop(key, positionX)
        control: StatusTile {
            anchors.verticalCenter: parent.verticalCenter
            icon: status.desktop.audioIcon
            interactive: true
            label: status.desktop.audioStatus ? String(status.desktop.audioStatus.percentage) : "—"
            volumeControls: true
            tooltipText: "Volumen · " + label + Language.t("% · Clic: ajustes de audio · Clic derecho: silenciar · Rueda: ajustar")

            onClicked: Language.execDetached(["pavucontrol"])
            onRightClicked: status.desktop.audioCommand(["mute", "toggle"])
            onVolumeStep: direction => status.desktop.audioCommand(["change", direction > 0 ? "+5%" : "-5%"])
        }
    }
    BarReorderItem {
        reorderKey: "battery"
        column: status.columnFor(reorderKey)
        reorderSurface: status
        onDropped: (key, positionX) => status.drop(key, positionX)
        visible: UPower.displayDevice.isLaptopBattery
        control: StatusTile {
            id: batteryTile

            readonly property var device: UPower.displayDevice
            readonly property bool charging: device.state === UPowerDeviceState.Charging || device.state === UPowerDeviceState.PendingCharge
            readonly property string description: (charging ? Language.t("Cargando") : !UPower.onBattery ? "Conectada a la corriente" : Language.t("Batería")) + " · " + Math.round(device.percentage * 100) + "%"

            Accessible.name: description
            anchors.verticalCenter: parent.verticalCenter
            icon: ""
            implicitWidth: 30
            interactive: true
            tooltipText: description
            visible: device.isLaptopBattery

            onClicked: status.detailsRequested(true, batteryTile)

            BatteryGlyph {
                anchors.centerIn: parent
                charging: batteryTile.charging
                percentage: batteryTile.device.percentage
                plugged: !UPower.onBattery
            }
        }
    }
    BarReorderItem {
        reorderKey: "ram"
        column: status.columnFor(reorderKey)
        reorderSurface: status
        onDropped: (key, positionX) => status.drop(key, positionX)
        control: RingMetric {
            id: ramTile
            metricKey: "ram"
            title: "RAM"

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
        column: status.columnFor(reorderKey)
        reorderSurface: status
        onDropped: (key, positionX) => status.drop(key, positionX)
        control: RingMetric {
            id: diskTile
            metricKey: "disk"
            title: Language.tr("DISCO", "DISK")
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
        column: status.columnFor(reorderKey)
        reorderSurface: status
        onDropped: (key, positionX) => status.drop(key, positionX)
        control: RingMetric {
            id: cpuTile
            metricKey: "cpu"
            title: "CPU"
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
        reorderKey: "updates"
        column: status.columnFor(reorderKey)
        reorderSurface: status
        onDropped: (key, positionX) => status.drop(key, positionX)
        control: StatusTile {
            id: updatesTile
            anchors.verticalCenter: parent.verticalCenter
            icon: status.updates.busy ? "hourglass_empty" : status.updates.error ? "warning" : "system_update"
            label: status.updates.barLabel
            ink: status.updates.error ? Theme.red : Theme.text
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
        column: status.columnFor(reorderKey)
        reorderSurface: status
        onDropped: (key, positionX) => status.drop(key, positionX)
        control: StatusTile {
            id: themeTile

            Accessible.name: "Cambiar tema: " + Theme.displayName
            anchors.verticalCenter: parent.verticalCenter
            icon: Theme.busy ? "hourglass_empty" : "palette"
            ink: Theme.text
            interactive: !Theme.busy
            padding: 4
            secondaryClick: true
            tooltipText: Language.t("Tema · ") + Theme.displayName + Language.t(" · Clic derecho: siguiente tema")

            onClicked: {
                status.themeRequested(themeTile);
            }
            onRightClicked: Theme.cycle()
        }
    }
    BarReorderItem {
        reorderKey: "power"
        column: status.columnFor(reorderKey)
        reorderSurface: status
        onDropped: (key, positionX) => status.drop(key, positionX)
        control: StatusTile {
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
        reorderKey: "notifications"
        column: status.columnFor(reorderKey)
        reorderSurface: status
        onDropped: (key, positionX) => status.drop(key, positionX)
        control: StatusTile {
            emphasized: true
            hoverFill: Appearance.hover
            icon: status.hub.quiet ? "notifications_off" : "notifications"
            tooltipText: Language.t("Notificaciones") + (status.hub.quiet ? Language.t(" · No molestar activado") : "")
            ink: Theme.text
            interactive: true
            padding: 5

            onClicked: status.notificationsRequested()
        }
    }
    BarReorderItem {
        reorderKey: "network"
        column: status.columnFor(reorderKey)
        reorderSurface: status
        onDropped: (key, positionX) => status.drop(key, positionX)
        control: StatusTile {
            hoverFill: Appearance.hover
            Accessible.name: Language.t("Conexión a internet")
            icon: status.network.status.icon
            tooltipText: Language.t("Wi-Fi y conexiones de red")
            ink: Theme.text
            interactive: true
            padding: 5

            onClicked: status.wifiRequested()
        }
    }
    BarReorderItem {
        reorderKey: "settings"
        column: status.columnFor(reorderKey)
        reorderSurface: status
        onDropped: (key, positionX) => status.drop(key, positionX)
        control: StatusTile {
            hoverFill: Appearance.hover
            Accessible.name: Language.t("Ajustes rápidos")
            icon: ""
            tooltipText: Language.t("Ajustes rápidos")
            ink: Theme.text
            interactive: true
            padding: 5

            onClicked: status.settingsRequested()

            ControlCenterGlyph {
                anchors.centerIn: parent
            }
        }
    }
    BarReorderItem {
        reorderKey: "clock"
        column: status.columnFor(reorderKey)
        reorderSurface: status
        onDropped: (key, positionX) => status.drop(key, positionX)
        control: BarClock {
            compact: status.barWindow.width < 1500
            onCalendarRequested: item => status.calendarRequested(item)
        }
    }
}
