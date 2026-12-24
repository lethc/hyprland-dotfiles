pragma ComponentBehavior: Bound
import QtQuick
import "../core"
import "../services/AppIndexLogic.js" as AppIndex

// The A–Z index at the edge of the launcher's Apps mode: a reel with a few
// large letters, the current one in the middle. Turn the wheel, drag the reel
// or click a letter; it also follows the list while that scrolls. The alphabet
// goes round, so Z is one step above A.
Item {
    id: reel

    required property color ink
    required property color inkMuted
    required property color inkAccent
    required property color selFill
    required property string uiFont
    property var names: []
    // The letter at the top of the list; "" while the list is not alphabetical.
    property string current: ""
    // Only letters with applications, so every stop leads somewhere.
    readonly property var letters: AppIndex.letters(names)
    readonly property int index: Math.max(0, letters.indexOf(current))
    readonly property int pitch: 46
    // With too few letters to fill it, the reel has two ends instead.
    readonly property bool endless: letters.length * pitch > height + pitch
    property bool dragging: false
    // Where the hand has the reel, in letters; between two of them while it moves.
    property real held: 0
    property bool animated: true
    // The current letter, plus the whole turns taken to reach it the short way.
    property real goal: 0
    property real position: dragging ? held : goal

    signal picked(string letter)

    // Steps from a position to a letter, by the shorter side when it goes round.
    function away(letter: int, from: real): real {
        const steps = letter - from, count = letters.length;
        // A closed launcher has no letters: dividing by that would lose the place.
        return endless && count ? steps - count * Math.round(steps / count) : steps;
    }
    function wrapped(letter: int): int {
        const count = letters.length;
        return endless && count ? (letter % count + count) % count : Math.max(0, Math.min(count - 1, letter));
    }
    // The letter drawn at a height; -1 past the ends.
    function at(y: real): int {
        const found = Math.round(position + (y - height / 2) / pitch);
        return endless || (found >= 0 && found < letters.length) ? wrapped(found) : -1;
    }
    function settle(): void {
        goal = Math.round(goal + away(index, goal));
    }
    function pick(wanted: int): void {
        const letter = letters[wrapped(wanted)];
        if (letter && letter !== current)
            picked(letter);
    }

    clip: true
    width: 48

    onEndlessChanged: settle()
    onIndexChanged: settle()

    Behavior on position {
        enabled: reel.animated

        NumberAnimation {
            duration: 180
            easing.type: Easing.OutCubic
        }
    }
    Rectangle {
        anchors.centerIn: parent
        color: reel.selFill
        height: 48
        radius: DesktopStyle.i3 ? 0 : DesktopStyle.kali ? 4 : 12
        visible: reel.current !== ""
        width: 44
    }
    Repeater {
        model: reel.letters

        Text {
            id: glyph

            required property int index
            required property string modelData
            readonly property real offset: reel.away(index, reel.position)
            readonly property real away: Math.abs(offset)
            readonly property bool chosen: reel.current === modelData
            // Fades out at both ends instead of being cut.
            readonly property real edge: Math.min(1, Math.max(0, (reel.height / 2 - away * reel.pitch) / 34))

            color: chosen ? reel.inkAccent : mouse.pointed === index ? reel.ink : reel.inkMuted
            font.bold: true
            font.family: reel.uiFont
            font.pixelSize: 27
            height: reel.pitch
            horizontalAlignment: Text.AlignHCenter
            opacity: edge * (mouse.pointed === index ? 1 : Math.max(.55, 1 - away * .12))
            scale: Math.max(.62, 1 - away * .12)
            text: modelData
            verticalAlignment: Text.AlignVCenter
            visible: edge > 0
            width: reel.width
            y: reel.height / 2 + (offset - .5) * reel.pitch

            Behavior on color {
                ColorAnimation {
                    duration: 100
                }
            }
        }
    }
    MouseArea {
        id: mouse

        readonly property int pointed: containsMouse && !reel.dragging ? reel.at(mouseY) : -1
        property real pressedPosition: 0
        property real pressedY: 0
        property real turned: 0

        function drop(): void {
            reel.goal = Math.round(reel.held + reel.away(reel.index, reel.held));
            reel.animated = true; // Settle on the letter smoothly.
            reel.dragging = false;
        }

        anchors.fill: parent
        cursorShape: reel.dragging ? Qt.ClosedHandCursor : pointed >= 0 ? Qt.PointingHandCursor : Qt.ArrowCursor
        hoverEnabled: true
        preventStealing: true

        onCanceled: drop()
        onExited: turned = 0
        onPositionChanged: {
            if (!pressed)
                return;
            if (!reel.dragging) {
                if (Math.abs(mouseY - pressedY) < 6)
                    return;
                reel.held = pressedPosition;
                reel.animated = false;
                reel.dragging = true;
            }
            const moved = pressedPosition - (mouseY - pressedY) / reel.pitch;
            reel.held = reel.endless ? moved : Math.max(0, Math.min(reel.letters.length - 1, moved));
            reel.pick(Math.round(reel.held));
        }
        onPressed: {
            pressedY = mouseY;
            pressedPosition = reel.position;
        }
        onReleased: {
            if (reel.dragging)
                drop();
            else if (reel.at(mouseY) >= 0)
                reel.pick(reel.at(mouseY));
        }
        // One notch, one letter; touchpads add up their small movements. The
        // first notch from another order opens the first letter.
        onWheel: event => {
            turned += event.angleDelta.y;
            const notches = Math.trunc(turned / 120);
            if (!notches || reel.dragging)
                return;
            turned -= notches * 120;
            reel.pick(reel.current ? reel.index - notches : 0);
        }
    }
}
