pragma ComponentBehavior: Bound
import QtQuick
import "../../core"
import "../../widgets"
import "Annotations.js" as Draw

// The colour and the thickness of what is drawn.
Rectangle {
    id: popup
    property color colour: "red"
    property int thickness: 4
    // A text has a size instead, in its own bar.
    property bool thick: true
    signal colourPicked(string colour)
    signal thicknessPicked(int thickness)
    signal closed
    // Kept apart from the colour: black and grey have no hue, and it would jump to red.
    property real hue: 0
    property real saturation: 1
    property real brightness: 1
    width: 236
    height: column.implicitHeight + 24
    radius: DesktopStyle.i3 ? 0 : Math.min(14, Appearance.panelRadius)
    color: Theme.alpha(Theme.background, .98)
    border.width: DesktopStyle.i3 ? 1 : 0
    border.color: Theme.border

    function read() {
        if (String(Qt.hsva(hue, saturation, brightness, 1)) === String(colour))
            return;
        if (colour.hsvHue >= 0)
            hue = colour.hsvHue;
        saturation = colour.hsvSaturation;
        brightness = colour.hsvValue;
    }
    function mix() {
        colourPicked(String(Qt.hsva(hue, saturation, brightness, 1)));
    }
    onColourChanged: read()
    Component.onCompleted: read()

    SurfaceEdge {
        anchors.fill: parent
        radius: popup.radius
        visible: !DesktopStyle.i3
    }
    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.AllButtons
        onWheel: wheel => wheel.accepted = true
    }
    Column {
        id: column
        x: 12
        y: 12
        width: parent.width - 24
        spacing: 10
        Row {
            visible: popup.thick
            width: parent.width
            Text {
                width: parent.width - stepper.width
                anchors.verticalCenter: parent.verticalCenter
                text: Language.tr("Grosor", "Thickness")
                color: Appearance.uiText
                font.family: Appearance.uiFont
                font.pixelSize: 12
            }
            NumberStepper {
                id: stepper
                value: popup.thickness
                least: 1
                most: 20
                onPicked: value => popup.thicknessPicked(value)
            }
        }
        // Across, how pure it is; down, how dark.
        Rectangle {
            id: field
            width: parent.width
            height: 120
            radius: DesktopStyle.i3 ? 0 : 6
            color: Qt.hsva(popup.hue, 1, 1, 1)
            Rectangle {
                anchors.fill: parent
                radius: parent.radius
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: "white" }
                    GradientStop { position: 1; color: Theme.alpha(Qt.color("white"), 0) }
                }
            }
            Rectangle {
                anchors.fill: parent
                radius: parent.radius
                gradient: Gradient {
                    GradientStop { position: 0; color: "transparent" }
                    GradientStop { position: 1; color: "black" }
                }
            }
            Rectangle {
                x: popup.saturation * parent.width - width / 2
                y: (1 - popup.brightness) * parent.height - height / 2
                width: 14
                height: 14
                radius: 7
                color: popup.colour
                border.width: 2
                border.color: popup.brightness > .6 && popup.saturation < .5 ? "black" : "white"
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.CrossCursor
                preventStealing: true
                function pick(mouse) {
                    popup.saturation = Math.max(0, Math.min(1, mouse.x / width));
                    popup.brightness = 1 - Math.max(0, Math.min(1, mouse.y / height));
                    popup.mix();
                }
                onPressed: mouse => pick(mouse)
                onPositionChanged: mouse => pick(mouse)
            }
        }
        Rectangle {
            width: parent.width
            height: 12
            radius: DesktopStyle.i3 ? 0 : 6
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: "#ff0000" }
                GradientStop { position: 1 / 6; color: "#ffff00" }
                GradientStop { position: 2 / 6; color: "#00ff00" }
                GradientStop { position: 3 / 6; color: "#00ffff" }
                GradientStop { position: 4 / 6; color: "#0000ff" }
                GradientStop { position: 5 / 6; color: "#ff00ff" }
                GradientStop { position: 1; color: "#ff0000" }
            }
            Rectangle {
                x: popup.hue * parent.width - width / 2
                y: -2
                width: 16
                height: 16
                radius: 8
                color: Qt.hsva(popup.hue, 1, 1, 1)
                border.width: 2
                border.color: "white"
            }
            MouseArea {
                anchors.fill: parent
                anchors.margins: -4
                cursorShape: Qt.PointingHandCursor
                preventStealing: true
                function pick(mouse) {
                    popup.hue = Math.max(0, Math.min(.999, (mouse.x - 4) / (width - 8)));
                    // On a grey the hue would not be seen.
                    if (popup.saturation < .05)
                        popup.saturation = 1;
                    if (popup.brightness < .05)
                        popup.brightness = 1;
                    popup.mix();
                }
                onPressed: mouse => pick(mouse)
                onPositionChanged: mouse => pick(mouse)
            }
        }
        Grid {
            columns: 10
            spacing: (parent.width - 10 * 18) / 9
            Repeater {
                model: Draw.COLOURS
                Rectangle {
                    id: swatch
                    required property string modelData
                    readonly property bool chosen: String(popup.colour) === modelData
                    width: 18
                    height: 18
                    radius: DesktopStyle.i3 ? 0 : 9
                    color: modelData
                    border.width: chosen ? 2 : 1
                    border.color: chosen ? Appearance.uiAccent : Appearance.hairline
                    scale: swatchArea.containsMouse ? 1.15 : 1
                    Accessible.role: Accessible.Button
                    Accessible.name: modelData
                    MouseArea {
                        id: swatchArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: popup.colourPicked(swatch.modelData)
                    }
                }
            }
        }
        Rectangle {
            width: parent.width
            height: 28
            radius: DesktopStyle.i3 ? 0 : 7
            color: Appearance.control
            border.width: hex.activeFocus ? 1 : 0
            border.color: Appearance.uiAccent
            TextInput {
                id: hex
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                verticalAlignment: TextInput.AlignVCenter
                color: Appearance.uiText
                selectionColor: Appearance.uiSelection
                selectedTextColor: Appearance.uiText
                font.family: DesktopStyle.monoFont
                font.pixelSize: 12
                maximumLength: 7
                selectByMouse: true
                validator: RegularExpressionValidator { regularExpression: /#?[0-9a-fA-F]{6}/ }
                Binding on text {
                    when: !hex.activeFocus
                    value: String(popup.colour)
                }
                onAccepted: {
                    popup.colourPicked(("#" + text.replace("#", "")).toLowerCase());
                    popup.closed();
                }
                Keys.onEscapePressed: popup.closed()
            }
        }
    }
}
