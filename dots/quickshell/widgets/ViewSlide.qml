pragma ComponentBehavior: Bound
import QtQuick

// Slides a view in when it becomes the current one. Put it inside the view
// and bind `key` to whatever names the current page: when the key changes
// while the parent is visible, the parent enters from the right (`forward`)
// or from the left (going back) while it fades in.
Item {
    id: slide

    property var key
    property bool forward: true
    property Item target: parent
    property real distance: 28
    property real progress: 1
    property real direction: 1

    visible: false
    width: 0
    height: 0

    readonly property Translate shift: Translate {
        x: slide.direction * slide.distance * (1 - slide.progress)
    }

    function play(towards) {
        direction = towards ? 1 : -1;
        entrance.restart();
    }
    Component.onCompleted: if (target) {
        target.transform = [shift];
        target.opacity = Qt.binding(() => slide.progress);
    }
    // Hide at once so the new page never flashes in place, then wait for the
    // visibility bindings the key change triggers before deciding to play.
    // `forward` is read now: callers may update what it depends on later.
    onKeyChanged: {
        progress = 0;
        const towards = forward;
        Qt.callLater(() => {
            if (slide.target && slide.target.visible)
                slide.play(towards);
            else
                slide.progress = 1;
        });
    }

    NumberAnimation {
        id: entrance
        target: slide
        property: "progress"
        from: 0
        to: 1
        duration: 200
        easing.type: Easing.OutCubic
    }
}
