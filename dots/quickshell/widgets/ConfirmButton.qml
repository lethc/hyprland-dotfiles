import QtQuick
import "../core"

// A button for what cannot be undone: the first click asks, the second one does it. It stops
// asking by itself, and a double click counts as one.
DesktopButton {
    id: control

    property string label: ""
    property string question: Language.tr("¿Seguro?", "Sure?")
    // Off: a plain button, for a list where only some rows need asking.
    property bool asks: true
    readonly property bool armed: patience.running
    signal confirmed

    text: armed ? question : label
    primary: armed
    onVisibleChanged: patience.stop()
    onClicked: {
        if (asks && !armed) {
            patience.restart();
            doubleClick.restart();
        } else if (!doubleClick.running) {
            patience.stop();
            confirmed();
        }
    }

    Timer {
        id: patience
        interval: 4000
    }
    Timer {
        id: doubleClick
        interval: 350
    }
}
