pragma ComponentBehavior: Bound
import QtQuick
import "../../core"

// Follows the pointer while icons are dragged. One file shows its icon and
// name; several files show a Deepin-style stack: cards share one spot, the
// back ones tilted so their edges show, with a counter at the bottom right.
Item {
    id: ghost

    required property var controller
    property var items: []
    property real iconSize: 48
    readonly property int count: items.length
    readonly property bool stacked: count > 1
    readonly property real cardWidth: Math.round(iconSize * 2.5)
    readonly property real cardHeight: Math.round(iconSize * 1.7)

    width: stacked ? cardWidth + 30 : iconSize + 56
    height: stacked ? cardHeight + 30 : iconSize + 44

    function preview(entry) {
        if (!entry)
            return "";
        return entry.thumb || (entry.image ? entry.uri : "");
    }

    // ---------------------------------------------------------- single file
    Item {
        visible: !ghost.stacked && ghost.count === 1
        anchors.fill: parent
        opacity: .82
        Image {
            id: single
            width: ghost.iconSize
            height: ghost.iconSize
            x: (parent.width - width) / 2
            source: ghost.count ? (ghost.preview(ghost.items[0]) || ghost.controller.iconSource(ghost.items[0])) : ""
            sourceSize.width: ghost.iconSize * 2
            sourceSize.height: ghost.iconSize * 2
            fillMode: Image.PreserveAspectFit
            asynchronous: true
            smooth: true
            mipmap: true
        }
        Rectangle {
            x: (parent.width - width) / 2
            y: single.height + 4
            width: Math.min(parent.width, name.implicitWidth + 10)
            height: name.implicitHeight + 2
            radius: DesktopStyle.i3 ? 0 : 4
            color: Theme.accent
            Text {
                id: name
                anchors.centerIn: parent
                width: Math.min(implicitWidth, ghost.width - 10)
                text: ghost.count ? ghost.items[0].label : ""
                elide: Text.ElideMiddle
                font.family: Appearance.uiFont
                font.pixelSize: 12
                color: Theme.onAccent
                textFormat: Text.PlainText
            }
        }
    }

    // ------------------------------------------------------------ the stack
    Repeater {
        model: ghost.stacked ? Math.min(3, ghost.count) : 0
        Rectangle {
            id: card
            required property int index
            // index 0 is the front card; back cards peek out up and left.
            readonly property int depth: index
            readonly property var entry: ghost.items[index]
            readonly property string thumb: ghost.preview(entry)
            z: 3 - depth
            width: ghost.cardWidth
            height: ghost.cardHeight
            x: 14
            y: 14
            rotation: depth === 0 ? 0 : depth === 1 ? -10 : 9
            radius: DesktopStyle.i3 ? 0 : 7
            antialiasing: true
            // Pictures get a white frame; icons (folders…) fill the card.
            color: thumb ? Qt.rgba(1, 1, 1, .95) : "transparent"
            opacity: depth === 0 ? .96 : .82
            border.width: thumb ? 1 : 0
            border.color: Qt.rgba(0, 0, 0, .18)
            Image {
                anchors.fill: parent
                anchors.margins: card.thumb ? 3 : 0
                visible: !!card.thumb
                source: card.thumb
                sourceSize.width: ghost.cardWidth * 2
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                smooth: true
                mipmap: true
                clip: true
            }
            Item {
                // Themed icons leave a transparent margin; crop it so the
                // folder's colour reaches the card edges, like Deepin.
                visible: !card.thumb
                anchors.fill: parent
                clip: true
                Image {
                    anchors.fill: parent
                    anchors.leftMargin: -parent.width * .08
                    anchors.rightMargin: -parent.width * .08
                    anchors.topMargin: -parent.height * .14
                    anchors.bottomMargin: -parent.height * .1
                    source: card.thumb ? "" : ghost.controller.iconSource(card.entry)
                    sourceSize.width: ghost.cardWidth * 2
                    sourceSize.height: ghost.cardHeight * 2
                    fillMode: Image.Stretch
                    asynchronous: true
                    smooth: true
                    mipmap: true
                }
            }
        }
    }
    Rectangle {
        // Counter badge at the bottom right of the front card.
        visible: ghost.stacked
        z: 10
        x: 14 + ghost.cardWidth - width / 2 - 2
        y: 14 + ghost.cardHeight - height / 2 - 2
        width: Math.max(22, counter.implicitWidth + 12)
        height: 22
        radius: DesktopStyle.i3 ? 0 : 11
        color: Theme.red
        border.width: 2
        border.color: Qt.rgba(1, 1, 1, .95)
        Text {
            id: counter
            anchors.centerIn: parent
            text: ghost.count
            font.family: Appearance.uiFont
            font.pixelSize: 12
            font.bold: true
            color: "white"
        }
    }
}
