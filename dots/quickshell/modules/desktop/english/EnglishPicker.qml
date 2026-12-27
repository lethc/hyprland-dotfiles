import QtQuick
import "../../../core"
import "../countdowns"

// The language in use, which opens the menu to change it. A dot says that
// another one has something to review.
Rectangle {
    id: picker
    property var english: null
    property real unit: 1
    property real size: 12
    readonly property var lists: english?.lists ?? []
    readonly property bool others: lists.some(list => !list.chosen && list.left > 0)
    signal clicked

    objectName: "english-picker"
    visible: lists.length > 1
    width: Math.round(arrow.x + arrow.width + 5 * unit)
    height: Math.round((size + 12) * unit)
    radius: DesktopStyle.i3 ? 0 : height / 2
    color: press.containsMouse ? Theme.alpha(Theme.text, .14) : "transparent"
    Accessible.role: Accessible.Button
    Accessible.name: Language.tr("Idioma: ", "Language: ") + name.text

    CountdownLabel {
        id: name
        x: 7 * picker.unit
        anchors.verticalCenter: parent.verticalCenter
        width: Math.min(implicitWidth, 96 * picker.unit)
        text: picker.english?.list || Language.tr("Idioma", "Language")
        font.pixelSize: picker.size * picker.unit
        font.weight: Font.DemiBold
    }
    Text {
        id: arrow
        x: name.x + name.width + 1 * picker.unit
        anchors.verticalCenter: parent.verticalCenter
        text: "expand_more"
        color: Theme.muted
        font.family: "Material Symbols Rounded"
        font.pixelSize: (picker.size + 3) * picker.unit
    }
    Rectangle {
        objectName: "english-others"
        visible: picker.others
        x: arrow.x + arrow.width - 3 * picker.unit
        y: 4 * picker.unit
        width: 5 * picker.unit
        height: width
        radius: width / 2
        color: Theme.accent
    }
    MouseArea {
        id: press
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: picker.clicked()
    }
}
