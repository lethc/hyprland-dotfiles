pragma ComponentBehavior: Bound
import QtQuick
import "../core"

// The meanings of a word in the answer of the search, numbered. A click copies one of them.
Column {
    id: list
    property var senses: []
    // How many more the dictionary has.
    property int more: 0
    property color ink: Appearance.uiText
    property color inkMuted: Appearance.uiMuted
    property color inkAccent: Appearance.uiAccent
    signal chosen(string text)
    spacing: 4

    Repeater {
        model: list.senses
        Item {
            id: sense
            required property var modelData
            required property int index
            width: list.width
            height: body.height
            Accessible.role: Accessible.Button
            Accessible.name: body.text
            Accessible.onPressAction: list.chosen(modelData.text)
            Text {
                id: number
                width: 18
                text: sense.index + 1
                color: list.inkAccent
                font: body.font
            }
            Text {
                id: body
                objectName: "sense-" + sense.index
                x: number.width
                width: parent.width - x
                // It comes from a web page.
                text: (sense.modelData.part ? sense.modelData.part + " · " : "") + sense.modelData.text
                textFormat: Text.PlainText
                color: mouse.containsMouse ? list.inkAccent : list.ink
                font.family: Appearance.uiFont
                font.pixelSize: 12
                wrapMode: Text.Wrap
                maximumLineCount: 2
                elide: Text.ElideRight
            }
            MouseArea {
                id: mouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: list.chosen(sense.modelData.text)
            }
        }
    }
    Text {
        objectName: "more-senses"
        visible: list.more > 0
        x: 18
        text: list.more === 1 ? Language.tr("y 1 más en la fuente", "and 1 more at the source") : Language.tr("y " + list.more + " más en la fuente", "and " + list.more + " more at the source")
        color: list.inkMuted
        font.family: Appearance.uiFont
        font.pixelSize: 11
    }
}
