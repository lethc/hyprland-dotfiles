pragma ComponentBehavior: Bound
import QtQuick
import "../../core"
import "../../widgets"

// The fonts of the computer, each with its own letters, and a search to get to one.
Rectangle {
    id: fonts
    property string current: ""
    signal picked(string family)
    signal closed
    readonly property var families: {
        const wanted = search.text.toLowerCase();
        return Qt.fontFamilies().filter(family => family.toLowerCase().includes(wanted));
    }
    width: 240
    height: 268
    radius: DesktopStyle.i3 ? 0 : 10
    color: Theme.alpha(Theme.background, .98)
    border.width: DesktopStyle.i3 ? 1 : 0
    border.color: Theme.border
    Component.onCompleted: {
        search.forceActiveFocus();
        list.positionViewAtIndex(Math.max(0, families.indexOf(current)), ListView.Center);
    }
    SurfaceEdge {
        anchors.fill: parent
        radius: fonts.radius
        visible: !DesktopStyle.i3
    }
    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.AllButtons
        onWheel: wheel => wheel.accepted = true
    }
    Rectangle {
        id: field
        x: 8
        y: 8
        width: parent.width - 16
        height: 28
        radius: DesktopStyle.i3 ? 0 : 7
        color: Appearance.control
        Text {
            anchors.fill: search
            verticalAlignment: Text.AlignVCenter
            visible: !search.text
            text: Language.tr("Buscar una fuente", "Search for a font")
            color: Appearance.uiMuted
            font: search.font
        }
        TextInput {
            id: search
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            verticalAlignment: TextInput.AlignVCenter
            color: Appearance.uiText
            clip: true
            font.family: Appearance.uiFont
            font.pixelSize: 12
            onTextChanged: list.currentIndex = 0
            Keys.onDownPressed: list.incrementCurrentIndex()
            Keys.onUpPressed: list.decrementCurrentIndex()
            Keys.onEscapePressed: fonts.closed()
            onAccepted: if (fonts.families.length)
                fonts.picked(fonts.families[Math.max(0, list.currentIndex)])
        }
    }
    ListView {
        id: list
        anchors {
            left: parent.left
            right: parent.right
            top: field.bottom
            bottom: parent.bottom
            margins: 8
        }
        clip: true
        model: fonts.families
        boundsBehavior: Flickable.StopAtBounds
        delegate: Rectangle {
            id: entry
            required property string modelData
            required property int index
            width: list.width
            height: 28
            radius: DesktopStyle.i3 ? 0 : 6
            color: entryArea.containsMouse || (search.text && ListView.isCurrentItem) ? Appearance.uiHover : modelData === fonts.current ? Appearance.uiSelection : "transparent"
            Text {
                x: 10
                width: parent.width - 20
                anchors.verticalCenter: parent.verticalCenter
                text: entry.modelData
                elide: Text.ElideRight
                color: entry.modelData === fonts.current ? Appearance.uiAccent : Appearance.uiText
                font.family: entry.modelData
                font.pixelSize: 13
            }
            MouseArea {
                id: entryArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: fonts.picked(entry.modelData)
            }
        }
    }
}
