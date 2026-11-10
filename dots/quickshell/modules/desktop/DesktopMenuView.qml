pragma ComponentBehavior: Bound
import QtQuick
import "../../core"
import "../../widgets"

// Context menu with one level of submenus, drawn like the dock and bar menus.
// Rows: {text, icon, shortcut, enabled, checked, destructive, separator, children, run}.
Item {
    id: view

    property var rows: []
    property point origin: Qt.point(0, 0)
    property int current: -1
    property int branch: -1
    property int childCurrent: -1
    readonly property real mainWidth: 236
    readonly property real childWidth: 214
    readonly property int rowHeight: DesktopStyle.deepin ? 26 : 24
    readonly property var children_: branch >= 0 && rows[branch] ? rows[branch].children || [] : []

    signal finished()

    function heightOf(list) {
        let h = 12;
        for (const row of list) h += row.separator ? 9 : rowHeight;
        return h;
    }
    function rowY(list, index) {
        let y = 6;
        for (let i = 0; i < index; ++i) y += list[i].separator ? 9 : rowHeight;
        return y;
    }
    function usable(row) { return row && !row.separator && row.enabled !== false; }
    function activate(row) {
        if (!usable(row))
            return;
        if (row.children && row.children.length) {
            branch = rows.indexOf(row);
            childCurrent = -1;
            return;
        }
        finished();
        if (row.run)
            Qt.callLater(row.run);
    }
    function step(list, index, delta) {
        for (let n = 0; n < list.length; ++n) {
            index = (index + delta + list.length) % list.length;
            if (usable(list[index])) return index;
        }
        return -1;
    }
    function reset() {
        current = -1;
        branch = -1;
        childCurrent = -1;
    }
    onRowsChanged: reset()

    readonly property bool growLeft: origin.x + mainWidth + childWidth + 4 > width
    readonly property real mainX: Math.max(4, Math.min(origin.x, width - mainWidth - 4))
    readonly property real mainY: Math.max(4, Math.min(origin.y, height - heightOf(rows) - 4))

    Keys.onPressed: event => {
        if (event.key === Qt.Key_Escape) finished();
        else if (event.key === Qt.Key_Down || event.key === Qt.Key_Up) {
            const delta = event.key === Qt.Key_Down ? 1 : -1;
            if (branch >= 0 && childCurrent >= 0 || branch >= 0 && event.key === Qt.Key_Down && current === branch && childCurrent >= 0)
                childCurrent = step(children_, childCurrent, delta);
            else
                current = step(rows, current < 0 ? (delta > 0 ? -1 : 0) : current, delta);
        } else if (event.key === Qt.Key_Right) {
            if (usable(rows[current]) && rows[current].children) {
                branch = current;
                childCurrent = step(children_, -1, 1);
            }
        } else if (event.key === Qt.Key_Left) {
            childCurrent = -1;
            branch = -1;
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
            if (branch >= 0 && childCurrent >= 0) activate(children_[childCurrent]);
            else activate(rows[current]);
        } else return;
        event.accepted = true;
    }

    MouseArea {
        // Any click outside the menu closes it.
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        onPressed: view.finished()
    }

    component MenuRow: Rectangle {
        id: row
        required property var modelData
        required property int index
        property bool highlighted: false
        property bool open: false
        signal hovered()
        signal clicked()
        width: parent ? parent.width : 0
        height: modelData.separator ? 9 : view.rowHeight
        radius: DesktopStyle.kali ? 3 : 4
        color: modelData.separator ? "transparent" : highlighted || open ? Appearance.menuFill(true, Theme.accent) : "transparent"
        readonly property bool active: (highlighted || open) && !modelData.separator
        readonly property color ink: modelData.enabled === false ? Theme.muted
            : active ? Theme.onAccent : modelData.destructive ? Theme.red : Theme.text
        opacity: modelData.enabled === false ? .5 : 1
        Rectangle {
            visible: row.modelData.separator === true
            anchors.verticalCenter: parent.verticalCenter
            x: 8
            width: parent.width - 16
            height: 1
            color: Appearance.divider
        }
        Text {
            visible: !row.modelData.separator
            anchors.verticalCenter: parent.verticalCenter
            x: 7
            text: row.modelData.checked ? "check" : row.modelData.icon || ""
            font.family: "Material Symbols Rounded"
            font.pixelSize: 15
            color: row.active ? row.ink : row.modelData.checked ? Theme.accent : row.modelData.destructive ? Theme.red : Theme.muted
        }
        Text {
            visible: !row.modelData.separator
            anchors.verticalCenter: parent.verticalCenter
            x: 30
            width: parent.width - x - shortcut.width - 14
            text: row.modelData.text || ""
            elide: Text.ElideRight
            font.family: "Google Sans Flex"
            font.pixelSize: 12
            color: row.ink
            textFormat: Text.PlainText
        }
        Text {
            id: shortcut
            visible: !row.modelData.separator
            anchors.right: parent.right
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            text: row.modelData.children && row.modelData.children.length ? (view.growLeft ? "‹" : "›") : row.modelData.shortcut || ""
            font.family: "Google Sans Flex"
            font.pixelSize: row.modelData.children ? 16 : 11
            color: row.active ? row.ink : Theme.muted
        }
        MouseArea {
            anchors.fill: parent
            enabled: !row.modelData.separator && row.modelData.enabled !== false
            hoverEnabled: true
            onEntered: row.hovered()
            onClicked: row.clicked()
        }
    }

    MenuSurface {
        id: main
        objectName: "desktop-menu"
        x: view.mainX
        y: view.mainY
        width: view.mainWidth
        height: view.heightOf(view.rows)
        legacyRadius: 12
        Column {
            x: 6
            y: 6
            width: parent.width - 12
            Repeater {
                model: view.rows
                MenuRow {
                    highlighted: view.current === index
                    open: view.branch === index
                    onHovered: {
                        view.current = index;
                        // Wait briefly so a diagonal move towards a submenu keeps it open.
                        branchDelay.restart();
                    }
                    onClicked: view.activate(modelData)
                }
            }
        }
        Timer {
            id: branchDelay
            interval: 150
            onTriggered: {
                const row = view.rows[view.current];
                if (view.usable(row) && row.children && row.children.length) {
                    if (view.branch !== view.current) { view.branch = view.current; view.childCurrent = -1; }
                } else view.branch = -1;
            }
        }
    }
    MenuSurface {
        id: child
        objectName: "desktop-submenu"
        visible: view.branch >= 0 && view.children_.length > 0
        width: view.childWidth
        height: view.heightOf(view.children_)
        x: view.growLeft ? main.x - width - 3 : main.x + main.width + 3
        y: Math.max(4, Math.min(main.y + view.rowY(view.rows, Math.max(0, view.branch)) - 6, view.height - height - 4))
        legacyRadius: 12
        Column {
            x: 6
            y: 6
            width: parent.width - 12
            Repeater {
                model: view.children_
                MenuRow {
                    highlighted: view.childCurrent === index
                    onHovered: { branchDelay.stop(); view.current = view.branch; view.childCurrent = index; }
                    onClicked: view.activate(modelData)
                }
            }
        }
    }
}
