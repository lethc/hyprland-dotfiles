pragma ComponentBehavior: Bound
import QtQuick

// Keep the native surface mapped through the exit animation. Input/focus use
// shown directly so the fading surface never delays interaction underneath it.
Item {
    id: reveal
    property bool shown: false
    property real progress: 0
    readonly property bool retained: shown || progress > 0

    onShownChanged: {
        if (shown) {
            // Map the transparent surface before starting its first visible frame.
            Qt.callLater(() => { if (reveal.shown) reveal.progress = 1; });
        } else {
            progress = 0;
        }
    }
    Behavior on progress {
        NumberAnimation {
            duration: reveal.shown ? 210 : 140
            easing.type: reveal.shown ? Easing.OutCubic : Easing.InCubic
        }
    }
}
