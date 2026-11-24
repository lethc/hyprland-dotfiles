pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import "../core"

// Value label plus a thin slider. `committed(value)` fires shortly after the
// user stops moving it, so live changes are not sent on every pixel.
Row {
    id: control
    property real from: 0
    property real to: 1
    property real stepSize: 0.1
    property real value: 0
    property string text: ""
    signal committed(real value)
    spacing: 10
    height: 30
    Text {
        width: 58
        anchors.verticalCenter: parent.verticalCenter
        horizontalAlignment: Text.AlignRight
        text: control.text
        color: Theme.muted
        font.family: Appearance.uiFont
        font.pixelSize: 12
    }
    Slider {
        id: slider
        width: 180
        height: 30
        from: control.from
        to: control.to
        stepSize: control.stepSize
        snapMode: Slider.SnapAlways
        value: control.value
        Accessible.name: control.text
        onMoved: commit.restart()
        onPressedChanged: if (!pressed) {
            commit.stop();
            slider.send();
        }
        // Moving the handle replaces the binding; restore it once sent, so
        // a reset or an outside change still moves the slider.
        function send() {
            const chosen = slider.value;
            control.committed(chosen);
            slider.value = Qt.binding(() => control.value);
        }
        background: Item {
            x: slider.leftPadding
            y: slider.topPadding + slider.availableHeight / 2 - 2
            width: slider.availableWidth
            height: 4
            Rectangle {
                anchors.fill: parent
                radius: DesktopStyle.i3 ? 0 : 2
                color: Appearance.control
                border.width: 1
                border.color: Appearance.hairline
            }
            Rectangle {
                width: slider.visualPosition * parent.width
                height: parent.height
                radius: DesktopStyle.i3 ? 0 : 2
                color: Theme.accent
            }
        }
        handle: Rectangle {
            x: slider.leftPadding + slider.visualPosition * (slider.availableWidth - width)
            y: slider.topPadding + slider.availableHeight / 2 - height / 2
            width: 16
            height: 16
            radius: DesktopStyle.i3 ? 0 : 8
            color: Theme.accent
            border.width: slider.visualFocus ? 2 : 0
            border.color: Theme.text
        }
        Timer {
            id: commit
            interval: 180
            onTriggered: if (!slider.pressed) slider.send(); else control.committed(slider.value)
        }
    }
}
