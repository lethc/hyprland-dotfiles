pragma ComponentBehavior: Bound
import QtQuick
import "../../core"

// Follows the pointer while icons are dragged. One file shows its icon and
// name; several files show a stack of cards with a counter at the top left.
Item {
    id: ghost

    required property var controller
    property var items: []
    property real iconSize: 48
    readonly property int count: items.length
    readonly property bool stacked: count > 1
    readonly property real cardWidth: Math.round(iconSize * 2.5)
    readonly property real cardHeight: Math.round(iconSize * 1.7)
    // Back cards fan out to the left, so each shows a strip wide enough for
    // its icon: a folder behind two pictures stays recognisable.
    readonly property int cards: Math.min(3, count)
    readonly property real spread: Math.round(iconSize * .85)

    width: stacked ? cardWidth + 16 + spread * (cards - 1) : iconSize + 56
    height: stacked ? cardHeight + 16 : iconSize + 44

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
            radius: 4
            color: Theme.accent
            Text {
                id: name
                anchors.centerIn: parent
                width: Math.min(implicitWidth, ghost.width - 10)
                text: ghost.count ? ghost.items[0].label : ""
                elide: Text.ElideMiddle
                font.family: "Google Sans Flex"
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
            x: 12 + ghost.spread * (ghost.cards - 1 - depth)
            y: 12 - depth * 4
            rotation: -3 * depth
            radius: 7
            antialiasing: true
            color: thumb ? Qt.rgba(1, 1, 1, .95) : Theme.alpha(Theme.background, .88)
            opacity: depth === 0 ? .96 : .92 - depth * .06
            border.width: 1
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
            Image {
                // The front card centres its icon; back cards use their strip.
                visible: !card.thumb
                width: card.depth === 0 ? ghost.iconSize * 1.15 : Math.min(ghost.spread - 6, ghost.iconSize)
                height: width
                x: card.depth === 0 ? (parent.width - width) / 2 : (ghost.spread - width) / 2
                y: (parent.height - height) / 2
                source: card.thumb ? "" : ghost.controller.iconSource(card.entry)
                sourceSize.width: width * 2
                sourceSize.height: width * 2
                fillMode: Image.PreserveAspectFit
                asynchronous: true
                smooth: true
                mipmap: true
            }
        }
    }
    Rectangle {
        // Counter badge at the top left of the stack.
        visible: ghost.stacked
        z: 10
        x: 0
        y: 0
        width: Math.max(22, counter.implicitWidth + 12)
        height: 22
        radius: 11
        color: Theme.red
        border.width: 2
        border.color: Qt.rgba(1, 1, 1, .95)
        Text {
            id: counter
            anchors.centerIn: parent
            text: ghost.count
            font.family: "Google Sans Flex"
            font.pixelSize: 12
            font.bold: true
            color: "white"
        }
    }
}
