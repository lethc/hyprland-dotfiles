pragma ComponentBehavior: Bound
import QtQuick
import "../core"

// Shared bar control: appearance, pointer handling and tooltips.
Rectangle {
    id: tile

    // Shows the working pointer over the tile while its action loads.
    property bool busy: false
    // On the glass of the Skyline bar (BarPlate); a bare one only shows it under the pointer.
    property bool tiled: false
    // Something on or open: in the accent where the bar's theme marks it.
    property bool active: false
    readonly property bool lit: tiled && active && Appearance.barLook === "glass"
    property alias cornerRadius: plate.radius
    property bool bare: false
    // How full the tile is, 0 to 1, in the tone's colour.
    property real level: -1
    property color tone: Theme.text
    property bool emphasized: false
    property color fill: "transparent"
    property color hoverFill: Appearance.hover
    property color hoverInk: Theme.text
    readonly property bool hovered: mouse.containsMouse
    // Where the pointer is, for a tile whose halves do different things.
    readonly property alias pointerX: mouse.mouseX
    readonly property alias pointerY: mouse.mouseY
    property string icon: ""
    property int iconSize: 16
    property color ink: Theme.text
    property bool interactive: false
    property string label: ""
    readonly property real labelContentWidth:caption.implicitWidth+padding*2
    property color outline: "transparent"
    property int padding: 6
    property bool scrollable: false
    property bool secondaryClick: false
    property int textSize: 12
    // Room at the end for something the tile draws itself: the icon and label centre in the rest.
    property int trailing: 0
    property string tooltipText: ""
    property bool volumeControls: false

    signal clicked
    signal rightClicked
    signal scrolled(int direction)
    signal volumeStep(int direction)

    border.color: outline
    border.width: !tiled && outline.a > 0 ? 1 : 0
    color: tiled ? "transparent" : interactive && mouse.pressed ? Appearance.pressed : interactive && mouse.containsMouse ? hoverFill : fill
    implicitHeight: Appearance.barControlHeight
    implicitWidth: label.length === 0 ? (tiled ? 18 : implicitHeight) : caption.implicitWidth + padding * 2
    radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 3 : DesktopStyle.deepin?4:height/2)

    Behavior on color {
        ColorAnimation {
            duration: 150
        }
    }

    BarPlate {
        id: plate
        visible: tile.tiled
        active: tile.lit
        bare: tile.bare
        fill: tile.fill
        outline: tile.outline
        hovered: tile.interactive && mouse.containsMouse
        level: tile.level
        pressed: tile.interactive && mouse.pressed
        tone: tile.tone
    }
    SurfaceEdge {
        objectName:"bar-hover-rim"
        anchors.fill: parent
        radius: tile.radius
        strength: .5
        visible: !tile.tiled && !DesktopStyle.kali && !DesktopStyle.deepin && tile.interactive && mouse.containsMouse
    }
    Row {
        id: caption

        anchors.centerIn: parent
        anchors.horizontalCenterOffset: -tile.trailing / 2
        // Room for the level's line.
        anchors.verticalCenterOffset: tile.tiled && plate.lined ? -1 : 0
        spacing: tile.icon && tile.label ? (tile.tiled ? 3 : 4) : 0

        Text {
            renderType: Text.CurveRendering
            anchors.verticalCenter: caption.verticalCenter
            color: tile.lit ? Theme.accent : tile.interactive && mouse.containsMouse ? tile.hoverInk : tile.ink
            font.family: "Material Symbols Rounded"
            font.pixelSize: tile.iconSize
            font.variableAxes: ({
                    "FILL": tile.emphasized ? 1 : 0,
                    "wght": 400,
                    "GRAD": 0,
                    "opsz": 24
                })
            horizontalAlignment: Text.AlignHCenter
            text: tile.icon
            visible: tile.icon.length > 0
            width: visible ? tile.iconSize : 0
        }
        Text {
            renderType: Text.CurveRendering
            anchors.verticalCenter: caption.verticalCenter
            color: tile.lit ? Theme.accent : tile.interactive && mouse.containsMouse ? tile.hoverInk : tile.ink
            font.family: Appearance.uiFont
            font.pixelSize: tile.textSize
            font.weight: tile.tiled ? Font.Bold : Font.Medium
            horizontalAlignment: Text.AlignHCenter
            text: tile.label
            visible: tile.label.length > 0
        }
    }
    MouseArea {
        id: mouse

        property real wheelRemainder: 0

        acceptedButtons: tile.volumeControls || tile.secondaryClick ? Qt.LeftButton | Qt.RightButton : Qt.LeftButton
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        enabled: tile.interactive
        hoverEnabled: true

        onClicked: event => {
            if (event.button === Qt.RightButton)
                tile.rightClicked();
            else
                tile.clicked();
        }
        onWheel: event => {
            if ((!tile.volumeControls && !tile.scrollable) || event.angleDelta.y === 0) {
                event.accepted = false;
                return;
            }
            // One standard wheel notch is 120 units; retain small touchpad deltas.
            wheelRemainder += event.angleDelta.y;
            while (Math.abs(wheelRemainder) >= 120) {
                const direction = wheelRemainder > 0 ? 1 : -1;
                if (tile.volumeControls)
                    tile.volumeStep(direction);
                else
                    tile.scrolled(direction);
                wheelRemainder -= direction * 120;
            }
            event.accepted = true;
        }
    }
    BarTooltip {
        target: tile
        text: tile.tooltipText
        hovered: tile.interactive && mouse.containsMouse && !mouse.pressed
    }
    BusyCursor { busy: tile.busy }
}
