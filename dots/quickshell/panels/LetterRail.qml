pragma ComponentBehavior: Bound
import QtQuick
import "../core"
import "../services/AppIndexLogic.js" as AppIndex

// The A–Z index at the edge of the launcher's Apps mode. Click a letter, drag
// along the rail or turn the wheel over it; letters are short, so the one under
// the pointer is also shown large beside it.
Item {
    id: rail

    required property color ink
    required property color inkMuted
    required property color inkAccent
    required property color selFill
    required property color bubbleFill
    required property string uiFont
    property var names: []
    // The letter at the top of the list; "" while the list is not alphabetical.
    property string current: ""
    readonly property var letters: AppIndex.letters(names)
    readonly property var found: AppIndex.present(names)
    readonly property real step: height / Math.max(1, letters.length)
    readonly property string pointed: mouse.containsMouse || mouse.pressed ? at(mouse.mouseY) : ""

    signal picked(string letter)

    function at(y: real): string {
        const index = Math.max(0, Math.min(letters.length - 1, Math.floor(y / step)));
        return AppIndex.nearest(letters, found, letters[index]);
    }

    width: 26

    Repeater {
        model: rail.letters

        Rectangle {
            id: cell

            required property string modelData
            required property int index
            readonly property bool chosen: rail.current === modelData
            readonly property bool usable: !!rail.found[modelData]

            color: chosen ? rail.selFill : "transparent"
            height: Math.min(rail.step, 18)
            radius: DesktopStyle.i3 ? 0 : 5
            width: rail.width
            y: index * rail.step + (rail.step - height) / 2

            Text {
                anchors.centerIn: parent
                color: cell.chosen || rail.pointed === cell.modelData ? rail.inkAccent : cell.usable ? rail.ink : rail.inkMuted
                font.bold: cell.chosen || rail.pointed === cell.modelData
                font.family: rail.uiFont
                font.pixelSize: Math.max(9, Math.min(12, Math.floor(rail.step * .8)))
                opacity: cell.usable ? 1 : .4
                text: cell.modelData
            }
        }
    }
    MouseArea {
        id: mouse

        property string last: ""
        property real turned: 0

        function pick(letter: string): void {
            if (!letter || letter === last)
                return;
            last = letter;
            rail.picked(letter);
        }

        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        hoverEnabled: true
        preventStealing: true

        onExited: turned = 0
        onPositionChanged: if (pressed) pick(rail.at(mouseY))
        onPressed: {
            last = "";
            pick(rail.at(mouseY));
        }
        // One notch, one letter; touchpads add up their small movements.
        onWheel: event => {
            turned += event.angleDelta.y;
            const notches = Math.trunc(turned / 120);
            if (!notches)
                return;
            turned -= notches * 120;
            last = "";
            pick(AppIndex.step(rail.letters, rail.found, rail.current, -notches));
        }
    }
    Rectangle {
        id: bubble

        readonly property string letter: rail.pointed

        color: rail.bubbleFill
        height: 44
        radius: DesktopStyle.i3 ? 0 : 12
        visible: letter !== ""
        width: 44
        x: -width - 10
        y: Math.max(0, Math.min(rail.height - height, (rail.letters.indexOf(letter) + .5) * rail.step - height / 2))

        Text {
            anchors.centerIn: parent
            color: Theme.onAccent
            font.bold: true
            font.family: rail.uiFont
            font.pixelSize: 22
            text: bubble.letter
        }
    }
}
