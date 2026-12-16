pragma ComponentBehavior: Bound
import Quickshell
import QtQuick
import "../../core"
import "../../widgets"

// A reusable level of the cascade. Hover selects branches; clicks run leaves.
Rectangle {
    id: column

    required property var entries
    required property real maximumHeight
    property int selectedId: -1
    required property string title

    readonly property var entriesById: {
        const result = {};
        for (const item of entries)
            result[item.id] = item;
        return result;
    }
    ListModel { id: entryRows }
    function syncEntries() {
        if (!entryRows)
            return;
        const ids = entries.map(item => item.id);
        for (let i = 0; i < ids.length; ++i) {
            let found = -1;
            for (let j = i; j < entryRows.count; ++j) {
                if (entryRows.get(j).entryId === ids[i]) {
                    found = j;
                    break;
                }
            }
            if (found < 0)
                entryRows.insert(i, {entryId: ids[i]});
            else if (found !== i)
                entryRows.move(found, i, 1);
        }
        while (entryRows.count > ids.length)
            entryRows.remove(entryRows.count - 1);
    }
    onEntriesChanged: syncEntries()
    Component.onCompleted: syncEntries()

    signal chosen(var item, real rowY)
    signal hovered(var item, real rowY)
    signal scrolled

    border.width: 0
    border.color: Appearance.hairline
    color: Appearance.cascadePanel
    SurfaceEdge {
        anchors.fill: parent
        radius: parent.radius
    }
    height: Math.min(implicitHeight, maximumHeight)
    implicitHeight: content.implicitHeight + 16
    radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 6 : 12)

    Flickable {
        id: scroll
        objectName: "global-menu-scroll"

        anchors.fill: parent
        anchors.margins: 8
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        contentHeight: content.implicitHeight

        onContentYChanged: column.scrolled()

        Column {
            id: content

            spacing: 2
            width: parent.width

            Text {
                color: Theme.muted
                elide: Text.ElideRight
                font.family: Appearance.uiFont
                font.pixelSize: 12
                height: 24
                leftPadding: 10
                text: column.title
                textFormat: Text.PlainText
                verticalAlignment: Text.AlignVCenter
                width: parent.width
            }
            Repeater {
                model: entryRows

                Rectangle {
                    id: row

                    required property int entryId
                    readonly property var modelData: column.entriesById[entryId] || {id: entryId, label: "", enabled: false, separator: false, submenu: false, children: [], shortcut: ""}
                    objectName: "global-menu-row-" + entryId

                    color: (mouse.containsMouse || column.selectedId === modelData.id) && modelData.enabled && !modelData.separator ? Theme.accent : "transparent"
                    height: modelData.separator ? 7 : 24
                    radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 3 : 6)
                    width: content.width

                    Rectangle {
                        color: Appearance.divider
                        height: 1
                        visible: row.modelData.separator
                        width: parent.width - 16
                        x: 8
                        y: 4
                    }
                    Item {
                        anchors.fill: parent
                        visible: !row.modelData.separator

                        AppIcon {
                            anchors.verticalCenter: parent.verticalCenter
                            height: 18
                            iconSource: row.modelData.icon ? Quickshell.iconPath(row.modelData.icon, true) : ""
                            visible: !!row.modelData.icon && !row.modelData.toggle
                            width: 18
                            x: 7
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            color: (mouse.containsMouse || column.selectedId === row.modelData.id) ? (DesktopStyle.kali ? Appearance.menuAccentInk : Theme.onAccent) : Theme.accent
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 15
                            text: row.modelData.toggle === "radio" ? "radio_button_checked" : "check"
                            visible: !!row.modelData.checked
                            x: 7
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            color: !row.modelData.enabled ? Theme.muted : (mouse.containsMouse || column.selectedId === row.modelData.id) ? (DesktopStyle.kali ? Appearance.menuAccentInk : Theme.onAccent) : Theme.text
                            elide: Text.ElideRight
                            font.family: Appearance.uiFont
                            font.pixelSize: 12
                            text: row.modelData.label
                            textFormat: Text.PlainText
                            width: parent.width - 64 - shortcut.implicitWidth
                            x: 32
                        }
                        Text {
                            id: shortcut

                            anchors.right: parent.right
                            anchors.rightMargin: 12
                            anchors.verticalCenter: parent.verticalCenter
                            color: (mouse.containsMouse || column.selectedId === row.modelData.id) ? (DesktopStyle.kali ? Appearance.menuAccentInk : Theme.onAccent) : Theme.muted
                            font.family: Appearance.uiFont
                            font.pixelSize: 12
                            text: row.modelData.submenu ? "›" : (row.modelData.shortcut || "")
                            textFormat: Text.PlainText
                        }
                    }
                    MouseArea {
                        id: mouse

                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        enabled: row.modelData.enabled && !row.modelData.separator
                        hoverEnabled: true

                        onClicked: {
                            hoverDelay.stop();
                            column.chosen(row.modelData, row.mapToItem(column, 0, 0).y);
                        }
                        onEntered: hoverDelay.restart()
                        onExited: hoverDelay.stop()

                        Timer {
                            id: hoverDelay

                            interval: 180

                            onTriggered: if (mouse.containsMouse)
                                column.hovered(row.modelData, row.mapToItem(column, 0, 0).y)
                        }
                    }
                }
            }
            Text {
                color: Theme.muted
                font.family: Appearance.uiFont
                font.pixelSize: 12
                padding: 10
                text: Language.t("Sin opciones disponibles")
                visible: column.entries.length === 0
                width: parent.width
            }
        }
    }
}
