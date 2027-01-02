pragma ComponentBehavior: Bound
import QtQuick
import "../../core"
import "Region.js" as Region

// The choice of what to capture: a drag is a region and a click is the window under the pointer.
Item {
    id: choosing
    required property var capture
    required property var output
    required property var windows
    required property real ratio
    property bool active: false
    readonly property bool focused: capture.output === output.name
    readonly property string mode: capture.mode
    property point pointer: Qt.point(-1, -1)
    property point origin
    property bool dragging: false
    // How far down the pile the wheel went.
    property int depth: 0
    readonly property var under: Region.windowsAt(windows, pointer.x, pointer.y)
    readonly property var hovered: focused && !dragging && !bar.hovered && under.length ? under[Math.min(depth, under.length - 1)] : null
    readonly property var region: dragging ? Region.snap(Region.between(origin, pointer), width, height, ratio) : null
    readonly property var shown: region ?? hovered

    onActiveChanged: {
        dragging = false;
        depth = 0;
        const at = capture.shot?.pointer;
        if (active && at)
            pointer = Qt.point(at.x - output.x, at.y - output.y);
    }
    function chosen(kind, box, window) {
        if (capture.mode === "scroll") {
            const found = Region.scrollable(windows, box);
            if (found)
                capture.startScroll({output: output.name, box: found.box, ratio: ratio, window: found.window});
            return;
        }
        capture.choose({kind: kind, output: output.name, box: box, pixels: Region.pixels(box, ratio), ratio: ratio, window: window || null});
    }
    function takeScreen() {
        chosen("screen", {x: 0, y: 0, width: width, height: height});
    }
    function takeWindow() {
        if (hovered)
            chosen("window", {x: hovered.x, y: hovered.y, width: hovered.width, height: hovered.height}, hovered);
    }
    Keys.onPressed: event => {
        const nudge = {[Qt.Key_Left]: [-1, 0], [Qt.Key_Right]: [1, 0], [Qt.Key_Up]: [0, -1], [Qt.Key_Down]: [0, 1]}[event.key];
        if (event.key === Qt.Key_Escape)
            dragging ? dragging = false : capture.cancel();
        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
            takeWindow();
        else if (event.key === Qt.Key_F || event.key === Qt.Key_S)
            takeScreen();
        else if (event.key === Qt.Key_R)
            capture.mode = "region";
        else if (event.key === Qt.Key_W || event.key === Qt.Key_V)
            capture.mode = "window";
        else if (event.key === Qt.Key_D)
            capture.mode = "scroll";
        else if (nudge)
            pointer = Qt.point(Math.max(0, Math.min(width, pointer.x + nudge[0])), Math.max(0, Math.min(height, pointer.y + nudge[1])));
        else
            return;
        event.accepted = true;
    }

    // Everything but the choice is dimmed.
    Repeater {
        model: {
            const box = choosing.shown;
            if (!box)
                return [[0, 0, choosing.width, choosing.height]];
            const right = box.x + box.width, bottom = box.y + box.height;
            return [[0, 0, choosing.width, box.y], [0, bottom, choosing.width, choosing.height - bottom], [0, box.y, box.x, box.height], [right, box.y, choosing.width - right, box.height]];
        }
        Rectangle {
            required property var modelData
            x: modelData[0]
            y: modelData[1]
            width: modelData[2]
            height: modelData[3]
            color: "black"
            opacity: .45
        }
    }
    Rectangle {
        visible: !!choosing.shown
        x: (choosing.shown?.x ?? 0) - border.width
        y: (choosing.shown?.y ?? 0) - border.width
        width: (choosing.shown?.width ?? 0) + 2 * border.width
        height: (choosing.shown?.height ?? 0) + 2 * border.width
        color: "transparent"
        border.color: "white"
        border.width: choosing.dragging ? 1 : 2
        radius: choosing.dragging ? 0 : (choosing.hovered?.rounding ?? 0) + border.width
    }
    // The lines that cross at the pointer, light over dark so they show on anything.
    Repeater {
        model: choosing.active && choosing.focused && choosing.mode !== "window" && !bar.hovered ? 2 : 0
        Rectangle {
            required property int index
            x: index ? Math.round(choosing.pointer.x) - 1 : 0
            y: index ? 0 : Math.round(choosing.pointer.y) - 1
            width: index ? 3 : choosing.width
            height: index ? choosing.height : 3
            color: Theme.alpha(Qt.color("black"), .25)
            Rectangle {
                x: parent.index ? 1 : 0
                y: parent.index ? 0 : 1
                width: parent.index ? 1 : parent.width
                height: parent.index ? parent.height : 1
                color: Theme.alpha(Qt.color("white"), .8)
            }
        }
    }
    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: choosing.mode === "window" ? Qt.PointingHandCursor : Qt.CrossCursor
        property bool pressedHere: false
        onEntered: choosing.capture.output = choosing.output.name
        onPositionChanged: mouse => {
            choosing.capture.output = choosing.output.name;
            choosing.pointer = Qt.point(mouse.x, mouse.y);
            if (pressedHere && !choosing.dragging && choosing.mode !== "window" && Math.hypot(mouse.x - choosing.origin.x, mouse.y - choosing.origin.y) > 4)
                choosing.dragging = true;
        }
        onPressed: mouse => {
            if (mouse.button === Qt.RightButton) {
                choosing.capture.cancel();
                return;
            }
            pressedHere = true;
            choosing.origin = Qt.point(mouse.x, mouse.y);
            choosing.pointer = choosing.origin;
        }
        onReleased: {
            if (!pressedHere)
                return;
            pressedHere = false;
            if (choosing.dragging) {
                const box = choosing.region;
                choosing.dragging = false;
                if (box.width > 2 && box.height > 2)
                    choosing.chosen("region", box);
            } else {
                choosing.takeWindow();
            }
        }
        onCanceled: {
            pressedHere = false;
            choosing.dragging = false;
        }
        onWheel: wheel => choosing.depth = Math.max(0, Math.min(choosing.under.length - 1, choosing.depth + (wheel.angleDelta.y < 0 ? 1 : -1)))
    }
    SizeLabel {
        visible: choosing.dragging
        box: choosing.region
        ratio: choosing.ratio
        bounds: choosing
    }
    CaptureBar {
        id: bar
        visible: choosing.focused && !choosing.dragging
        capture: choosing.capture
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 28
        onScreenRequested: choosing.takeScreen()
        onCancelled: choosing.capture.cancel()
        closable: true
    }
}
