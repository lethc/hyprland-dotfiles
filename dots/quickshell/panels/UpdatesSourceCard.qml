pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import "../core"
import "../services/UpdateVersions.js" as Versions
import "../widgets"

// The pending packages of one source, a line each: the name and what changes in its version.
// It scrolls by itself, so that a long list never hides the other source.
Rectangle {
    id: card
    // Shared UpdatesState.
    required property var state
    // "repo" or "aur"
    required property string source
    readonly property var updates: state.packages.filter(item => item.source === source)
    readonly property int lineHeight: 24
    // All of it, before any limit of the panel.
    readonly property real fullHeight: list.y + (updates.length ? updates.length * lineHeight : empty.implicitHeight + 6) + 10

    radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 4 : 12)
    color: Appearance.control

    Text {
        id: symbol
        x: 12; y: 9
        text: card.source === "repo" ? "package_2" : "group"
        color: Theme.accent
        font.family: "Material Symbols Rounded"; font.pixelSize: 20
    }
    Text {
        anchors.left: symbol.right; anchors.leftMargin: 8
        anchors.right: total.left; anchors.rightMargin: 8
        anchors.verticalCenter: symbol.verticalCenter
        text: card.state.sourceTitle(card.source)
        textFormat: Text.PlainText
        color: Theme.text
        font.family: Appearance.uiFont; font.pixelSize: 13; font.bold: true
        elide: Text.ElideRight
    }
    Text {
        id: total
        objectName: "total"
        anchors.right: parent.right; anchors.rightMargin: 12
        anchors.verticalCenter: symbol.verticalCenter
        text: card.state.countLabel(card.source)
        color: card.updates.length ? Theme.accent : Theme.muted
        font.family: Appearance.uiFont; font.pixelSize: 18; font.bold: true
    }
    Text {
        id: empty
        objectName: "empty"
        visible: !card.updates.length
        x: 12; y: list.y + 2; width: parent.width - 24
        text: card.state.sourceEmptyText(card.source)
        textFormat: Text.PlainText
        color: Theme.muted
        font.family: Appearance.uiFont; font.pixelSize: 12
        wrapMode: Text.Wrap
    }
    ListView {
        id: list
        objectName: "packages"
        x: 12; y: 38
        width: parent.width - 24; height: Math.max(0, parent.height - y - 10)
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: card.updates
        ScrollBar.vertical: ScrollBar {
            parent: card
            anchors.right: parent.right; anchors.rightMargin: 3
            y: list.y; height: list.height
            width: 4; policy: ScrollBar.AsNeeded
            // Visible without touching it: otherwise nothing tells that there is more below.
            contentItem: Rectangle { implicitWidth: 4; radius: DesktopStyle.i3 ? 0 : 2; color: Theme.muted; opacity: parent.size < 1 ? (parent.active ? .6 : .3) : 0 }
            background: Item {}
        }
        delegate: Item {
            id: line
            required property var modelData
            readonly property var versions: Versions.change(modelData.oldVersion, modelData.newVersion)
            readonly property real wanted: name.implicitWidth + 12 + arrow.implicitWidth + same.implicitWidth + changed.implicitWidth
            // The version it had goes first when they do not fit.
            readonly property bool whole: wanted + older.implicitWidth <= width
            readonly property bool cut: !whole || name.truncated || changed.truncated
            objectName: "package"
            width: ListView.view.width; height: card.lineHeight
            Accessible.role: Accessible.ListItem
            Accessible.name: modelData.name + ", " + modelData.oldVersion + " → " + modelData.newVersion
            Text {
                id: name
                objectName: "name"
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(implicitWidth, parent.width - 12 - version.width)
                text: line.modelData.name
                textFormat: Text.PlainText
                color: Theme.text
                font.family: Appearance.uiFont; font.pixelSize: 13
                elide: Text.ElideRight
            }
            Row {
                id: version
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                Text {
                    id: older
                    objectName: "older"
                    visible: line.whole
                    text: line.versions.old
                    textFormat: Text.PlainText
                    color: Theme.muted
                    font.family: Appearance.uiFont; font.pixelSize: 11
                }
                // The arrow may come from another, taller font: all of them sit on one baseline.
                Text {
                    id: arrow
                    anchors.baseline: older.baseline
                    text: " → "
                    color: Theme.muted
                    font.family: Appearance.uiFont; font.pixelSize: 11
                }
                Text {
                    id: same
                    objectName: "same"
                    anchors.baseline: older.baseline
                    text: line.versions.same
                    textFormat: Text.PlainText
                    color: Theme.muted
                    font.family: Appearance.uiFont; font.pixelSize: 11
                }
                Text {
                    id: changed
                    objectName: "changed"
                    anchors.baseline: older.baseline
                    width: Math.min(implicitWidth, Math.max(40, line.width * .55 - arrow.implicitWidth - same.implicitWidth))
                    text: line.versions.changed
                    textFormat: Text.PlainText
                    color: Theme.accent
                    font.family: Appearance.uiFont; font.pixelSize: 11; font.bold: true
                    elide: Text.ElideRight
                }
            }
            HoverHandler { id: hover }
            ControlToolTip {
                visible: hover.hovered && line.cut
                text: line.modelData.name + "\n" + line.modelData.oldVersion + " → " + line.modelData.newVersion
            }
        }
    }
}
