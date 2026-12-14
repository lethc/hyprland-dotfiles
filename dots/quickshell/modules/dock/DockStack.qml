pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import QtQuick
import "../../core"
import "../../widgets"

// The folder stack of one screen: a fan rising from the dock, or a grid or list
// panel next to it. A full-screen overlay, so that a click outside or Escape
// closes it and opening it over IPC needs no input serial.
PanelWindow {
    id: popup

    required property var dockWindow
    readonly property var stack: dockWindow.stack
    property bool shown: false
    // 0 folded into the dock icon, 1 fully open.
    property real progress: shown ? 1 : 0
    // Centre of the dock icon and inner edge of the dock, in screen pixels.
    property real iconX: 0
    property real iconY: 0
    property real edge: 0

    readonly property int count: stack.items.length
    readonly property real ceiling: Appearance.barHeight + 10
    // Fan geometry: one row per file, drifting sideways as it rises.
    readonly property real fanPitch: 56
    readonly property real fanSize: 46
    // One row is left for the "open folder" chip.
    readonly property int fanCapacity: Math.max(1, Math.min(10, Math.floor((edge - ceiling - 12) / fanPitch) - 1))
    readonly property int fanCount: Math.min(count, fanCapacity)
    readonly property int fanDirection: iconX < 320 ? -1 : 1
    readonly property string view: {
        let value = DockConfig.stackView;
        if (value === "auto")
            value = stack.total <= fanCapacity ? "fan" : "grid";
        // A fan only rises from a bottom dock, as on macOS.
        if (value === "fan" && !DockConfig.horizontal)
            value = "grid";
        return value;
    }
    readonly property string message: stack.error ? stack.error : stack.loading ? Language.tr("Cargando…", "Loading…") : !count ? Language.tr("La carpeta está vacía", "This folder is empty") : ""
    readonly property string openText: Language.tr("Abrir en el gestor de archivos", "Open in file manager")

    function open(source) {
        const point = source.mapToItem(dockWindow.contentItem, source.width / 2, source.height / 2);
        const right = DockConfig.position === "right";
        const originX = !DockConfig.horizontal && right ? screen.width - dockWindow.width : 0;
        const originY = DockConfig.horizontal ? screen.height - dockWindow.height : 0;
        // The dock may still be sliding in: use where its body comes to rest.
        iconX = originX + (DockConfig.horizontal ? point.x : dockWindow.bodyX + dockWindow.bodyWidth / 2);
        iconY = originY + (DockConfig.horizontal ? dockWindow.bodyY + dockWindow.bodyHeight / 2 : point.y);
        edge = DockConfig.horizontal ? originY + dockWindow.bodyY : originX + dockWindow.bodyX + (right ? 0 : dockWindow.bodyWidth);
        stack.refresh();
        grid.positionViewAtBeginning();
        list.positionViewAtBeginning();
        shown = true;
        Qt.callLater(() => root.forceActiveFocus());
    }
    function close() {
        shown = false;
    }
    function openItem(item) {
        if (!item)
            return;
        close();
        stack.open(item.name);
    }
    function openFolder() {
        close();
        dockWindow.state.openFolder(DockConfig.stackFolder);
    }

    screen: dockWindow.screen
    visible: shown || progress > 0
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-dock-stack"
    WlrLayershell.keyboardFocus: shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    mask: shown ? null : noInput

    anchors {
        bottom: true
        left: true
        right: true
        top: true
    }
    Behavior on progress {
        NumberAnimation {
            duration: DockConfig.animationDuration + 40
            easing.type: Easing.OutCubic
        }
    }
    Region {
        id: noInput
    }
    Connections {
        function onRawEvent(event) {
            if (popup.shown && ["workspacev2", "focusedmonv2", "activespecialv2"].includes(event.name))
                popup.close();
        }

        target: Hyprland
    }
    Item {
        id: root

        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: popup.close()

        MouseArea {
            acceptedButtons: Qt.AllButtons
            anchors.fill: parent

            onClicked: popup.close()
        }

        // ------------------------------------------------------------- fan
        Item {
            anchors.fill: parent
            visible: popup.view === "fan"

            Repeater {
                model: popup.view === "fan" ? popup.fanCount + 1 : 0

                Item {
                    id: leaf

                    required property int index
                    // The row above the last file opens the folder.
                    readonly property bool chip: index === popup.fanCount
                    readonly property var entry: chip ? null : popup.stack.items[index]
                    readonly property bool hovered: iconHover.containsMouse || labelHover.containsMouse
                    readonly property real restX: popup.iconX + popup.fanDirection * 0.9 * index * index
                    readonly property real restY: popup.edge - 12 - popup.fanSize / 2 - index * popup.fanPitch

                    function activate() {
                        if (chip)
                            popup.openFolder();
                        else
                            popup.openItem(entry);
                    }

                    height: popup.fanSize
                    opacity: popup.progress
                    rotation: popup.fanDirection * index * 1.2 * popup.progress
                    width: popup.fanSize
                    x: popup.iconX + (restX - popup.iconX) * popup.progress - width / 2
                    y: popup.iconY + (restY - popup.iconY) * popup.progress - height / 2

                    DockStackThumb {
                        anchors.fill: parent
                        item: leaf.entry
                        scale: leaf.hovered ? 1.12 : 1
                        visible: !leaf.chip
                    }
                    Rectangle {
                        anchors.centerIn: parent
                        color: leaf.hovered ? Theme.accent : Appearance.panel
                        height: width
                        radius: DesktopStyle.i3 ? 0 : width / 2
                        visible: leaf.chip
                        width: parent.width * 0.74

                        Text {
                            anchors.centerIn: parent
                            color: leaf.hovered ? Theme.onAccent : Theme.text
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 19
                            text: "arrow_outward"
                        }
                    }
                    MouseArea {
                        id: iconHover

                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        hoverEnabled: true

                        onClicked: leaf.activate()
                    }
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        color: leaf.hovered ? Theme.accent : Appearance.panel
                        height: 26
                        radius: DesktopStyle.i3 ? 0 : 13
                        width: caption.width + 24
                        x: popup.fanDirection > 0 ? -width - 10 : leaf.width + 10

                        Text {
                            id: caption

                            anchors.centerIn: parent
                            color: leaf.hovered ? Theme.onAccent : Theme.text
                            elide: Text.ElideMiddle
                            font.family: Appearance.uiFont
                            font.pixelSize: 12
                            text: !leaf.chip ? leaf.entry?.name || "" : popup.message ? popup.message : popup.stack.total > popup.fanCount ? (popup.stack.total - popup.fanCount) + Language.tr(" más en el gestor de archivos", " more in file manager") : popup.openText
                            textFormat: Text.PlainText
                            width: Math.min(260, implicitWidth)
                        }
                        MouseArea {
                            id: labelHover

                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            hoverEnabled: true

                            onClicked: leaf.activate()
                        }
                    }
                }
            }
        }

        // ------------------------------------------------- grid and list panel
        Item {
            id: sheet

            readonly property bool gridView: popup.view === "grid"
            readonly property real cellHeight: 100
            readonly property real cellWidth: 104
            readonly property int columns: Math.max(3, Math.min(5, popup.count))
            readonly property real headerHeight: 42
            readonly property real rowHeight: 30
            readonly property real room: (DockConfig.horizontal ? popup.edge - 16 : popup.height - 10) - popup.ceiling - headerHeight - 14
            readonly property real contentRoom: {
                if (popup.message)
                    return 60;
                if (gridView)
                    return Math.min(Math.ceil(popup.count / columns), Math.max(1, Math.floor(room / cellHeight)), 4) * cellHeight;
                return Math.min(popup.count, Math.max(1, Math.floor(room / rowHeight)), 14) * rowHeight;
            }

            height: headerHeight + contentRoom + 10
            opacity: popup.progress
            scale: 0.88 + 0.12 * popup.progress
            transformOrigin: DockConfig.horizontal ? Item.Bottom : DockConfig.position === "left" ? Item.Left : Item.Right
            visible: popup.view !== "fan"
            width: gridView ? columns * cellWidth + 16 : 320
            x: DockConfig.horizontal ? Math.max(8, Math.min(popup.iconX - width / 2, popup.width - width - 8)) : DockConfig.position === "left" ? popup.edge + 14 : popup.edge - width - 14
            y: DockConfig.horizontal ? popup.edge - height - 14 : Math.max(popup.ceiling, Math.min(popup.iconY - height / 2, popup.height - height - 8))

            // Callout pointing back at the dock icon.
            Canvas {
                id: tip

                readonly property color ink: Appearance.panel
                readonly property bool sideways: !DockConfig.horizontal

                height: sideways ? 18 : 9
                width: sideways ? 9 : 18
                x: !sideways ? Math.max(14, Math.min(popup.iconX - sheet.x - width / 2, sheet.width - width - 14)) : DockConfig.position === "left" ? -width : sheet.width
                y: !sideways ? sheet.height : Math.max(14, Math.min(popup.iconY - sheet.y - height / 2, sheet.height - height - 14))

                onInkChanged: requestPaint()
                onSidewaysChanged: requestPaint()
                onPaint: {
                    const ctx = getContext("2d");
                    ctx.reset();
                    ctx.fillStyle = ink;
                    ctx.beginPath();
                    if (!sideways) {
                        ctx.moveTo(0, 0);
                        ctx.lineTo(width, 0);
                        ctx.lineTo(width / 2, height);
                    } else if (DockConfig.position === "left") {
                        ctx.moveTo(width, 0);
                        ctx.lineTo(width, height);
                        ctx.lineTo(0, height / 2);
                    } else {
                        ctx.moveTo(0, 0);
                        ctx.lineTo(0, height);
                        ctx.lineTo(width, height / 2);
                    }
                    ctx.fill();
                }
            }
            MenuSurface {
                anchors.fill: parent
                legacyRadius: 16

                // Clicks on the panel itself must not reach the closing area.
                MouseArea {
                    acceptedButtons: Qt.AllButtons
                    anchors.fill: parent
                }
                Text {
                    color: Theme.text
                    elide: Text.ElideRight
                    font.family: Appearance.uiFont
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                    height: sheet.headerHeight
                    text: popup.stack.current.name
                    verticalAlignment: Text.AlignVCenter
                    width: parent.width - openButton.width - 30
                    x: 16
                }
                Rectangle {
                    id: openButton

                    anchors.right: parent.right
                    anchors.rightMargin: 10
                    color: openHover.containsMouse ? Theme.accent : Appearance.control
                    height: 26
                    radius: DesktopStyle.i3 ? 0 : 13
                    width: openLabel.implicitWidth + 24
                    y: 8

                    Text {
                        id: openLabel

                        anchors.centerIn: parent
                        color: openHover.containsMouse ? Theme.onAccent : Theme.text
                        font.family: Appearance.uiFont
                        font.pixelSize: 11
                        text: (popup.stack.total > popup.count ? popup.count + " / " + popup.stack.total + " · " : "") + Language.tr("Abrir carpeta", "Open folder")
                    }
                    MouseArea {
                        id: openHover

                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        hoverEnabled: true

                        onClicked: popup.openFolder()
                    }
                }
                Text {
                    color: popup.stack.error ? Theme.red : Theme.muted
                    font.family: Appearance.uiFont
                    font.pixelSize: 12
                    height: sheet.contentRoom
                    horizontalAlignment: Text.AlignHCenter
                    text: popup.message
                    textFormat: Text.PlainText
                    verticalAlignment: Text.AlignVCenter
                    visible: !!popup.message
                    width: parent.width - 24
                    wrapMode: Text.Wrap
                    x: 12
                    y: sheet.headerHeight
                }
                GridView {
                    id: grid

                    boundsBehavior: Flickable.StopAtBounds
                    cellHeight: sheet.cellHeight
                    cellWidth: sheet.cellWidth
                    clip: true
                    height: sheet.contentRoom
                    // A count, not the array: late previews keep the scroll.
                    model: popup.view === "grid" && !popup.message ? popup.count : 0
                    visible: sheet.gridView && !popup.message
                    width: sheet.columns * sheet.cellWidth
                    x: 8
                    y: sheet.headerHeight

                    delegate: Item {
                        id: tile

                        required property int index
                        readonly property var entry: popup.stack.items[index]

                        height: grid.cellHeight
                        width: grid.cellWidth

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 2
                            color: tileHover.containsMouse ? Appearance.hover : "transparent"
                            radius: DesktopStyle.i3 ? 0 : 10
                        }
                        DockStackThumb {
                            height: 52
                            item: tile.entry
                            width: 80
                            x: (parent.width - width) / 2
                            y: 8
                        }
                        Text {
                            color: Theme.text
                            elide: Text.ElideRight
                            font.family: Appearance.uiFont
                            font.pixelSize: 11
                            horizontalAlignment: Text.AlignHCenter
                            maximumLineCount: 2
                            text: tile.entry?.name || ""
                            textFormat: Text.PlainText
                            width: parent.width - 12
                            wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                            x: 6
                            y: 64
                        }
                        MouseArea {
                            id: tileHover

                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            hoverEnabled: true

                            onClicked: popup.openItem(tile.entry)
                        }
                    }
                }
                ListView {
                    id: list

                    boundsBehavior: Flickable.StopAtBounds
                    clip: true
                    height: sheet.contentRoom
                    model: popup.view === "list" && !popup.message ? popup.count : 0
                    visible: popup.view === "list" && !popup.message
                    width: parent.width - 12
                    x: 6
                    y: sheet.headerHeight

                    delegate: Rectangle {
                        id: line

                        required property int index
                        readonly property var entry: popup.stack.items[index]

                        color: lineHover.containsMouse ? Theme.accent : "transparent"
                        height: sheet.rowHeight
                        radius: DesktopStyle.i3 ? 0 : 6
                        width: ListView.view.width

                        DockStackThumb {
                            height: 22
                            item: line.entry
                            width: 26
                            x: 8
                            y: 4
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            color: lineHover.containsMouse ? Theme.onAccent : Theme.text
                            elide: Text.ElideMiddle
                            font.family: Appearance.uiFont
                            font.pixelSize: 12
                            text: line.entry?.name || ""
                            textFormat: Text.PlainText
                            width: parent.width - 54
                            x: 44
                        }
                        MouseArea {
                            id: lineHover

                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            hoverEnabled: true

                            onClicked: popup.openItem(line.entry)
                        }
                    }
                }
                Rectangle {
                    readonly property var view: sheet.gridView ? grid : list

                    color: Theme.alpha(Theme.text, 0.3)
                    height: view.visibleArea.heightRatio * view.height
                    radius: 2
                    visible: view.visible && view.visibleArea.heightRatio < 1
                    width: 3
                    x: parent.width - 6
                    y: view.y + view.visibleArea.yPosition * view.height
                }
            }
        }
    }
}
