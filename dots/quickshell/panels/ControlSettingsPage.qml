pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import "../core"
import "../widgets"

Item {
    id: page
    required property var provider
    required property var monitors
    property string selectedOutput: monitors[0]?.name || ""
    property var drag: null
    property int dragSerial: 0
    signal backRequested
    signal closeRequested
    signal moveRequested
    function cancelDrag() {
        drag = null;
        ++dragSerial;
    }
    onVisibleChanged: if (!visible)
        cancelDrag()
    onMonitorsChanged: {
        if (!monitors.some(m => m.name === selectedOutput))
            selectedOutput = monitors[0]?.name || "";
        if (drag?.output && !monitors.some(m => m.name === drag.output))
            cancelDrag();
    }
    function begin(id, output, item, x, y) {
        if (!ControlCenter.ready || !ControlCenter.meta(id))
            return;
        const p = item.mapToItem(page, x, y);
        drag = {
            id,
            output,
            x: p.x,
            y: p.y,
            token: ++dragSerial
        };
    }
    function move(item, x, y) {
        if (!drag)
            return;
        const p = item.mapToItem(page, x, y);
        drag = Object.assign({}, drag, {
            x: p.x,
            y: p.y
        });
    }
    function target(x, y) {
        const viewport = displays.mapFromItem(page, x, y);
        if (viewport.x < 0 || viewport.x >= displays.width || viewport.y < 0 || viewport.y >= displays.height)
            return null;
        for (let i = 0; i < monitorCards.count; i++) {
            const card = monitorCards.itemAt(i);
            if (!card)
                continue;
            const p = card.mapFromItem(page, x, y);
            if (p.x >= 0 && p.x < card.width && p.y >= 30 && p.y < 100) {
                const point = card.list.mapFromItem(page, x, y);
                const ids = ControlCenter.barIdsFor(card.modelData.name);
                let index = card.list.indexAt(point.x + card.list.contentX, card.list.height / 2);
                if (index >= 0) {
                    const item = card.list.itemAtIndex(index);
                    if (item && point.x + card.list.contentX > item.x + item.width / 2)
                        index++;
                }
                return {
                    output: card.modelData.name,
                    before: index >= 0 ? ids[index] || "" : ""
                };
            }
        }
        return null;
    }
    function drop(item, x, y) {
        if (!drag)
            return;
        move(item, x, y);
        const request = drag, destination = target(drag.x, drag.y);
        const p = gallery.mapFromItem(page, drag.x, drag.y);
        const remove = request.output && p.x >= 0 && p.y >= 0 && p.x < gallery.width && p.y < gallery.height;
        drag = null;
        Qt.callLater(() => {
            if (request.token !== dragSerial || !page.visible)
                return;
            if (destination && monitors.some(m => m.name === destination.output)) {
                if (request.output && request.output !== destination.output)
                    ControlCenter.moveBarControl(request.output, request.id, "", false);
                ControlCenter.moveBarControl(destination.output, request.id, destination.before);
                selectedOutput = destination.output;
            } else if (remove)
                ControlCenter.moveBarControl(request.output, request.id, "", false);
        });
    }
    MouseArea {
        width: parent.width - 92
        height: 54
        cursorShape: Qt.OpenHandCursor
        onPressed: page.moveRequested()
    }
    DesktopButton {
        x: 18
        y: 14
        width: 32
        height: 28
        text: "‹"
        onClicked: page.backRequested()
        Accessible.name: Language.tr("Volver", "Back")
    }
    Text {
        x: 60
        y: 20
        text: Language.tr("Controles y monitores", "Controls and monitors")
        color: Theme.text
        font.family: "Google Sans Flex"
        font.pixelSize: 17
        font.bold: true
    }
    DesktopButton {
        x: parent.width - 50
        y: 14
        width: 30
        height: 28
        text: "×"
        onClicked: page.closeRequested()
    }
    Flickable {
        id: displays
        x: 18
        y: 58
        width: parent.width - 36
        height: 138
        contentWidth: monitorRow.width
        contentHeight: height
        clip: true
        flickableDirection: Flickable.HorizontalFlick
        ScrollBar.horizontal: ScrollBar {
            policy: ScrollBar.AsNeeded
        }
        Row {
            id: monitorRow
            spacing: 12
            Repeater {
                id: monitorCards
                model: page.monitors
                Rectangle {
                    id: card
                    objectName: "monitor-card-" + modelData.name
                    required property var modelData
                    readonly property alias list: barList
                    readonly property var destination: page.drag ? page.target(page.drag.x, page.drag.y) : null
                    width: Math.max(290, Math.min(430, (displays.width - 12) / Math.min(2, Math.max(1, page.monitors.length))))
                    height: 122
                    radius: 10
                    color: Appearance.card
                    border.width: 1
                    border.color: page.selectedOutput === modelData.name ? Theme.accent : Appearance.hairline
                    Text {
                        x: 12
                        y: 9
                        width: parent.width - 88
                        text: card.modelData.name + " · " + (card.modelData.width || "") + " × " + (card.modelData.height || "")
                        elide: Text.ElideRight
                        color: Theme.text
                        font.family: "Google Sans Flex"
                        font.pixelSize: 12
                    }
                    DesktopButton {
                        anchors.right: parent.right
                        anchors.rightMargin: 6
                        y: 5
                        flat: true
                        text: Language.tr("Restablecer", "Reset")
                        font.pixelSize: 10
                        onClicked: ControlCenter.resetMonitorBar(card.modelData.name)
                    }
                    Rectangle {
                        x: 8
                        y: 32
                        width: parent.width - 16
                        height: 64
                        radius: 6
                        color: Theme.alpha(Theme.blue, .12)
                        border.width: card.destination?.output === card.modelData.name ? 2 : 0
                        border.color: Theme.accent
                        MouseArea {
                            anchors.fill: parent
                            onClicked: page.selectedOutput = card.modelData.name
                        }
                        Rectangle {
                            x: 20
                            y: 18
                            width: parent.width * .25
                            height: 34
                            radius: 4
                            color: Theme.alpha(Theme.surface, .60)
                        }
                        Rectangle {
                            width: parent.width
                            height: 34
                            y: DesktopStyle.bottom ? parent.height - height : 0
                            color: Appearance.bar
                            radius: 4
                            ListView {
                                id: barList
                                x: 6
                                y: 1
                                width: parent.width - 12
                                height: 32
                                clip: true
                                orientation: ListView.Horizontal
                                spacing: 4
                                model: ControlCenter.barIdsFor(card.modelData.name)
                                delegate: Rectangle {
                                    id: control
                                    objectName: "monitor-control-" + card.modelData.name + "-" + modelData
                                    required property string modelData
                                    readonly property var info: page.provider.dataFor(modelData)
                                    width: 30
                                    height: 30
                                    radius: 5
                                    color: mouse.containsMouse ? Appearance.hover : Appearance.control
                                    opacity: page.drag?.id === modelData && page.drag?.output === card.modelData.name ? .35 : 1
                                    Text {
                                        anchors.centerIn: parent
                                        text: control.info.iconSource ? "" : control.info.icon || "widgets"
                                        font.family: "Material Symbols Rounded"
                                        font.pixelSize: 17
                                        color: Theme.text
                                    }
                                    Image {
                                        anchors.centerIn: parent
                                        width: 18
                                        height: 18
                                        source: control.info.iconSource || ""
                                        fillMode: Image.PreserveAspectFit
                                    }
                                    MouseArea {
                                        id: mouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        preventStealing: true
                                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                                        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                                        property point pressPoint
                                        property bool moving: false
                                        onPressed: event => {
                                            pressPoint = Qt.point(event.x, event.y);
                                            moving = false;
                                        }
                                        onPositionChanged: event => {
                                            if (!pressed || pressedButtons !== Qt.LeftButton)
                                                return;
                                            if (!moving && Math.hypot(event.x - pressPoint.x, event.y - pressPoint.y) > 6) {
                                                moving = true;
                                                page.begin(control.modelData, card.modelData.name, mouse, event.x, event.y);
                                            }
                                            if (moving)
                                                page.move(mouse, event.x, event.y);
                                        }
                                        onReleased: event => {
                                            if (moving) {
                                                moving = false;
                                                page.drop(mouse, event.x, event.y);
                                            } else if (event.button === Qt.RightButton)
                                                Qt.callLater(() => ControlCenter.moveBarControl(card.modelData.name, control.modelData, "", false));
                                        }
                                        onCanceled: {
                                            moving = false;
                                            page.cancelDrag();
                                        }
                                    }
                                    ControlToolTip {
                                        visible: mouse.containsMouse && !mouse.pressed
                                        text: ControlCenter.meta(control.modelData)?.name || control.modelData
                                        delay: 600
                                    }
                                }
                            }
                        }
                    }
                    Text {
                        x: 12
                        y: 102
                        width: parent.width - 24
                        text: page.selectedOutput === card.modelData.name ? Language.tr("Monitor seleccionado", "Selected monitor") : Language.tr("Haz clic para seleccionar", "Click to select")
                        color: Theme.muted
                        font.family: "Google Sans Flex"
                        font.pixelSize: 10
                    }
                }
            }
        }
    }
    Text {
        x: 20
        y: 166
        visible: page.monitors.length === 0
        text: Language.tr("No hay monitores conectados", "No connected monitors")
        color: Theme.muted
    }
    ControlGallery {
        id: gallery
        x: 12
        y: 204
        width: parent.width - 24
        height: Math.max(160, parent.height - y - 12)
        provider: page.provider
        outputName: page.selectedOutput
        hint: Language.tr("Arrastra a una barra para añadir o reordenar; devuelve aquí un control para quitarlo.", "Drag onto a bar to add or reorder; drag a control back here to remove it.")
        onSelected: id => {
            const output = page.selectedOutput;
            if (output && !ControlCenter.inBar(id, output))
                Qt.callLater(() => ControlCenter.moveBarControl(output, id));
        }
        onCloseRequested: page.backRequested()
        onDragBegin: (id, item, x, y) => page.begin(id, "", item, x, y)
        onDragMove: (item, x, y) => page.move(item, x, y)
        onDragEnd: (item, x, y) => page.drop(item, x, y)
        onDragCancel: page.cancelDrag()
    }
    Rectangle {
        visible: !!page.drag
        z: 999
        x: (page.drag?.x || 0) + 12
        y: (page.drag?.y || 0) + 12
        width: Math.min(220, label.implicitWidth + 24)
        height: 34
        radius: 8
        color: Theme.accent
        Text {
            id: label
            anchors.centerIn: parent
            width: parent.width - 16
            elide: Text.ElideRight
            text: ControlCenter.meta(page.drag?.id || "")?.name || ""
            color: Theme.onAccent
            font.family: "Google Sans Flex"
            font.pixelSize: 12
        }
    }
}
