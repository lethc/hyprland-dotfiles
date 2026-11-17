pragma ComponentBehavior: Bound
import QtQuick
import "../core"

// Entrance and exit for surfaces the bar opens. Put it inside the surface: on
// each show the parent slides in from the bar's edge while it fades in, down
// from a top bar and up from a bottom one, and on hide it returns the same
// way. The window has to stay mapped for the exit: AnimatedPopup and the
// overlays keep it for `exitDuration` after `shown` turns false.
Item {
    id: reveal

    required property bool shown
    property Item target: parent
    property real distance: 10
    // +1 starts below the final place (bottom bar), -1 above it (top bar).
    readonly property real side: DesktopStyle.bottom ? 1 : -1
    property real progress: 1
    readonly property int exitDuration: 160

    visible: false
    width: 0
    height: 0

    readonly property Translate shift: Translate {
        y: reveal.side * reveal.distance * (1 - reveal.progress)
    }
    readonly property Scale grow: Scale {
        origin.x: reveal.target ? reveal.target.width / 2 : 0
        origin.y: reveal.target && reveal.side < 0 ? 0 : reveal.target ? reveal.target.height : 0
        xScale: .97 + .03 * reveal.progress
        yScale: .97 + .03 * reveal.progress
    }

    // Start with the first frame the window actually presents: a panel that
    // takes a while to map would otherwise finish animating before it shows.
    property bool waiting: false
    function play() {
        exit.stop();
        entrance.stop();
        progress = 0;
        waiting = true;
        fallback.restart();
    }
    function start() {
        if (!waiting)
            return;
        waiting = false;
        fallback.stop();
        entrance.restart();
    }
    Component.onCompleted: {
        if (!target)
            return;
        target.transform = [grow, shift];
        target.opacity = Qt.binding(() => reveal.progress);
        if (shown)
            play();
    }
    onShownChanged: {
        if (shown) {
            play();
        } else {
            waiting = false;
            fallback.stop();
            entrance.stop();
            exit.restart();
        }
    }
    Connections {
        target: reveal.Window.window
        function onFrameSwapped() {
            reveal.start();
        }
    }
    Timer {
        id: fallback
        interval: 400
        onTriggered: reveal.start()
    }

    NumberAnimation {
        id: exit
        target: reveal
        property: "progress"
        to: 0
        duration: reveal.exitDuration
        // Start fading at once: an accelerating curve looks like a cut.
        easing.type: Easing.OutQuad
    }
    NumberAnimation {
        id: entrance
        target: reveal
        property: "progress"
        from: 0
        to: 1
        duration: 190
        easing.type: Easing.OutCubic
    }
}
