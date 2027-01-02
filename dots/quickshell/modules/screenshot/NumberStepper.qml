pragma ComponentBehavior: Bound
import QtQuick
import "../../core"

// A number between two buttons; the wheel changes it too, and holding a button goes on.
Row {
    id: stepper
    property int value: 1
    property int least: 1
    property int most: 100
    property string unit: ""
    signal picked(int value)
    function step(by) {
        const next = Math.max(least, Math.min(most, value + by));
        if (next !== value)
            picked(next);
    }
    component StepButton: Rectangle {
        id: button
        property string icon: ""
        property string label: ""
        property int by: 1
        width: 26
        height: 26
        radius: DesktopStyle.i3 ? 0 : 7
        color: stepArea.pressed ? Appearance.pressed : stepArea.containsMouse ? Appearance.uiHover : Appearance.control
        Accessible.role: Accessible.Button
        Accessible.name: label
        Text {
            anchors.centerIn: parent
            text: button.icon
            color: Appearance.uiText
            font.family: "Material Symbols Rounded"
            font.pixelSize: 16
        }
        MouseArea {
            id: stepArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onPressed: stepper.step(button.by)
            onPressAndHold: repeat.start()
            onReleased: repeat.stop()
            onCanceled: repeat.stop()
        }
        Timer {
            id: repeat
            interval: 70
            repeat: true
            onTriggered: stepper.step(button.by)
        }
    }
    StepButton {
        icon: "remove"
        label: Language.tr("Menos", "Less")
        by: -1
    }
    Text {
        width: stepper.unit ? 48 : 30
        height: 26
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        text: stepper.value + (stepper.unit ? " " + stepper.unit : "")
        color: Appearance.uiText
        font.family: Appearance.uiFont
        font.pixelSize: 12
        font.features: ({tnum: 1})
        WheelHandler {
            onWheel: event => stepper.step(event.angleDelta.y > 0 ? 1 : -1)
        }
    }
    StepButton {
        icon: "add"
        label: Language.tr("Más", "More")
    }
}
