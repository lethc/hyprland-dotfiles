pragma ComponentBehavior: Bound
import QtQuick

// Animate artwork only: the slot, pointer target and restore geometry stay put.
Item {
    id: bounce
    property real amplitude: 18
    property real offset: 0
    readonly property bool running: flight.running

    function play() {
        if (enabled && !running) flight.start();
    }
    function cancel() {
        flight.stop();
        offset = 0;
    }
    onEnabledChanged: if (!enabled) cancel()
    SequentialAnimation {
        id: flight
        NumberAnimation { target: bounce; property: "offset"; to: bounce.amplitude; duration: 170; easing.type: Easing.OutQuad }
        NumberAnimation { target: bounce; property: "offset"; to: 0; duration: 230; easing.type: Easing.InQuad }
        NumberAnimation { target: bounce; property: "offset"; to: bounce.amplitude * .45; duration: 130; easing.type: Easing.OutQuad }
        NumberAnimation { target: bounce; property: "offset"; to: 0; duration: 170; easing.type: Easing.InQuad }
    }
}
