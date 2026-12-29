pragma ComponentBehavior: Bound
import QtQuick
import "../core"

// The meanings of a word, numbered: a few in the answer of the search, all of them in
// the dictionary mode. A click copies one.
Column {
    id: list
    property var senses: []
    // How many more the dictionary has.
    property int more: 0
    property color ink: Appearance.uiText
    property color inkMuted: Appearance.uiMuted
    property color inkAccent: Appearance.uiAccent
    // The dictionary: whole meanings, under a heading for each part of speech, and one current.
    property bool grouped: false
    property int current: -1
    signal chosen(string text)
    signal picked(int index)
    function row(index) { return rows.itemAt(index); }
    spacing: 4

    Repeater {
        id: rows
        model: list.senses
        Item {
            id: sense
            required property var modelData
            required property int index
            readonly property bool headed: list.grouped && !!modelData.first && !!modelData.part
            width: list.width
            height: body.y + body.height + (list.grouped ? 4 : 0)
            Accessible.role: Accessible.Button
            Accessible.name: body.text
            Accessible.onPressAction: list.chosen(modelData.text)
            Text {
                id: heading
                objectName: "heading-" + sense.index
                visible: sense.headed
                topPadding: sense.index ? 10 : 0
                bottomPadding: 6
                text: sense.modelData.part
                textFormat: Text.PlainText
                color: list.inkAccent
                font.family: Appearance.uiFont
                font.pixelSize: 11
                font.bold: true
            }
            Rectangle {
                visible: list.current === sense.index
                x: -6
                y: body.y - 3
                width: parent.width + 6
                height: body.height + 6
                radius: 6
                color: Appearance.hover
            }
            Text {
                id: number
                y: body.y
                width: list.grouped ? 26 : 18
                text: sense.index + 1
                color: list.inkAccent
                font: body.font
            }
            Text {
                id: body
                objectName: "sense-" + sense.index
                x: number.width
                y: sense.headed ? heading.implicitHeight : 0
                width: parent.width - x
                // It comes from a web page.
                text: (sense.modelData.part && !list.grouped ? sense.modelData.part + " · " : "") + sense.modelData.text
                textFormat: Text.PlainText
                color: mouse.containsMouse ? list.inkAccent : list.ink
                font.family: Appearance.uiFont
                font.pixelSize: list.grouped ? 13 : 12
                wrapMode: Text.Wrap
                maximumLineCount: list.grouped ? 1000 : 2
                elide: Text.ElideRight
            }
            MouseArea {
                id: mouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    list.picked(sense.index);
                    list.chosen(sense.modelData.text);
                }
            }
        }
    }
    Text {
        objectName: "more-senses"
        visible: list.more > 0
        x: list.grouped ? 26 : 18
        text: list.more === 1 ? Language.tr("y 1 más en la fuente", "and 1 more at the source") : Language.tr("y " + list.more + " más en la fuente", "and " + list.more + " more at the source")
        color: list.inkMuted
        font.family: Appearance.uiFont
        font.pixelSize: 11
    }
}
