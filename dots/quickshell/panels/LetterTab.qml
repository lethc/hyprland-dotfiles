pragma ComponentBehavior: Bound
import QtQuick
import "../core"
import "../services/AppIndexLogic.js" as AppIndex

// The A–Z index of the launcher's Apps mode: a tab with the current letter on
// the window's edge, that travels down like a scroll bar as the alphabet goes
// by. Drag it, turn the wheel over it or click further up or down the edge; it
// also follows the list while that scrolls.
Item {
    id: edge

    required property color ink
    required property color inkMuted
    required property color inkAccent
    required property color selFill
    required property color restFill
    required property string uiFont
    property var names: []
    // The letter at the top of the list; "" while the list is not alphabetical.
    property string current: ""
    // Only letters with applications, so every stop leads somewhere.
    readonly property var letters: AppIndex.letters(names)
    readonly property int last: Math.max(0, letters.length - 1)
    readonly property int index: Math.max(0, letters.indexOf(current))
    readonly property int tabHeight: 44
    // From one letter to the next.
    readonly property real pace: last > 0 ? Math.max(1, (height - tabHeight) / last) : 1
    property bool dragging: false
    // Where the hand has the tab, in letters; between two of them while it moves.
    property real held: 0
    property bool animated: true
    property real position: dragging ? held : index
    readonly property real tabTop: position * pace

    signal picked(string letter)

    function clamped(value: real): real {
        return Math.max(0, Math.min(last, value));
    }
    // The letter whose tab would be centred at a height.
    function at(y: real): int {
        return Math.round(clamped((y - tabHeight / 2) / pace));
    }
    function onTab(y: real): bool {
        return y >= tabTop && y <= tabTop + tabHeight;
    }
    function pick(wanted: int): void {
        const letter = letters[clamped(wanted)];
        if (letter && letter !== current)
            picked(letter);
    }

    width: 36

    Behavior on position {
        enabled: edge.animated

        NumberAnimation {
            duration: 180
            easing.type: Easing.OutCubic
        }
    }
    // The track, in two pieces so that it does not show through the tab.
    Repeater {
        model: 2

        Rectangle {
            required property int index
            readonly property real end: index ? edge.height : edge.tabTop - 6

            anchors.right: parent.right
            anchors.rightMargin: 5
            color: Theme.alpha(edge.inkMuted, mouse.containsMouse ? .45 : .25)
            height: Math.max(0, end - y)
            radius: DesktopStyle.i3 ? 0 : 1.5
            width: 3
            y: index ? edge.tabTop + edge.tabHeight + 6 : 0

            Behavior on color {
                ColorAnimation {
                    duration: 100
                }
            }
        }
    }
    // Where a click on the track would go.
    Text {
        anchors.right: parent.right
        anchors.rightMargin: 15
        color: edge.ink
        font.bold: true
        font.family: edge.uiFont
        font.pixelSize: 14
        text: edge.letters[mouse.pointed] || ""
        visible: mouse.pointed >= 0
        y: Math.max(0, Math.min(edge.height - height, mouse.mouseY - height / 2))
    }
    Rectangle {
        id: tab

        readonly property real corner: DesktopStyle.i3 ? 0 : DesktopStyle.kali ? 4 : 12

        anchors.right: parent.right
        bottomLeftRadius: corner
        color: edge.current || edge.dragging ? edge.selFill : edge.restFill
        height: edge.tabHeight
        topLeftRadius: corner
        // Pulled out a little while it is in use.
        width: edge.width + (mouse.grabbed ? 6 : 0)
        y: edge.tabTop

        Behavior on width {
            NumberAnimation {
                duration: 120
                easing.type: Easing.OutCubic
            }
        }
        Text {
            anchors.centerIn: parent
            color: edge.current ? edge.inkAccent : edge.ink
            font.bold: true
            font.family: edge.uiFont
            font.pixelSize: edge.current ? 20 : 12
            text: edge.current || "A–Z"
        }
    }
    MouseArea {
        id: mouse

        readonly property bool grabbed: edge.dragging || (containsMouse && edge.onTab(mouseY))
        readonly property int pointed: containsMouse && !pressed && !grabbed ? edge.at(mouseY) : -1
        property real pressedPosition: 0
        property real pressedY: 0
        property real turned: 0

        function drop(): void {
            edge.animated = true; // Settle on the letter smoothly.
            edge.dragging = false;
        }

        anchors.fill: parent
        cursorShape: edge.dragging ? Qt.ClosedHandCursor : Qt.PointingHandCursor
        hoverEnabled: true
        preventStealing: true

        onCanceled: drop()
        onExited: turned = 0
        onPositionChanged: {
            if (!pressed)
                return;
            if (!edge.dragging) {
                if (Math.abs(mouseY - pressedY) < 4)
                    return;
                edge.held = pressedPosition;
                edge.animated = false;
                edge.dragging = true;
            }
            edge.held = edge.clamped(pressedPosition + (mouseY - pressedY) / edge.pace);
            edge.pick(Math.round(edge.held));
        }
        onPressed: {
            pressedY = mouseY;
            // On the track the tab comes to the pointer, ready to be dragged on.
            pressedPosition = edge.onTab(mouseY) ? edge.position : edge.at(mouseY);
            edge.pick(Math.round(pressedPosition));
        }
        onReleased: if (edge.dragging) drop()
        // One notch, one letter; touchpads add up their small movements. The
        // first notch from another order opens the first letter.
        onWheel: event => {
            turned += event.angleDelta.y;
            const notches = Math.trunc(turned / 120);
            if (!notches || edge.dragging)
                return;
            turned -= notches * 120;
            edge.pick(edge.current ? edge.index - notches : 0);
        }
    }
}
