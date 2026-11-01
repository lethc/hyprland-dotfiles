pragma ComponentBehavior: Bound
import Quickshell
import QtQuick
import QtQuick.Controls
import "../../core"
import "../../widgets"
import "../../panels"

// A first taskbar composition; shared dock actions preserve focus/media guards.
ListView {
    id: tasks
    required property var barWindow
    required property var desktop
    property real availableWidth: 0
    signal taskMenuRequested(var target, real positionX)
    Connections {
        target: DesktopStyle
        function onStyleNameChanged() {
            context.close();
        }
    }
    readonly property var state: barWindow.dockState
    readonly property bool hasApps: count > 0
    implicitWidth: Math.max(0, Math.min(availableWidth, count * (DesktopStyle.deepin ? 40 : 38)))
    height: Appearance.barControlHeight
    orientation: ListView.Horizontal
    clip: true
    spacing: 4
    model: state.pinnedItems.concat(state.windows.filter(w => !state.pins.includes(state.windowAppId(w))).map(w => ({
                id: "window:" + w.address,
                window: w,
                name: w.title,
                icon: state.desktopEntry(w)?.icon || "application-x-executable"
            })))
    delegate: Rectangle {
        id: entry
        required property var modelData
        width: DesktopStyle.deepin ? 36 : 34
        height: tasks.height
        radius: Appearance.controlRadius
        color: pointer.containsMouse ? Appearance.hover : "transparent"
        Image {
            anchors.centerIn: parent
            width: DesktopStyle.deepin ? 28 : 24
            height: width
            source: tasks.desktop.appIcon(entry.modelData.icon || entry.modelData.id)
            smooth: true
            mipmap: true
            fillMode: Image.PreserveAspectFit
        }
        Rectangle {
            visible: DesktopStyle.deepin && (entry.modelData.window || tasks.state.windowsFor(entry.modelData.id).length > 0)
            width: 12
            height: 2
            radius: 1
            color: Theme.text
            anchors {
                bottom: parent.bottom
                horizontalCenter: parent.horizontalCenter
            }
        }
        MouseArea {
            id: pointer
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: event => {
                if (event.button === Qt.RightButton) {
                    context.entry = entry.modelData;
                    if (DesktopStyle.deepin) {
                        deepinContext.positionX = entry.mapToItem(tasks.barWindow.contentItem, entry.width / 2, 0).x;
                        deepinContext.visible = true;
                    } else
                        context.popup(entry.x, tasks.height - context.implicitHeight - 8);
                    return;
                }
                if (entry.modelData.window)
                    tasks.state.activate(entry.modelData.window, null);
                else
                    tasks.state.activateApp(entry.modelData.id, false, null);
            }
        }
        ControlToolTip {
            visible: !DesktopStyle.deepin && pointer.containsMouse
            text: entry.modelData.name || entry.modelData.id
            delay: 700
        }
        BarTooltip {
            target: entry
            hovered: DesktopStyle.deepin && pointer.containsMouse && !deepinContext.visible
            text: entry.modelData.name || entry.modelData.id
        }
    }
    BarAppMenu {
        id: deepinContext
        barWindow: tasks.barWindow
        actions: [openAction, newAction, pinAction, closeAction, optionsAction]
    }
    Menu {
        id: context
        property var entry: null
        readonly property string appId: entry?.window ? tasks.state.windowAppId(entry.window) : entry?.id || ""
        popupType: Popup.Item
        width: 190
        background: MenuSurface {
            legacyRadius: 8
        }
        DeepinMenuItem {
            action: openAction
            visible: openAction.available
            height: visible ? implicitHeight : 0
        }
        DeepinMenuItem {
            action: newAction
            visible: newAction.available
            height: visible ? implicitHeight : 0
        }
        DeepinMenuItem {
            action: pinAction
            visible: pinAction.available
            height: visible ? implicitHeight : 0
        }
        DeepinMenuItem {
            action: closeAction
            visible: closeAction.available
            height: visible ? implicitHeight : 0
        }
        DeepinMenuItem {
            action: optionsAction
            visible: optionsAction.available
            height: visible ? implicitHeight : 0
        }
    }
    Action {
        id: openAction
        property bool available: true
        text: Language.tr("Abrir", "Open")
        onTriggered: {
            if (context.entry.window)
                tasks.state.activate(context.entry.window, null);
            else
                tasks.state.activateApp(context.entry.id, false, null);
        }
    }
    Action {
        id: newAction
        property bool available: !!tasks.state.findEntry(context.appId)
        text: Language.tr("Abrir nueva ventana", "Open new window")
        onTriggered: tasks.state.launch(context.appId)
    }
    Action {
        id: pinAction
        property bool available: !!tasks.state.findEntry(context.appId)
        text: tasks.state.pins.includes(context.appId) ? Language.tr("Quitar del dock", "Unpin from dock") : Language.tr("Fijar en el dock", "Pin to dock")
        onTriggered: tasks.state.pins.includes(context.appId) ? tasks.state.unpin(context.appId) : tasks.state.pin(context.appId)
    }
    Action {
        id: closeAction
        property bool available: true
        text: Language.tr("Cerrar ventana", "Close window")
        enabled: !!context.entry?.window || tasks.state.windowsFor(context.entry?.id || "").length > 0
        onTriggered: {
            const w = context.entry.window || tasks.state.windowsFor(context.entry.id)[0];
            if (w)
                tasks.state.closeWindow(w);
        }
    }
    Action {
        id: optionsAction
        property bool available: true
        text: Language.tr("Opciones de ventana…", "Window options…")
        enabled: !!context.entry?.window || tasks.state.windowsFor(context.entry?.id || "").length > 0
        onTriggered: {
            const w = context.entry.window || tasks.state.windowsFor(context.entry.id)[0];
            if (w)
                tasks.taskMenuRequested(w.wayland, 0);
        }
    }
}
